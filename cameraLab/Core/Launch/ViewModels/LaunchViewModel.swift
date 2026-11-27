//
//  LaunchViewModel.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/1.
//

import Combine
import AVFoundation
import Photos
import CoreLocation
import UIKit
import SwiftUI

@MainActor
final class LaunchViewModel: NSObject, ObservableObject {
    @Published var isCameraSwitchOn: Bool = false
    @Published var isAlbumSwitchOn: Bool = false
    @Published var isLocationSwitchOn: Bool = false
    
    private let locationManager = CLLocationManager()
    private let userManager = UserManager.shared
    private var cancellables = Set<AnyCancellable>()

    override init() {
        super.init()
        locationManager.delegate = self
        syncAllPermissionStatus()
        
        NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in
                self?.syncAllPermissionStatus()
            }
            .store(in: &cancellables)
    }
    
    var isAllPermissionGranted: Bool {
        isCameraSwitchOn && isAlbumSwitchOn && isLocationSwitchOn
    }
    
    func syncAllPermissionStatus() {
        syncCameraStatus()
        syncAlbumStatus()
        syncLocationStatus()
    }
    
    func syncCameraStatus() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        isCameraSwitchOn = (status == .authorized)
    }
    
    func syncAlbumStatus() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        // limited 也允许选图与保存，视为可用
        isAlbumSwitchOn = (status == .authorized || status == .limited)
    }
    
    func syncLocationStatus() {
        let status = locationManager.authorizationStatus
        isLocationSwitchOn = (status == .authorizedWhenInUse || status == .authorizedAlways)
    }
    
    func requestCameraPermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor [weak self] in
                    self?.isCameraSwitchOn = granted
                }
            }
        case .authorized:
            isCameraSwitchOn = true
        case .denied, .restricted:
            openAppSystemSettings()
            syncCameraStatus()
        @unknown default: break
        }
    }
    
    func requestAlbumPermission() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.isAlbumSwitchOn = (status == .authorized || status == .limited)
                }
            }
        case .authorized, .limited:
            isAlbumSwitchOn = true
        case .denied, .restricted:
            openAppSystemSettings()
            syncAlbumStatus()
        @unknown default: break
        }
    }
    
    func requestLocationPermission() {
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            isLocationSwitchOn = true
        case .denied, .restricted:
            openAppSystemSettings()
            syncLocationStatus()
        @unknown default: break
        }
    }
    
    func loadHomePage() {
        guard isAllPermissionGranted else { return }
        userManager.refreshAuthorization()
    }
    
    private func openAppSystemSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }
}

extension LaunchViewModel: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            self?.syncLocationStatus()
        }
    }
}
