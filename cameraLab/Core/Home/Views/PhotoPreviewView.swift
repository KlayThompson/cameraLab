//
//  PhotoPreviewView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI
import Photos
import UIKit

struct PhotoPreviewView: View {
    let image: UIImage
    let asset: PHAsset?
    let defaultStyle: WatermarkStyle
    let metadata: WatermarkMetadata
    let originalData: Data?
    let onEdit: (UIImage, WatermarkMetadata, Data?) -> Void
    let onComplete: () -> Void
    
    @StateObject private var photoLibraryManager = PhotoLibraryManager()
    @State private var showDeleteAlert = false
    @State private var showFirstDeleteWarning = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss
    
    @AppStorage("hasShownDeletePhotoWarning") private var hasShownDeletePhotoWarning = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            ZoomableImageView(image: image)
                .ignoresSafeArea()
            
            VStack(spacing: 0) {
                navigationBar
                
                Spacer()
                
                bottomBar
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
            }
        }
        .alert("删除照片", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) {}
            Button("删除", role: .destructive) {
                Task { await deletePhoto() }
            }
        } message: {
            Text("此操作会同时从系统相册中删除该照片，确定要删除吗？")
        }
        .alert("删除提示", isPresented: $showFirstDeleteWarning) {
            Button("取消", role: .cancel) {}
            Button("仍要删除", role: .destructive) {
                hasShownDeletePhotoWarning = true
                showDeleteAlert = true
            }
        } message: {
            Text("删除照片会同时删除系统相册中的原图，首次删除请确认。")
        }
        .alert("出错了", isPresented: .constant(errorMessage != nil)) {
            Button("确定") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }
    
    // MARK: - 顶部导航栏
    private var navigationBar: some View {
        ZStack {
            Text("预览")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
            
            HStack {
                backButton
                Spacer()
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
    
    private var backButton: some View {
        Button(action: {
            onComplete()
        }) {
            Image(systemName: "chevron.left")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(.white.opacity(0.15))
                        .glassEffect(.regular, in: .circle)
                )
        }
    }
    
    // MARK: - 底部按钮栏
    private var bottomBar: some View {
        HStack(spacing: 16) {
            editButton
            Spacer()
            deleteButton
        }
    }
    
    // MARK: - 编辑图片
    private var editButton: some View {
        Button(action: {
            onEdit(image, metadata, originalData)
        }) {
            Image(systemName: "square.and.pencil")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(
                    Circle()
                        .fill(.white.opacity(0.15))
                        .glassEffect(.regular, in: .circle)
                )
        }
        .disabled(isDeleting)
    }
    
    // MARK: - 删除按钮
    private var deleteButton: some View {
        Button(action: {
            if hasShownDeletePhotoWarning {
                showDeleteAlert = true
            } else {
                showFirstDeleteWarning = true
            }
        }) {
            Image(systemName: "trash")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(
                    Circle()
                        .fill(.white.opacity(0.15))
                        .glassEffect(.regular, in: .circle)
                )
        }
        .disabled(isDeleting)
    }
    
    // MARK: - 删除照片
    private func deletePhoto() async {
        guard let asset = asset, !asset.localIdentifier.isEmpty else {
            errorMessage = "无法删除：缺少照片标识"
            return
        }
        isDeleting = true
        defer { isDeleting = false }
        do {
            try await photoLibraryManager.deleteAsset(with: asset.localIdentifier)
            onComplete()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - 可缩放图片（类系统相册：双指缩放、双击放大、拖拽回弹）
struct ZoomableImageView: UIViewRepresentable {
    let image: UIImage
    
    func makeUIView(context: Context) -> UIScrollView {
        let scrollView = UIScrollView()
        scrollView.delegate = context.coordinator
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = 4
        scrollView.bouncesZoom = true
        scrollView.bounces = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.decelerationRate = .fast
        scrollView.backgroundColor = .clear
        
        let imageView = context.coordinator.imageView
        imageView.image = image
        imageView.contentMode = .scaleAspectFit
        imageView.clipsToBounds = true
        imageView.frame = scrollView.bounds
        imageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scrollView.addSubview(imageView)
        
        let doubleTap = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleDoubleTap(_:))
        )
        doubleTap.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(doubleTap)
        
        return scrollView
    }
    
    func updateUIView(_ scrollView: UIScrollView, context: Context) {
        let imageView = context.coordinator.imageView
        if imageView.image !== image {
            imageView.image = image
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }
    
    final class Coordinator: NSObject, UIScrollViewDelegate {
        let imageView = UIImageView()
        
        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            imageView
        }
        
        // 缩放时保持图片居中
        func scrollViewDidZoom(_ scrollView: UIScrollView) {
            let horizontalInset = max(0, (scrollView.bounds.width - scrollView.contentSize.width) / 2)
            let verticalInset = max(0, (scrollView.bounds.height - scrollView.contentSize.height) / 2)
            scrollView.contentInset = UIEdgeInsets(
                top: verticalInset,
                left: horizontalInset,
                bottom: verticalInset,
                right: horizontalInset
            )
        }
        
        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scrollView = gesture.view as? UIScrollView else { return }
            
            if scrollView.zoomScale > scrollView.minimumZoomScale {
                scrollView.setZoomScale(scrollView.minimumZoomScale, animated: true)
            } else {
                let location = gesture.location(in: imageView)
                let scale = min(scrollView.maximumZoomScale, scrollView.minimumZoomScale * 2.5)
                let width = scrollView.bounds.width / scale
                let height = scrollView.bounds.height / scale
                let zoomRect = CGRect(
                    x: location.x - width / 2,
                    y: location.y - height / 2,
                    width: width,
                    height: height
                )
                scrollView.zoom(to: zoomRect, animated: true)
            }
        }
    }
}
