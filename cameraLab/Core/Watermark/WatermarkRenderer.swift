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

// MARK: - 液态玻璃渲染器
final class LiquidGlassRenderer: WatermarkRendering {
    func render(image: UIImage, metadata: WatermarkMetadata, config: WatermarkConfiguration) -> UIImage? {
        let source = image.normalized()
        let size = source.size
        let scale = source.scale
//        let s = WatermarkRendererHelpers.scaleFactor(for: size)
        let s = 1.0 // 固定倍率
        
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = false
        
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let context = ctx.cgContext
            
            // 原图
            source.draw(in: CGRect(origin: .zero, size: size))
            
            let cardRect = CGRect(
                x: config.glassCardHorizontalMargin * s,
                y: size.height - config.glassCardHeight * s - config.glassCardBottomMargin * s,
                width: size.width - config.glassCardHorizontalMargin * s * 2,
                height: config.glassCardHeight
            )
            
            drawLiquidCard(in: cardRect, source: source, context: context,
                           metadata: metadata, config: config, scale: scale, pixelScale: s)
        }
    }
    
    private func drawLiquidCard(in cardRect: CGRect, source: UIImage, context: CGContext,
                                metadata: WatermarkMetadata, config: WatermarkConfiguration,
                                scale: CGFloat, pixelScale: CGFloat) {
        let cornerRadius = min(config.glassCardCornerRadius * pixelScale, cardRect.height / 2)
        let path = UIBezierPath(roundedRect: cardRect, cornerRadius: cornerRadius).cgPath
        
        context.saveGState()
        context.addPath(path)
        context.clip()
        
        // 柔和投影
        context.setShadow(
            offset: CGSize(width: 0, height: config.glassShadowOffset.height * pixelScale),
            blur: config.glassShadowRadius * pixelScale,
            color: UIColor.black.withAlphaComponent(config.glassShadowOpacity).cgColor
        )
        
        // 1. 背景采样模糊层
        if let cgImage = source.cgImage,
           let blurredCGImage = blurredBackground(from: cgImage, cardRect: cardRect, scale: scale,
                                                  blurRadius: config.glassBlurRadius * pixelScale,
                                                  brightness: config.glassBrightness,
                                                  saturation: config.glassSaturation) {
            let blurred = UIImage(cgImage: blurredCGImage, scale: scale, orientation: .up)
            blurred.draw(in: cardRect)
        } else {
            UIColor.white.withAlphaComponent(0.12).setFill()
            context.fill(cardRect)
        }
        
        // 2. 色彩提亮层：通过 filter 已在 blurredBackground 中处理
        // 3. 半透明白色覆盖层
        UIColor.white.withAlphaComponent(config.glassWhiteOverlayAlpha).setFill()
        context.fill(cardRect)
        
        context.restoreGState()
        
        // 4. 玻璃厚度高光（只保留顶部和左侧亮边，避免中间发暗）
        context.saveGState()
        // 顶部高光
        let topLine = UIBezierPath()
        topLine.move(to: CGPoint(x: cardRect.minX + cornerRadius, y: cardRect.minY + 1.5 * pixelScale))
        topLine.addLine(to: CGPoint(x: cardRect.maxX - cornerRadius, y: cardRect.minY + 1.5 * pixelScale))
        context.addPath(topLine.cgPath)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.20).cgColor)
        context.setLineWidth(1.5 * pixelScale)
        context.setLineCap(.round)
        context.strokePath()
        
        // 左侧高光
        let leftLine = UIBezierPath()
        leftLine.move(to: CGPoint(x: cardRect.minX + 1.5 * pixelScale, y: cardRect.minY + cornerRadius))
        leftLine.addLine(to: CGPoint(x: cardRect.minX + 1.5 * pixelScale, y: cardRect.maxY - cornerRadius))
        context.addPath(leftLine.cgPath)
        context.setStrokeColor(UIColor.white.withAlphaComponent(0.10).cgColor)
        context.setLineWidth(1.0 * pixelScale)
        context.strokePath()
        context.restoreGState()
        
        // 5. 内容层
        drawLiquidContent(in: cardRect, metadata: metadata, config: config, scale: pixelScale)
    }
    
    private func blurredBackground(from cgImage: CGImage, cardRect: CGRect, scale: CGFloat,
                                   blurRadius: CGFloat, brightness: CGFloat, saturation: CGFloat) -> CGImage? {
        let ciImage = CIImage(cgImage: cgImage)
        let cropRect = cardRect.applying(CGAffineTransform(scaleX: scale, y: scale))
        let cropped = ciImage.cropped(to: cropRect)
        
        guard let blurFilter = CIFilter(name: "CIGaussianBlur") else { return nil }
        blurFilter.setValue(cropped, forKey: kCIInputImageKey)
        blurFilter.setValue(blurRadius, forKey: kCIInputRadiusKey)
        guard let blurred = blurFilter.outputImage else { return nil }
        
        guard let colorFilter = CIFilter(name: "CIColorControls") else { return nil }
        colorFilter.setValue(blurred, forKey: kCIInputImageKey)
        colorFilter.setValue(brightness, forKey: kCIInputBrightnessKey)
        colorFilter.setValue(saturation, forKey: kCIInputSaturationKey)
        guard let output = colorFilter.outputImage else { return nil }
        
        return WatermarkRendererHelpers.ciContext.createCGImage(output, from: output.extent)
    }
    
    private func drawLiquidContent(in rect: CGRect, metadata: WatermarkMetadata, config: WatermarkConfiguration, scale: CGFloat) {
        let horizontalPadding: CGFloat = 26 * scale
        let contentRect = rect.insetBy(dx: horizontalPadding, dy: 0)
        let textColor = config.primaryTextColor
        let secondaryColor = config.secondaryTextColor
        
        let titleFont = config.titleFont.withSize(config.titleFont.pointSize * scale)
        let bodyFont = config.bodyFont.withSize(config.bodyFont.pointSize * scale)
        let captionFont = config.captionFont.withSize(config.captionFont.pointSize * scale)
        let logoSize = CGSize(width: 38 * scale, height: 38 * scale)
        
        let titleAttrs = WatermarkRendererHelpers.vibrancyAttributes(font: titleFont, color: textColor, alignment: .left)
        let subAttrs = WatermarkRendererHelpers.vibrancyAttributes(font: captionFont, color: secondaryColor, alignment: .left)
        let rightAttrs = WatermarkRendererHelpers.vibrancyAttributes(font: bodyFont, color: secondaryColor, alignment: .right)
        
        // 左列：设备名 + 时间
        let leftColumnWidth = contentRect.width * 0.52
        let deviceH = metadata.deviceName.height(withConstrainedWidth: leftColumnWidth, font: titleFont)
        let timeH = metadata.timeString.height(withConstrainedWidth: leftColumnWidth, font: captionFont)
        let leftStackH = deviceH + timeH + 4 * scale
        let centerY = rect.midY + 2 * scale
        var leftY = centerY - leftStackH / 2
        
        if config.showTime {
            metadata.deviceName.draw(in: CGRect(x: contentRect.minX, y: leftY, width: leftColumnWidth, height: deviceH), withAttributes: titleAttrs)
            leftY += deviceH + 4 * scale
            metadata.timeString.draw(in: CGRect(x: contentRect.minX, y: leftY, width: leftColumnWidth, height: timeH), withAttributes: subAttrs)
        }
        
        // 右列：Apple Logo + 镜头信息
        let rightColumnWidth = contentRect.width * 0.45
        let rightColumnX = contentRect.maxX - rightColumnWidth
        let lensH = metadata.lensDisplayString.height(withConstrainedWidth: rightColumnWidth, font: bodyFont)
        
        if config.showAppleLogo,
           let logo = WatermarkRendererHelpers.appleLogoImage(size: logoSize.width, color: textColor) {
            let logoRect = CGRect(
                x: rightColumnX + rightColumnWidth - logoSize.width,
                y: centerY - logoSize.height / 2 - lensH / 2 - 4 * scale,
                width: logoSize.width,
                height: logoSize.height
            )
            logo.draw(in: logoRect)
        }
        
        if config.showLensInfo {
            let lensY = centerY + logoSize.height / 2 + 4 * scale
            metadata.lensDisplayString.draw(in: CGRect(x: rightColumnX, y: lensY, width: rightColumnWidth, height: lensH), withAttributes: rightAttrs)
        }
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
