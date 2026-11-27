//
//  WatermarkRenderer.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import UIKit
import CoreImage
import SwiftUI

protocol WatermarkRendering {
    func render(image: UIImage, metadata: WatermarkMetadata, config: WatermarkConfiguration) -> UIImage?
}

// MARK: - 共享绘制辅助
enum WatermarkRendererHelpers {
    static let ciContext = CIContext(options: [.useSoftwareRenderer: false])
    
    static func appleLogoImage(size: CGFloat, color: UIColor) -> UIImage? {
        let config = UIImage.SymbolConfiguration(pointSize: size, weight: .medium)
        guard let image = UIImage(systemName: "apple.logo", withConfiguration: config) else {
            return nil
        }
        return image.withTintColor(color, renderingMode: .alwaysOriginal)
    }
    
    static func textAttributes(font: UIFont, color: UIColor, alignment: NSTextAlignment = .center) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail
        return [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
    }
    
    static func vibrancyAttributes(font: UIFont, color: UIColor, alignment: NSTextAlignment = .left) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = .byTruncatingTail
        let shadow = NSShadow()
        shadow.shadowOffset = CGSize(width: 0, height: 1)
        shadow.shadowBlurRadius = 2
        shadow.shadowColor = UIColor.black.withAlphaComponent(0.35)
        return [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph,
            .shadow: shadow
        ]
    }
    
    /// 按图片短边计算缩放系数，基准为 1200pt。
    static func scaleFactor(for size: CGSize) -> CGFloat {
        min(size.width, size.height) / 1200.0
    }
}

// MARK: - 经典边框渲染器
final class ClassicBorderRenderer: WatermarkRendering {
    func render(image: UIImage, metadata: WatermarkMetadata, config: WatermarkConfiguration) -> UIImage? {
        let source = image.normalized()
        let s = WatermarkRendererHelpers.scaleFactor(for: source.size)
        let border = config.borderSize * s
        let bottomExtra = config.bottomExtraHeight * s
        
        let targetSize = CGSize(
            width: source.size.width + border * 2,
            height: source.size.height + border * 2 + bottomExtra
        )
        
        let format = UIGraphicsImageRendererFormat()
        format.scale = source.scale
        format.opaque = true
        
        return UIGraphicsImageRenderer(size: targetSize, format: format).image { ctx in
            let context = ctx.cgContext
            
            // 白底
            config.classicBorderColor.setFill()
            context.fill(CGRect(origin: .zero, size: targetSize))
            
            // 原图
            let imageRect = CGRect(x: border, y: border,
                                   width: source.size.width, height: source.size.height)
            source.draw(in: imageRect)
            
            // 底部信息区
            let bottomRect = CGRect(
                x: border,
                y: border + source.size.height,
                width: source.size.width,
                height: border + bottomExtra
            )
            drawClassicContent(in: bottomRect, context: context, metadata: metadata, config: config, scale: s)
        }
    }
    
    private func drawClassicContent(in rect: CGRect, context: CGContext,
                                    metadata: WatermarkMetadata, config: WatermarkConfiguration, scale: CGFloat) {
        let textColor = config.classicTextColor
        let spacing: CGFloat = 14 * scale
        
        let titleFont = config.titleFont.withSize(config.titleFont.pointSize * scale)
        let bodyFont = config.bodyFont.withSize(config.bodyFont.pointSize * scale)
        let captionFont = config.captionFont.withSize(config.captionFont.pointSize * scale)
        
        let logoSize = CGSize(width: 38 * scale, height: 38 * scale)
        
        // 计算内容总高度以居中
        let logoH = config.showAppleLogo ? logoSize.height : 0
        let timeH = config.showTime ? ceil(metadata.timeString.height(withConstrainedWidth: rect.width, font: titleFont)) : 0
        let locH = config.showLocation ? ceil(metadata.locationDisplayString.height(withConstrainedWidth: rect.width, font: bodyFont)) : 0
        let lensH = config.showLensInfo ? ceil(metadata.lensDisplayString.height(withConstrainedWidth: rect.width, font: captionFont)) : 0
        
        let itemCount = (config.showAppleLogo ? 1 : 0) + (config.showTime ? 1 : 0) + (config.showLocation ? 1 : 0) + (config.showLensInfo ? 1 : 0)
        let spacingCount = max(itemCount - 1, 0)
        let totalH = logoH + timeH + locH + lensH + CGFloat(spacingCount) * spacing
        var y = rect.midY - totalH / 2 + (logoH > 0 ? logoH / 2 : 0)
        
        if config.showAppleLogo,
           let logo = WatermarkRendererHelpers.appleLogoImage(size: logoSize.width, color: textColor) {
            let logoRect = CGRect(x: rect.midX - logoSize.width / 2,
                                  y: y - logoSize.height / 2,
                                  width: logoSize.width, height: logoSize.height)
            logo.draw(in: logoRect)
            y += logoSize.height / 2 + spacing
        }
        
        if config.showTime {
            let attrs = WatermarkRendererHelpers.textAttributes(font: titleFont, color: textColor)
            metadata.timeString.draw(in: CGRect(x: rect.minX, y: y, width: rect.width, height: timeH), withAttributes: attrs)
            y += timeH + spacing
        }
        
        if config.showLocation {
            let attrs = WatermarkRendererHelpers.textAttributes(font: bodyFont, color: textColor)
            metadata.locationDisplayString.draw(in: CGRect(x: rect.minX, y: y, width: rect.width, height: locH), withAttributes: attrs)
            y += locH + spacing
        }
        
        if config.showLensInfo {
            let attrs = WatermarkRendererHelpers.textAttributes(font: captionFont, color: textColor.withAlphaComponent(0.65))
            metadata.lensDisplayString.draw(in: CGRect(x: rect.minX, y: y, width: rect.width, height: lensH), withAttributes: attrs)
        }
    }
}

// MARK: - 液态玻璃渲染器 (iOS 26+ 原生实现)
final class LiquidGlassRenderer: WatermarkRendering {
    @MainActor
    func render(image: UIImage, metadata: WatermarkMetadata, config: WatermarkConfiguration) -> UIImage? {
        let source = image.normalized()
        let s = WatermarkRendererHelpers.scaleFactor(for: source.size)
        
        // 使用 SwiftUI 组合视图
        let composition = WatermarkCompositionView(
            source: source,
            metadata: metadata,
            config: config,
            scale: s
        )
        
        // 使用 iOS 原生 ImageRenderer 进行渲染，完美捕获 .glassEffect
        let renderer = ImageRenderer(content: composition)
        renderer.scale = source.scale
        return renderer.uiImage
    }
}

// MARK: - 液态玻璃水印视图 (完全匹配 PhotoCardView 样式)
private struct WatermarkCompositionView: View {
    let source: UIImage
    let metadata: WatermarkMetadata
    let config: WatermarkConfiguration
    let scale: CGFloat
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // 1. 底层原始照片
            Image(uiImage: source)
                .resizable()
                .aspectRatio(contentMode: .fill)
            
            // 2. 上层液态玻璃卡片
            HStack(alignment: .center, spacing: 20 * scale) {
                // 左侧：左上型号、左下拍摄时间
                VStack(alignment: .leading, spacing: 8 * scale) {
                    Text(metadata.deviceName)
                        .font(.system(size: 42 * scale, weight: .bold, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    
                    if config.showTime {
                        Text(metadata.timeString)
                            .font(.system(size: 24 * scale, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                
                Spacer(minLength: 0)
                
                // 右侧：Apple Logo ｜ 分割线 ｜ 右上镜头信息、右下位置
                HStack(alignment: .center, spacing: 18 * scale) {
                    if config.showAppleLogo {
                        Image(systemName: "apple.logo")
                            .font(.system(size: 42 * scale))
                            .foregroundStyle(.primary)
                    }
                    
                    // Apple Logo 右侧的分割线
                    Rectangle()
                        .fill(.primary.opacity(0.2))
                        .frame(width: 1.5 * scale, height: 64 * scale)
                    
                    VStack(alignment: .leading, spacing: 8 * scale) {
                        if config.showLensInfo {
                            Text(metadata.lensInfo)
                                .font(.system(size: 24 * scale, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        
                        if config.showLocation {
                            Text(metadata.locationDisplayString)
                                .font(.system(size: 24 * scale, weight: .medium))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .padding(.horizontal, 36 * scale)
            // 核心：高度加高，确保文字清晰且比例协调
            .frame(maxWidth: .infinity)
            .frame(height: 180 * scale) 
            // 核心：应用 iOS 26 原生 Liquid Glass 效果，不再手动写高斯模糊
            .glassEffect(.clear.interactive(true), in: RoundedRectangle(cornerRadius: (180 * scale)/2, style: .continuous))
            // 关键点：匹配 PhotoCardView 的微白遮罩
            .background(
                RoundedRectangle(cornerRadius: (180 * scale)/2, style: .continuous)
                    .fill(.clear)
            )
            .padding(.horizontal, config.glassCardHorizontalMargin * scale)
            .padding(.bottom, config.glassCardBottomMargin * scale)
        }
        // 确保容器尺寸与原图完全一致
        .frame(width: source.size.width, height: source.size.height)
    }
}

// MARK: - UIImage 扩展
extension UIImage {
    /// 将图片方向统一为 .up，便于后续裁剪与绘制。
    func normalized() -> UIImage {
        guard imageOrientation != .up else { return self }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

extension String {
    fileprivate func height(withConstrainedWidth width: CGFloat, font: UIFont) -> CGFloat {
        let constraintRect = CGSize(width: width, height: .greatestFiniteMagnitude)
        let boundingBox = self.boundingRect(with: constraintRect,
                                            options: [.usesLineFragmentOrigin, .usesFontLeading],
                                            attributes: [.font: font],
                                            context: nil)
        return ceil(boundingBox.height)
    }
}
