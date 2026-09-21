//
//  WatermarkStyle.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import Foundation

enum WatermarkStyle: String, CaseIterable, Identifiable, Sendable {
    case liquidGlass = "Liquid"
    case classicBorder = "Classic"
    
    var id: String { rawValue }
    var title: String { rawValue }
}
