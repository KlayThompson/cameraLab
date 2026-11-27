//
//  LaunchView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/31.
//

import SwiftUI

struct LaunchView: View {
    @StateObject private var vm = LaunchViewModel()
    
    var body: some View {
        ZStack {
            // 深色沉浸背景
            LinearGradient(
                gradient: Gradient(colors: [
                    Color(hex: 0x0a0a14),
                    Color(hex: 0x141426)
                ]),
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            
            VStack(spacing: 0) {
                Spacer().frame(height: 72)
                
                // App 图标
                Image("logo")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 84, height: 84)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.35), radius: 20, x: 0, y: 10)
                
                Text("水印相机")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.top, 20)
                
                Text("拍摄带有专业水印的照片")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(.white.opacity(0.65))
                    .padding(.top, 6)
                
                Spacer().frame(height: 48)
                
                // 权限列表
                VStack(spacing: 12) {
                    PermissionRow(
                        icon: "camera.fill",
                        title: "相机",
                        subtitle: "拍摄照片并实时预览取景",
                        isGranted: vm.isCameraSwitchOn
                    ) {
                        vm.requestCameraPermission()
                    }
                    
                    PermissionRow(
                        icon: "photo.on.rectangle.angled",
                        title: "相册",
                        subtitle: "选取照片添加水印并保存成片",
                        isGranted: vm.isAlbumSwitchOn
                    ) {
                        vm.requestAlbumPermission()
                    }
                    
                    PermissionRow(
                        icon: "location.fill",
                        title: "位置",
                        subtitle: "在水印中显示拍摄地点",
                        isGranted: vm.isLocationSwitchOn
                    ) {
                        vm.requestLocationPermission()
                    }
                }
                .padding(.horizontal, AppUI.pageHorizontalMargin)
                
                Spacer()
                
                // 开始按钮：所有权限通过才可点击
                Button(action: {
                    guard vm.isAllPermissionGranted else { return }
                    vm.loadHomePage()
                }) {
                    Text("开始使用")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(
                            Capsule()
                                .fill(vm.isAllPermissionGranted ? Color.white.opacity(0.22) : Color.white.opacity(0.10))
                        )
                        .glassEffect(.regular, in: .capsule)
                }
                .disabled(!vm.isAllPermissionGranted)
                .padding(.horizontal, AppUI.pageHorizontalMargin)
                
                Text("所有数据仅保存在你的设备本地")
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(.white.opacity(0.5))
                    .padding(.top, 16)
                    .padding(.bottom, 36)
//                PhotoCardView()
            }
        }
    }
}

struct PhotoCardView: View {
    var body: some View {
        ZStack {
            // 1. 底层照片（Liquid Glass 需要丰富多彩的背景来展现折射和高光）
            Image("bg") // 替换为你的图片 Asset 名称
                .resizable()
                .scaledToFill()
                .ignoresSafeArea()
            
            // 2. 上层的液态玻璃 Card View
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .symbolEffect(.bounce, value: true)
                    
                    Text("液态玻璃卡片")
                        .font(.headline)
                        .fontWeight(.semibold)
                }
                .foregroundColor(.primary)
                
                Text("这是运行在 iOS 26+ 的原生 Liquid Glass 效果，它能够实时折射底层照片的光影与色彩。")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                
                HStack {
                    Spacer()
                    Button("了解更多") {
                        // 按钮动作
                    }
                    .buttonStyle(.glass) // 使用苹果原生的玻璃按钮风格
                }
            }
            .padding(20)
            // 核心：应用 iOS 26 原生 Liquid Glass 效果
            .glassEffect(.clear.interactive(true), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            // 关键点：为 clear 玻璃下方垫一层通透的微黑遮罩，保护文字可读性
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.white.opacity(0.15)) // 25% 的不透明黑色，可根据照片明暗自行微调
            )
            .padding(.horizontal, 24) // 让卡片两侧留有空隙，凸显悬浮感
        }
    }
}

// MARK: - 权限行
private struct PermissionRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let isGranted: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: {
            if !isGranted { action() }
        }) {
            HStack(spacing: 16) {
                // 左侧图标
                Image(systemName: icon)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(
                        Circle()
                            .fill(.white.opacity(0.12))
                    )
                    .glassEffect(.regular, in: .circle)
                
                // 文字
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                    
                    Text(subtitle)
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(.white.opacity(0.65))
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // 右侧状态图：已授权 / 未授权
                Image(systemName: isGranted ? "checkmark.circle.fill" : "chevron.forward.circle.fill")
                    .font(.system(size: 28, weight: .medium))
                    .foregroundStyle(isGranted ? Color.green : Color.white.opacity(0.8))
                    .contentTransition(.symbolEffect(.replace))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(.white.opacity(0.08))
            )
            .glassEffect(.regular, in: .rect(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(isGranted)
        .opacity(isGranted ? 0.9 : 1.0)
    }
}
