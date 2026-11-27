//
//  HomeView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/31.
//

import SwiftUI
import Photos
import Combine

struct HomeView: View {
    @StateObject private var cameraManager = CameraManager()
    @StateObject private var photoLibraryManager = PhotoLibraryManager()
    
    @State private var watermarkStyle: WatermarkStyle = .liquidGlass
    @State private var showPhotoPicker = false
    @State private var pickedImage: UIImage?
    @State private var pickedAsset: PHAsset?
    @State private var pickedOriginalData: Data?
    @State private var previewPackage: PreviewPackage?
    @State private var editPackage: EditPackage?
    @State private var showErrorAlert = false
    @State private var errorMessage: String?
    
    var body: some View {
        cameraContainer
            .onAppear {
            cameraManager.startSession()
            photoLibraryManager.fetchLatestThumbnail()
        }
        .onDisappear {
            cameraManager.stopSession()
        }
        .sheet(isPresented: $showPhotoPicker) {
            PhotoPicker(
                selectedImage: $pickedImage,
                selectedAsset: $pickedAsset,
                selectedOriginalData: $pickedOriginalData
            )
        }
        .fullScreenCover(item: $previewPackage) { package in
            PhotoPreviewView(
                image: package.image,
                asset: package.asset,
                defaultStyle: watermarkStyle,
                metadata: package.metadata,
                originalData: package.originalData,
                onEdit: { image, metadata, originalData in
                    previewPackage = nil
                    editPackage = EditPackage(image: image, metadata: metadata, originalData: originalData)
                },
                onComplete: {
                    previewPackage = nil
                    photoLibraryManager.fetchLatestThumbnail()
                }
            )
        }
        .fullScreenCover(item: $editPackage) { package in
            PhotoEditView(
                image: package.image,
                metadata: package.metadata,
                style: watermarkStyle,
                originalData: package.originalData,
                onComplete: {
                    editPackage = nil
                    photoLibraryManager.fetchLatestThumbnail()
                }
            )
        }
        .alert("提示", isPresented: $showErrorAlert) {
            Button("确定", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "未知错误")
        }
        .onReceive(cameraManager.$lastError.compactMap { $0 }) { error in
            errorMessage = error.errorDescription
            showErrorAlert = true
        }
        .onChange(of: pickedImage) { _, newImage in
            if let image = newImage {
                let metadata = buildPickerMetadata(from: pickedAsset, originalData: pickedOriginalData)
                previewPackage = PreviewPackage(
                    image: image,
                    asset: pickedAsset,
                    metadata: metadata,
                    originalData: pickedOriginalData
                )
                pickedImage = nil
                pickedAsset = nil
                pickedOriginalData = nil
            }
        }
    }
    
    // MARK: - 相机取景容器
    private var cameraContainer: some View {
        GeometryReader { geometry in
            let previewHeight = geometry.size.width * 4 / 3
            let topHeight = max(geometry.safeAreaInsets.top + 60, (geometry.size.height - previewHeight) / 2)
            let bottomHeight = geometry.size.height - topHeight - previewHeight
            
            ZStack {
                Color.black.ignoresSafeArea()
                
                let zoomSelectorBottomPadding = bottomHeight + 40 + 34
                
                CameraPreviewView(session: cameraManager.session)
                    .frame(width: geometry.size.width, height: previewHeight)
                    .position(x: geometry.size.width / 2, y: topHeight + previewHeight / 2)
                    .overlay(alignment: .bottom) {
                        if !cameraManager.isFrontCamera {
                            zoomLensSelector
                                .padding(.bottom, zoomSelectorBottomPadding)
                        }
                    }
                
                previewOverlay(topHeight: topHeight, previewHeight: previewHeight, bottomHeight: bottomHeight)
                controlsOverlay(topInset: geometry.safeAreaInsets.top, bottomInset: geometry.safeAreaInsets.bottom)
            }
        }
    }
    
    private func previewOverlay(topHeight: CGFloat, previewHeight: CGFloat, bottomHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            Color.black.frame(height: topHeight)
            Color.clear.frame(height: previewHeight)
            Color.black.frame(height: bottomHeight)
        }
        .ignoresSafeArea()
    }
    
    private func controlsOverlay(topInset: CGFloat, bottomInset: CGFloat) -> some View {
        VStack(spacing: 0) {
            topStyleSwitcher
                .padding(.top, max(topInset, 12) + 8)
            
            Spacer()
            
            bottomControls
                .padding(.bottom, max(bottomInset, 12))
        }
        .ignoresSafeArea()
    }
    
    // MARK: - 顶部样式切换
    private var topStyleSwitcher: some View {
        SegmentedPicker(
            items: WatermarkStyle.allCases,
            selection: $watermarkStyle,
            title: { $0.title }
        )
        .frame(width: 220, height: 38)
        .padding(.top, 8)
    }
    
    // MARK: - 底部控件
    private var bottomControls: some View {
        VStack(spacing: 22) {
            HStack(spacing: 0) {
                thumbnailButton
                Spacer()
                captureButton
                Spacer()
                flipButton
            }
            .padding(.horizontal, 28)
            
            modeSwitcher
                .padding(.bottom, 12)
        }
    }
    
    // MARK: - 倍率切换
    private var zoomLensSelector: some View {
        Group {
            if let selectedLens = cameraManager.selectedLens {
                SegmentedPicker(
                    items: cameraManager.availableBackLenses,
                    selection: Binding(
                        get: { selectedLens },
                        set: { cameraManager.selectLens($0) }
                    ),
                    title: { $0.label }
                )
                .frame(width: CGFloat(cameraManager.availableBackLenses.count) * 64 + 8, height: 34)
            }
        }
    }
    
    // MARK: - 相册缩略图
    private var thumbnailButton: some View {
        Button(action: {
            showPhotoPicker = true
        }) {
            Group {
                if let thumb = photoLibraryManager.latestThumbnail {
                    Image(uiImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(.white.opacity(0.15))
                }
            }
            .frame(width: 52, height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.white.opacity(0.3), lineWidth: 1)
            )
        }
    }
    
    // MARK: - 拍照按钮
    private var captureButton: some View {
        Button(action: takePhoto) {
            ZStack {
                Circle()
                    .stroke(Color.white, lineWidth: 4)
                    .frame(width: 74, height: 74)
                Circle()
                    .fill(cameraManager.isCapturing ? Color.white.opacity(0.5) : Color.white)
                    .frame(width: 60, height: 60)
            }
        }
        .disabled(cameraManager.isCapturing)
    }
    
    // MARK: - 前后摄切换
    private var flipButton: some View {
        Button(action: {
            cameraManager.switchCamera()
        }) {
            Image(systemName: "camera.rotate.fill")
                .font(.system(size: 24))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(
                    Circle()
                        .fill(.white.opacity(0.15))
                        .glassEffect(.regular, in: .circle)
                )
        }
    }
    
    // MARK: - 模式切换
    private var modeSwitcher: some View {
        SegmentedPicker(
            items: CaptureMode.allCases,
            selection: Binding(
                get: { cameraManager.captureMode },
                set: { cameraManager.setCaptureMode($0) }
            ),
            title: { $0.rawValue }
        )
        .frame(width: 160, height: 34)
        .padding(.bottom, 12)
    }
    
    // MARK: - 拍照
    private func takePhoto() {
        Task {
            do {
                let photo = try await cameraManager.capturePhoto()
                await saveCapturedPhoto(photo)
            } catch {
                errorMessage = error.localizedDescription
                showErrorAlert = true
            }
        }
    }
    
    private func saveCapturedPhoto(_ photo: CapturedPhoto) async {
        let metadata = buildCameraMetadata(from: photo)
        let renderer = WatermarkRendererFactory.renderer(for: watermarkStyle)
        let config = WatermarkConfiguration.default
        let final = renderer.render(image: photo.image, metadata: metadata, config: config) ?? photo.image
        do {
            try await PhotoSaver.save(image: final, originalData: photo.originalData, coordinate: metadata.coordinate)
            photoLibraryManager.fetchLatestThumbnail()
        } catch {
            errorMessage = error.localizedDescription
            showErrorAlert = true
        }
    }
    
    // MARK: - 元数据构造
    private func buildCameraMetadata(from photo: CapturedPhoto) -> WatermarkMetadata {
        let lens = cameraManager.selectedLens
        let lensName = lensDisplayName(for: lens)
        let zoomText = lens?.label ?? "1x"
        let lensInfo = LensInfoFormatter.lensInfo(fromImageData: photo.originalData)
            ?? WatermarkMetadata.defaultLensInfo
        return WatermarkMetadata(
            date: Date(),
            coordinate: cameraManager.currentLocation?.coordinate,
            locationText: nil,
            lensName: lensName,
            zoomText: zoomText,
            deviceName: DeviceModel.name,
            lensInfo: lensInfo
        )
    }
    
    private func lensDisplayName(for lens: Lens?) -> String {
        guard let lens else { return "主摄" }
        switch lens.multiplier {
        case ..<0.9:
            return "超广角"
        case ..<1.5:
            return "广角"
        default:
            return "长焦"
        }
    }
    
    private func buildPickerMetadata(from asset: PHAsset?, originalData: Data?) -> WatermarkMetadata {
        let lensInfo = originalData.flatMap { LensInfoFormatter.lensInfo(fromImageData: $0) }
            ?? WatermarkMetadata.defaultLensInfo
        return WatermarkMetadata(
            date: asset?.creationDate ?? Date(),
            coordinate: asset?.location?.coordinate,
            locationText: nil,
            lensName: "相册",
            zoomText: "",
            deviceName: DeviceModel.name,
            lensInfo: lensInfo
        )
    }
}

// MARK: - 预览页数据包
struct PreviewPackage: Identifiable {
    let id = UUID()
    let image: UIImage
    let asset: PHAsset?
    let metadata: WatermarkMetadata
    let originalData: Data?
}

// MARK: - 编辑页数据包
struct EditPackage: Identifiable {
    let id = UUID()
    let image: UIImage
    let metadata: WatermarkMetadata
    let originalData: Data?
}
