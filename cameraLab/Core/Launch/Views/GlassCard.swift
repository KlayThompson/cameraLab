//
//  GlassCard.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/1.
//

import SwiftUI

struct LiquidGlassCard: View {
    
    // MARK: 可配置属性
    let leftImage: Image
    let mainTitle: String
    let subTitle: String
    let switchIsOn: Bool
    let switchAction: (() -> Void)?
    
    var body: some View {
        LiquidGlassContainer {
            HStack(spacing: 12) {
                LeftImageView(image: leftImage)
                
                CenterTextView(
                    mainTitle: mainTitle,
                    subTitle: subTitle
                )
                RightSwitchView(isOn: switchIsOn, onTap: switchAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
        }
    }
}

// MARK: - 左侧图片组件
struct LeftImageView: View {
    let image: Image
    
    var body: some View {
        image
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(width: 40, height: 40)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - 中间文字组件
struct CenterTextView: View {
    let mainTitle: String
    let subTitle: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 主标题
            Text(mainTitle)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(.primary)
                .lineLimit(1)
            
            // 副标题
            Text(subTitle)
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - 右侧开关组件
struct RightSwitchView: View {
    let isOn: Bool
    let onTap: (() -> Void)?
    
    var body: some View {
        Toggle(isOn: .constant(isOn)) {
            EmptyView()
        }
        .labelsHidden()
        .disabled(true)
        .onTapGesture {
            onTap?()
        }
    }
}

struct LiquidGlassContainer<Content: View>: View {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    var body: some View {
        content
        .glassEffect(.regular, in: .rect(cornerRadius:12))
    }
}



