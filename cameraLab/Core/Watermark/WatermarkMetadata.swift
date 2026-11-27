//
//  WatermarkMetadata.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import CoreLocation
import Darwin
import Foundation
import ImageIO
import UIKit

/// 水印需要显示的信息，由拍摄参数或相册元数据构造。
struct WatermarkMetadata: Sendable, Equatable {
    var date: Date
    var coordinate: CLLocationCoordinate2D?
    var locationText: String?
    var lensName: String
    var zoomText: String
    var deviceName: String
    /// 镜头信息，如 "48mm f/1.78 1/1133s ISO64"。
    var lensInfo: String
    
    /// 缺少镜头信息时的兜底展示值。
    static let defaultLensInfo = "24mm f/1.78 1/120s ISO100"
    /// 缺少定位信息（经纬度与地址都没有）时的兜底展示值。
    static let defaultLocationText = "上海市 徐汇区"
    
    static func == (lhs: WatermarkMetadata, rhs: WatermarkMetadata) -> Bool {
        lhs.date == rhs.date
            && lhs.coordinate?.latitude == rhs.coordinate?.latitude
            && lhs.coordinate?.longitude == rhs.coordinate?.longitude
            && lhs.locationText == rhs.locationText
            && lhs.lensName == rhs.lensName
            && lhs.zoomText == rhs.zoomText
            && lhs.deviceName == rhs.deviceName
            && lhs.lensInfo == rhs.lensInfo
    }
    
    init(date: Date = Date(),
         coordinate: CLLocationCoordinate2D? = nil,
         locationText: String? = nil,
         lensName: String = "主摄",
         zoomText: String = "1x",
         deviceName: String = DeviceModel.name,
         lensInfo: String = WatermarkMetadata.defaultLensInfo) {
        self.date = date
        self.coordinate = coordinate
        self.locationText = locationText
        self.lensName = lensName
        self.zoomText = zoomText
        self.deviceName = deviceName
        self.lensInfo = lensInfo
    }
    
    var timeString: String {
        WatermarkMetadata.dateFormatter.string(from: date)
    }
    
    /// 位置文案：优先转换后的地址，其次经纬度，最后兜底默认值。
    var locationDisplayString: String {
        if let text = locationText, !text.isEmpty {
            return text
        }
        if let coordinate = coordinate {
            return String(format: "%.4f°, %.4f°", coordinate.latitude, coordinate.longitude)
        }
        return WatermarkMetadata.defaultLocationText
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

// MARK: - EXIF 镜头信息解析
enum LensInfoFormatter {
    /// 从照片原始数据（JPEG/HEIF）解析镜头参数，解析不到返回 nil。
    static func lensInfo(fromImageData data: Data) -> String? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] else {
            return nil
        }
        
        var parts: [String] = []
        
        // 焦距优先取 35mm 等效值
        let focalLength = exif[kCGImagePropertyExifFocalLenIn35mmFilm] as? Int
            ?? (exif[kCGImagePropertyExifFocalLength] as? Double).map { Int($0.rounded()) }
        if let focalLength {
            parts.append("\(focalLength)mm")
        }
        
        if let fNumber = exif[kCGImagePropertyExifFNumber] as? Double {
            parts.append(String(format: "f/%.2f", fNumber))
        }
        
        if let exposure = exif[kCGImagePropertyExifExposureTime] as? Double, exposure > 0 {
            if exposure >= 1 {
                parts.append(String(format: "%.0fs", exposure))
            } else {
                parts.append("1/\(max(1, Int((1.0 / exposure).rounded())))s")
            }
        }
        
        if let iso = (exif[kCGImagePropertyExifISOSpeedRatings] as? [Int])?.first {
            parts.append("ISO\(iso)")
        }
        
        return parts.isEmpty ? nil : parts.joined(separator: " ")
    }
}

// MARK: - 设备型号
enum DeviceModel {
    /// 当前设备市场型号，如 "iPhone 15 Pro"；无法识别时兜底 "iPhone"。
    static var name: String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let mirror = Mirror(reflecting: systemInfo.machine)
        let identifier = mirror.children.reduce(into: "") { result, element in
            guard let value = element.value as? Int8, value != 0 else { return }
            result.append(Character(UnicodeScalar(UInt8(bitPattern: value))))
        }
        return marketingNames[identifier] ?? "iPhone"
    }
    
    private static let marketingNames: [String: String] = [
        "iPhone8,1": "iPhone 6s", "iPhone8,2": "iPhone 6s Plus", "iPhone8,4": "iPhone SE",
        "iPhone9,1": "iPhone 7", "iPhone9,3": "iPhone 7",
        "iPhone9,2": "iPhone 7 Plus", "iPhone9,4": "iPhone 7 Plus",
        "iPhone10,1": "iPhone 8", "iPhone10,4": "iPhone 8",
        "iPhone10,2": "iPhone 8 Plus", "iPhone10,5": "iPhone 8 Plus",
        "iPhone10,3": "iPhone X", "iPhone10,6": "iPhone X",
        "iPhone11,2": "iPhone XS", "iPhone11,4": "iPhone XS Max", "iPhone11,6": "iPhone XS Max",
        "iPhone11,8": "iPhone XR",
        "iPhone12,1": "iPhone 11", "iPhone12,3": "iPhone 11 Pro", "iPhone12,5": "iPhone 11 Pro Max",
        "iPhone12,8": "iPhone SE (2nd generation)",
        "iPhone13,1": "iPhone 12 mini", "iPhone13,2": "iPhone 12",
        "iPhone13,3": "iPhone 12 Pro", "iPhone13,4": "iPhone 12 Pro Max",
        "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max",
        "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13", "iPhone14,6": "iPhone SE (3rd generation)",
        "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus",
        "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
        "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus",
        "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
        "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
        "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus", "iPhone17,5": "iPhone 16e",
        "iPhone18,1": "iPhone 17 Pro", "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,3": "iPhone 17", "iPhone18,4": "iPhone Air",
        "iPhone19,2": "iPhone 18 Pro", "iPhone19,3": "iPhone 18 Pro Max", "iPhone19,4": "iPhone Duo"
    ]
}
