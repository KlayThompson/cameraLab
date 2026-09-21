//
//  WatermarkMetadata.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import CoreLocation
import Foundation
import UIKit

/// 水印需要显示的信息，由拍摄参数或相册元数据构造。
struct WatermarkMetadata: Sendable, Equatable {
    var date: Date
    var coordinate: CLLocationCoordinate2D?
    var locationText: String?
    var lensName: String
    var zoomText: String
    var deviceName: String
    
    static func == (lhs: WatermarkMetadata, rhs: WatermarkMetadata) -> Bool {
        lhs.date == rhs.date
            && lhs.coordinate?.latitude == rhs.coordinate?.latitude
            && lhs.coordinate?.longitude == rhs.coordinate?.longitude
            && lhs.locationText == rhs.locationText
            && lhs.lensName == rhs.lensName
            && lhs.zoomText == rhs.zoomText
            && lhs.deviceName == rhs.deviceName
    }
    
    init(date: Date = Date(),
         coordinate: CLLocationCoordinate2D? = nil,
         locationText: String? = nil,
         lensName: String = "主摄",
         zoomText: String = "1x",
         deviceName: String = UIDevice.current.model) {
        self.date = date
        self.coordinate = coordinate
        self.locationText = locationText
        self.lensName = lensName
        self.zoomText = zoomText
        self.deviceName = deviceName
    }
    
    var timeString: String {
        WatermarkMetadata.dateFormatter.string(from: date)
    }
    
    var locationDisplayString: String {
        if let text = locationText, !text.isEmpty {
            return text
        }
        if let coordinate = coordinate {
            return String(format: "%.4f°, %.4f°", coordinate.latitude, coordinate.longitude)
        }
        return "位置不可用"
    }
    
    var lensDisplayString: String {
        "\(deviceName) · \(lensName) · \(zoomText)"
    }
    
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy.MM.dd HH:mm"
        return formatter
    }()
}
