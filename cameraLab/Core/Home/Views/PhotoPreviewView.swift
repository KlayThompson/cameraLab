//
//  PhotoPreviewView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI
import Photos

struct PhotoPreviewView: View {
    let image: UIImage
    let asset: PHAsset?
    let defaultStyle: WatermarkStyle
    let metadata: WatermarkMetadata
    let originalData: Data?
    let onEdit: (UIImage, WatermarkMetadata, Data?) -> Void
    let onComplete: () -> Void
    
    @StateObject private var photoLibraryManager = PhotoLibraryManager()
    @State private var addWatermark = false
    @State private var showDeleteAlert = false
    @State private var showFirstDeleteWarning = false
    @State private var isDeleting = false
    @State private var errorMessage: String?
    @Environment(\.dismiss) private var dismiss
    
    @AppStorage("hasShownDeletePhotoWarning") private var hasShownDeletePhotoWarning = false
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black.ignoresSafeArea()
                
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                VStack(spacing: 0) {
                    HStack {
                        closeButton
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, geometry.safeAreaInsets.top + 8)
                    
                    Spacer()
                    
                    bottomBar
                        .padding(.horizontal, 24)
                        .padding(.bottom, geometry.safeAreaInsets.bottom + 16)
                }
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
    
    // MARK: - 关闭按钮
    private var closeButton: some View {
        Button(action: {
            onComplete()
        }) {
            Image(systemName: "xmark")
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
            watermarkToggle
            Spacer()
            deleteButton
        }
    }
    
    // MARK: - 添加水印开关
    private var watermarkToggle: some View {
        Button(action: {
            addWatermark.toggle()
            if addWatermark {
                onEdit(image, metadata, originalData)
            }
        }) {
            HStack(spacing: 6) {
                Image(systemName: addWatermark ? "checkmark.square.fill" : "square")
                    .font(.system(size: 16, weight: .semibold))
                Text("添加水印")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(.white.opacity(0.15))
                    .glassEffect(.regular, in: .capsule)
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
            HStack(spacing: 6) {
                Image(systemName: "trash")
                    .font(.system(size: 16, weight: .semibold))
                Text("删除")
                    .font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                Capsule()
                    .fill(.white.opacity(0.15))
                    .glassEffect(.regular, in: .capsule)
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
