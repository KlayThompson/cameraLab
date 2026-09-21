//
//  WatermarkConfiguration.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import UIKit

/// 水印全局配置中心，新增水印样式时只需扩展对应 Renderer。
struct WatermarkConfiguration {
    // MARK: 开关
    var showAppleLogo = true
    var showTime = true
    var showLocation = true
    var showLensInfo = true
    
    // MARK: 经典边框（基准按 1200pt 短边参考）
    var borderSize: CGFloat = 54
    var bottomExtraHeight: CGFloat = 220
    var classicBorderColor: UIColor = .white
    
    // MARK: 液态玻璃卡片（基准按 1200pt 短边参考）
    var glassCardHeight: CGFloat = 110
    var glassCardBottomMargin: CGFloat = 16
    var glassCardHorizontalMargin: CGFloat = 16
    var glassCardCornerRadius: CGFloat = 100
    var glassBlurRadius: CGFloat = 18
    var glassBrightness: CGFloat = 0.06
    var glassSaturation: CGFloat = 1.05
    var glassWhiteOverlayAlpha: CGFloat = 0.08
    var glassShadowOpacity: CGFloat = 0.22
    var glassShadowRadius: CGFloat = 24
    var glassShadowOffset: CGSize = CGSize(width: 0, height: 8)
    
    // MARK: 字体与颜色（基准按 1200pt 短边参考）
    var titleFont: UIFont = UIFont.systemFont(ofSize: 20, weight: .semibold)
    var bodyFont: UIFont = UIFont.systemFont(ofSize: 16, weight: .medium)
    var captionFont: UIFont = UIFont.systemFont(ofSize: 14, weight: .regular)
    var primaryTextColor: UIColor = .white
    var secondaryTextColor: UIColor = UIColor(white: 1.0, alpha: 0.82)
    var classicTextColor: UIColor = .black
    
    static let `default` = WatermarkConfiguration()
}
