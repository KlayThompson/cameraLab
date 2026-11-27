//
//  PhotoEditView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI

struct PhotoEditView: View {
    @StateObject private var vm: PhotoEditViewModel
    let onComplete: () -> Void
    @Environment(\.dismiss) private var dismiss
    
    init(image: UIImage, metadata: WatermarkMetadata, style: WatermarkStyle, originalData: Data? = nil, onComplete: @escaping () -> Void) {
        _vm = StateObject(wrappedValue: PhotoEditViewModel(image: image, metadata: metadata, style: style, originalData: originalData))
        self.onComplete = onComplete
    }
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                styleSwitcher
                    .padding(.top, 12)
                
                previewArea
                
                bottomBar
                    .padding(.bottom, 24)
            }
        }
        .task(id: vm.style) {
            vm.renderPreview()
        }
        .task(id: vm.metadata) {
            vm.renderPreview()
        }
        .onAppear {
            vm.renderPreview()
            vm.resolveLocationIfNeeded()
        }
        .overlay {
            if vm.isSaving {
                Color.black.opacity(0.5)
                    .ignoresSafeArea()
                ProgressView()
                    .scaleEffect(1.3)
                    .tint(.white)
            }
        }
        .alert("保存成功", isPresented: $vm.showSuccess) {
            Button("确定") {
                onComplete()
                dismiss()
            }
        } message: {
            Text("照片已保存到相册")
        }
        .alert("出错了", isPresented: .constant(vm.errorMessage != nil)) {
            Button("确定") { vm.errorMessage = nil }
        } message: {
            Text(vm.errorMessage ?? "")
        }
    }
    
    // MARK: - 预览区域（支持双指缩放、双击放大）
    private var previewArea: some View {
        Group {
            if let preview = vm.previewImage {
                ZoomableImageView(image: preview)
            } else {
                ProgressView()
                    .scaleEffect(1.2)
                    .tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 12)
    }
    
    // MARK: - 样式切换
    private var styleSwitcher: some View {
        SegmentedPicker(
            items: WatermarkStyle.allCases,
            selection: $vm.style,
            title: { $0.title }
        )
        .frame(width: 220, height: 38)
        .padding(.top, 12)
    }
    
    // MARK: - 底部操作栏
    private var bottomBar: some View {
        HStack(spacing: 0) {
            Button("取消") {
                dismiss()
            }
            .font(.system(size: 17, weight: .medium))
            .foregroundStyle(.white)
            
            Spacer()
            
            Button(action: {
                Task { await vm.save() }
            }) {
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(
                        Circle()
                            .fill(.white.opacity(0.2))
                            .glassEffect(.regular, in: .circle)
                    )
            }
            .disabled(vm.isRendering || vm.isSaving)
        }
        .padding(.horizontal, 24)
    }
}
