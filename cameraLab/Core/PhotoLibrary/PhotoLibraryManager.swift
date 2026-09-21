//
//  PhotoLibraryManager.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import Photos
import UIKit
import CoreLocation
import Combine

@MainActor
final class PhotoLibraryManager: ObservableObject {
    @Published var latestThumbnail: UIImage?
    
    func fetchLatestThumbnail() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else { return }
        
        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.fetchLimit = 1
        
        let result = PHAsset.fetchAssets(with: .image, options: fetchOptions)
        guard let asset = result.firstObject else { return }
        
        let requestOptions = PHImageRequestOptions()
        requestOptions.isSynchronous = false
        requestOptions.deliveryMode = .opportunistic
        requestOptions.resizeMode = .fast
        
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: CGSize(width: 120, height: 120),
            contentMode: .aspectFill,
            options: requestOptions
        ) { [weak self] image, _ in
            Task { @MainActor [weak self] in
                self?.latestThumbnail = image
            }
        }
    }
    
    func deleteAsset(with localIdentifier: String) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.libraryDenied
        }
        
        let assets = PHAsset.fetchAssets(withLocalIdentifiers: [localIdentifier], options: nil)
        guard let asset = assets.firstObject else {
            throw PhotoSaveError.saveFailed(NSError(domain: "cameraLab", code: -1, userInfo: [NSLocalizedDescriptionKey: "找不到该照片"]))
        }
        
        try await PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets([asset] as NSFastEnumeration)
        }
    }
}

// MARK: - 保存成片
enum PhotoSaveError: Error, LocalizedError {
    case renderingFailed
    case libraryDenied
    case saveFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .renderingFailed: return "图片生成失败"
        case .libraryDenied: return "相册权限不足"
        case .saveFailed(let error): return "保存失败: \(error.localizedDescription)"
        }
    }
}

enum PhotoSaver {
    static func save(image: UIImage, originalData: Data? = nil, coordinate: CLLocationCoordinate2D? = nil) async throws {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            throw PhotoSaveError.libraryDenied
        }
        
        let finalData: Data
        if let originalData = originalData,
           let merged = mergeMetadata(from: originalData, into: image, coordinate: coordinate) {
            finalData = merged
        } else {
            guard var jpegData = image.jpegData(compressionQuality: 0.95) else {
                throw PhotoSaveError.renderingFailed
            }
            if let coordinate = coordinate {
                jpegData = jpegDataWithGPS(jpegData: jpegData, coordinate: coordinate)
            }
            finalData = jpegData
        }
        
        try await PHPhotoLibrary.shared().performChanges {
            let creationRequest = PHAssetCreationRequest.forAsset()
            let options = PHAssetResourceCreationOptions()
            options.shouldMoveFile = false
            creationRequest.addResource(with: .photo, data: finalData, options: options)
        }
    }
    
    private static func mergeMetadata(from sourceData: Data, into image: UIImage, coordinate: CLLocationCoordinate2D?) -> Data? {
        guard let source = CGImageSourceCreateWithData(sourceData as CFData, nil) else {
            return nil
        }
        
        // 统一图片方向，避免 CGImage 丢失 UIImage 的 imageOrientation 导致旋转 90°
        let normalizedImage = image.normalized()
        guard let cgImage = normalizedImage.cgImage else {
            return nil
        }
        
        let finalData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(finalData, UTType.jpeg.identifier as CFString, 1, nil) else {
            return nil
        }
        
        var metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] ?? [:]
        // 图片已统一为正常方向，覆盖原图中的 EXIF 方向字段，防止相册再次旋转
        metadata[kCGImagePropertyOrientation as String] = 1
        
        if let coordinate = coordinate {
            let gpsInfo: [String: Any] = [
                kCGImagePropertyGPSLatitude as String: abs(coordinate.latitude),
                kCGImagePropertyGPSLongitude as String: abs(coordinate.longitude),
                kCGImagePropertyGPSLatitudeRef as String: coordinate.latitude >= 0 ? "N" : "S",
                kCGImagePropertyGPSLongitudeRef as String: coordinate.longitude >= 0 ? "E" : "W"
            ]
            metadata[kCGImagePropertyGPSDictionary as String] = gpsInfo
        }
        
        CGImageDestinationAddImage(destination, cgImage, metadata as CFDictionary)
        CGImageDestinationFinalize(destination)
        return finalData as Data
    }
    
    private static func jpegDataWithGPS(jpegData: Data, coordinate: CLLocationCoordinate2D) -> Data {
        guard let source = CGImageSourceCreateWithData(jpegData as CFData, nil),
              let uti = CGImageSourceGetType(source) else {
            return jpegData
        }
        
        let finalData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(finalData, uti, 1, nil) else {
            return jpegData
        }
        
        var metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] ?? [:]
        let gpsInfo: [String: Any] = [
            kCGImagePropertyGPSLatitude as String: abs(coordinate.latitude),
            kCGImagePropertyGPSLongitude as String: abs(coordinate.longitude),
            kCGImagePropertyGPSLatitudeRef as String: coordinate.latitude >= 0 ? "N" : "S",
            kCGImagePropertyGPSLongitudeRef as String: coordinate.longitude >= 0 ? "E" : "W"
        ]
        metadata[kCGImagePropertyGPSDictionary as String] = gpsInfo
        
        CGImageDestinationAddImageFromSource(destination, source, 0, metadata as CFDictionary)
        CGImageDestinationFinalize(destination)
        return finalData as Data
    }
}
