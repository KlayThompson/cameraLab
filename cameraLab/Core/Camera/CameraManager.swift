//
//  CameraManager.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import AVFoundation
import Combine
import CoreLocation
import UIKit

enum CaptureMode: String, CaseIterable, Sendable {
    case photo = "照片"
    case portrait = "人像"
}

enum CameraError: Error, LocalizedError {
    case permissionDenied
    case setupFailed
    case captureFailed
    case deviceUnavailable
    case unknown
    
    var errorDescription: String? {
        switch self {
        case .permissionDenied: return "相机权限未开启"
        case .setupFailed: return "相机初始化失败"
        case .captureFailed: return "拍照失败，请重试"
        case .deviceUnavailable: return "当前镜头不可用"
        case .unknown: return "未知错误"
        }
    }
}

struct Lens: Identifiable, Hashable, Sendable {
    let id: String
    /// 展示用文案，如 "0.5x"、"1x"、"2x"、"5x"
    let label: String
    /// 相对广角主摄（1x）的倍数，用于展示与水印
    let multiplier: CGFloat
    /// 需要应用到设备上的 videoZoomFactor（设备自身坐标系）
    let deviceZoomFactor: CGFloat
    let deviceType: String
    let deviceUniqueID: String
}

struct CapturedPhoto: Sendable {
    let image: UIImage
    let originalData: Data
}

@MainActor
final class CameraManager: NSObject, ObservableObject {
    @Published var isReady = false
    @Published var isCapturing = false
    @Published var availableBackLenses: [Lens] = []
    @Published var selectedLens: Lens?
    @Published var isFrontCamera = false
    @Published var captureMode: CaptureMode = .photo
    @Published var isPortraitSupported = false
    @Published var currentLocation: CLLocation?
    @Published var lastError: CameraError?
    
    nonisolated let session = AVCaptureSession()
    nonisolated private let sessionQueue = DispatchQueue(label: "com.alexlab.cameraLab.session", qos: .userInitiated)
    nonisolated private let photoOutput = AVCapturePhotoOutput()
    nonisolated(unsafe) private var videoDeviceInput: AVCaptureDeviceInput?
    nonisolated(unsafe) private var captureCompletion: ((Result<CapturedPhoto, Error>) -> Void)?
    nonisolated(unsafe) private var currentCaptureMode: CaptureMode = .photo
    
    private let locationManager = CLLocationManager()
    
    override init() {
        super.init()
        locationManager.delegate = self
    }
    
    // MARK: - Session lifecycle
    
    func startSession() {
        let lenses = discoverBackLenses()
        
        Task { @MainActor [weak self] in
            self?.availableBackLenses = lenses
            if self?.selectedLens == nil {
                self?.selectedLens = lenses.first { abs($0.multiplier - 1) < 0.01 } ?? lenses.first
            }
            self?.startLocationUpdates()
            
            let front = self?.isFrontCamera ?? false
            let lens = self?.selectedLens
            self?.sessionQueue.async { [weak self] in
                self?.configureSession(front: front, lens: lens)
                self?.session.startRunning()
                Task { @MainActor [weak self] in
                    self?.isReady = true
                }
            }
        }
    }
    
    func stopSession() {
        sessionQueue.async { [weak self] in
            self?.session.stopRunning()
        }
    }
    
    // MARK: - Camera controls
    
    func switchCamera() {
        isFrontCamera.toggle()
        if !isFrontCamera && selectedLens == nil {
            selectedLens = availableBackLenses.first { abs($0.multiplier - 1) < 0.01 } ?? availableBackLenses.first
        }
        applyConfiguration()
    }
    
    func selectLens(_ lens: Lens) {
        guard !isFrontCamera else { return }
        selectedLens = lens
        applyConfiguration()
    }
    
    func setCaptureMode(_ mode: CaptureMode) {
        captureMode = mode
        currentCaptureMode = mode
        sessionQueue.async { [weak self] in
            self?.updatePortraitSettings()
        }
    }
    
    func capturePhoto() async throws -> CapturedPhoto {
        isCapturing = true
        defer { isCapturing = false }
        
        return try await withCheckedThrowingContinuation { continuation in
            sessionQueue.async { [weak self] in
                guard let self else {
                    continuation.resume(throwing: CameraError.unknown)
                    return
                }
                
                self.captureCompletion = { result in
                    continuation.resume(with: result)
                }
                
                let settings = AVCapturePhotoSettings()
                settings.photoQualityPrioritization = .quality
                if self.photoOutput.isDepthDataDeliverySupported && self.currentCaptureMode == .portrait {
                    settings.isDepthDataDeliveryEnabled = true
                }
                
                if let connection = self.photoOutput.connection(with: .video),
                   connection.isVideoOrientationSupported {
                    connection.videoOrientation = .portrait
                }
                
                self.photoOutput.capturePhoto(with: settings, delegate: self)
            }
        }
    }
    
    // MARK: - Configuration
    
    private func applyConfiguration() {
        let front = isFrontCamera
        let lens = selectedLens
        sessionQueue.async { [weak self] in
            self?.configureSession(front: front, lens: lens)
        }
    }
    
    nonisolated private func configureSession(front: Bool, lens: Lens?) {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        
        session.sessionPreset = .photo
        
        if let input = videoDeviceInput {
            session.removeInput(input)
            videoDeviceInput = nil
        }
        
        guard let device = currentCaptureDevice(front: front, lens: lens) else {
            Task { @MainActor [weak self] in
                self?.lastError = .deviceUnavailable
            }
            return
        }
        
        do {
            let input = try AVCaptureDeviceInput(device: device)
            if session.canAddInput(input) {
                session.addInput(input)
                videoDeviceInput = input
            }
        } catch {
            Task { @MainActor [weak self] in
                self?.lastError = .setupFailed
            }
            return
        }
        
        // 设置镜头倍率（虚拟设备会自动在超广角/广角/长焦之间切换）
        if let device = videoDeviceInput?.device, let lens = lens, !front {
            do {
                try device.lockForConfiguration()
                let minZoom = device.minAvailableVideoZoomFactor
                let maxZoom = device.maxAvailableVideoZoomFactor
                let target = max(minZoom, min(lens.deviceZoomFactor, maxZoom))
                device.videoZoomFactor = target
                device.unlockForConfiguration()
            } catch {
                // 缩放设置失败不影响预览
            }
        }
        
        if !session.outputs.contains(where: { $0 === photoOutput }) {
            if session.canAddOutput(photoOutput) {
                session.addOutput(photoOutput)
                photoOutput.isHighResolutionCaptureEnabled = true
                photoOutput.maxPhotoQualityPrioritization = .quality
            }
        }
        
        updatePortraitSettings()
    }
    
    nonisolated private func updatePortraitSettings() {
        let supported = photoOutput.isDepthDataDeliverySupported
        let enable = supported && currentCaptureMode == .portrait
        photoOutput.isDepthDataDeliveryEnabled = enable
        photoOutput.isPortraitEffectsMatteDeliveryEnabled = enable
        
        Task { @MainActor [weak self] in
            self?.isPortraitSupported = supported
        }
    }
    
    nonisolated private func currentCaptureDevice(front: Bool, lens: Lens?) -> AVCaptureDevice? {
        if front {
            return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
        }
        if let lens {
            return AVCaptureDevice(uniqueID: lens.deviceUniqueID)
        }
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    }
    
    // MARK: - Lens discovery
    
    nonisolated private func discoverBackLenses() -> [Lens] {
        // 优先使用系统虚拟多摄设备：它内部会自动在各颗镜头间切换，并与原生相机行为一致
        let preferredTypes: [AVCaptureDevice.DeviceType] = [
            .builtInTripleCamera,
            .builtInDualWideCamera,
            .builtInDualCamera,
            .builtInWideAngleCamera
        ]
        let discovery = AVCaptureDevice.DiscoverySession(deviceTypes: preferredTypes, mediaType: .video, position: .back)
        guard let device = preferredTypes.lazy.compactMap({ type in
            discovery.devices.first { $0.deviceType == type }
        }).first else {
            return []
        }
        
        // 含超广角的虚拟设备以超广角为基准（zoom = 1.0 即 0.5x），其余以广角为基准
        let ultraWideBased = device.deviceType == .builtInTripleCamera || device.deviceType == .builtInDualWideCamera
        let switchOvers = device.virtualDeviceSwitchOverVideoZoomFactors.map { CGFloat(truncating: $0) }
        let wideZoom = ultraWideBased ? (switchOvers.first ?? 2) : 1
        
        // 光学档位（设备 zoom 坐标系）：广角本身 + 各个镜头切换点
        var opticalZooms: [CGFloat] = [wideZoom]
        opticalZooms.append(contentsOf: switchOvers.filter { $0 > wideZoom + 0.01 })
        
        var zoomOptions: [CGFloat] = []
        if ultraWideBased {
            zoomOptions.append(device.minAvailableVideoZoomFactor)
        }
        
        let maxZoom = device.maxAvailableVideoZoomFactor
        for (index, zoom) in opticalZooms.enumerated() {
            zoomOptions.append(zoom)
            // 相邻两个光学档位跨度 ≥ 2 倍时，补一档主摄裁切（如 iPhone 16 Pro 的 2x）
            if index + 1 < opticalZooms.count,
               opticalZooms[index + 1] / zoom >= 2,
               zoom * 2 <= maxZoom {
                zoomOptions.append(zoom * 2)
            }
        }
        
        var lenses: [Lens] = []
        for zoom in zoomOptions.sorted() {
            guard !lenses.contains(where: { abs($0.deviceZoomFactor - zoom) < 0.01 }) else { continue }
            let multiplier = zoom / wideZoom
            lenses.append(Lens(
                id: "\(device.uniqueID)_\(zoom)",
                label: zoomLabel(multiplier),
                multiplier: multiplier,
                deviceZoomFactor: zoom,
                deviceType: device.deviceType.rawValue,
                deviceUniqueID: device.uniqueID
            ))
        }
        return lenses
    }
    
    nonisolated private func zoomLabel(_ zoom: CGFloat) -> String {
        let integer = zoom.rounded()
        if abs(zoom - integer) < 0.15 {
            return String(format: "%.0fx", integer)
        }
        return String(format: "%.1fx", zoom)
    }
    
    // MARK: - Location
    
    private func startLocationUpdates() {
        guard CLLocationManager.locationServicesEnabled() else { return }
        let status = locationManager.authorizationStatus
        guard status == .authorizedWhenInUse || status == .authorizedAlways else { return }
        locationManager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        locationManager.startUpdatingLocation()
    }
}

// MARK: - Photo capture delegate
extension CameraManager: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput,
                                 didFinishProcessingPhoto photo: AVCapturePhoto,
                                 error: Error?) {
        defer { captureCompletion = nil }
        
        if let error {
            captureCompletion?(.failure(error))
            return
        }
        
        guard let data = photo.fileDataRepresentation(),
              let image = UIImage(data: data) else {
            captureCompletion?(.failure(CameraError.captureFailed))
            return
        }
        
        captureCompletion?(.success(CapturedPhoto(image: image, originalData: data)))
    }
}

// MARK: - Location delegate
extension CameraManager: CLLocationManagerDelegate {
    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor [weak self] in
            self?.currentLocation = location
        }
    }
    
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            self?.startLocationUpdates()
        }
    }
}
