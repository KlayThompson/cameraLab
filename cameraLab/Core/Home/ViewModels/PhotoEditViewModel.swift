//
//  PhotoEditViewModel.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI
import CoreLocation
import Combine

@MainActor
final class PhotoEditViewModel: ObservableObject {
    @Published var style: WatermarkStyle
    @Published var metadata: WatermarkMetadata
    @Published var previewImage: UIImage?
    @Published var isRendering = false
    @Published var isSaving = false
    @Published var showSuccess = false
    @Published var errorMessage: String?
    
    let sourceImage: UIImage
    let originalData: Data?
    private var geocodeTask: Task<Void, Never>?
    private var renderTask: Task<Void, Never>?
    
    init(image: UIImage, metadata: WatermarkMetadata, style: WatermarkStyle, originalData: Data? = nil) {
        self.sourceImage = image
        self.metadata = metadata
        self.style = style
        self.originalData = originalData
    }
    
    func resolveLocationIfNeeded() {
        guard metadata.coordinate != nil && metadata.locationText == nil else { return }
        geocodeTask?.cancel()
        geocodeTask = Task { [weak self] in
            guard let self, let coordinate = self.metadata.coordinate else { return }
            let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
            let geocoder = CLGeocoder()
            do {
                let placemarks = try await geocoder.reverseGeocodeLocation(location)
                guard !Task.isCancelled, let placemark = placemarks.first else { return }
                let parts = [placemark.locality, placemark.subLocality, placemark.name].compactMap { $0 }
                let text = parts.joined(separator: " ")
                var updated = self.metadata
                updated.locationText = text.isEmpty ? nil : text
                self.metadata = updated
            } catch {
                // 降级保留坐标显示
            }
        }
    }
    
    func renderPreview() {
        renderTask?.cancel()
        renderTask = Task { [weak self] in
            guard let self else { return }
            self.isRendering = true
            defer { self.isRendering = false }
            
            let renderer = WatermarkRendererFactory.renderer(for: self.style)
            let config = WatermarkConfiguration.default
            
            // 预览降低分辨率以提升交互流畅度
            let maxPreviewWidth: CGFloat = 1200
            let previewSource = self.sourceImage.scaled(toMaxWidth: maxPreviewWidth)
            
            let result = renderer.render(image: previewSource, metadata: self.metadata, config: config)
            
            guard !Task.isCancelled else { return }
            self.previewImage = result ?? self.sourceImage
        }
    }
    
    func save() async {
        guard !isSaving else { return }
        isSaving = true
        defer { isSaving = false }
        
        let renderer = WatermarkRendererFactory.renderer(for: style)
        let config = WatermarkConfiguration.default
        let final = renderer.render(image: sourceImage, metadata: metadata, config: config) ?? sourceImage
        
        do {
            try await PhotoSaver.save(image: final, originalData: originalData, coordinate: metadata.coordinate)
            showSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - Renderer 工厂
enum WatermarkRendererFactory {
    static func renderer(for style: WatermarkStyle) -> WatermarkRendering {
        switch style {
        case .liquidGlass:
            return LiquidGlassRenderer()
        case .classicBorder:
            return ClassicBorderRenderer()
        }
    }
}

// MARK: - UIImage 缩放
extension UIImage {
    func scaled(toMaxWidth maxWidth: CGFloat) -> UIImage {
        guard size.width > maxWidth else { return self }
        let scaleFactor = maxWidth / size.width
        let newSize = CGSize(width: maxWidth, height: size.height * scaleFactor)
        let format = UIGraphicsImageRendererFormat()
        format.scale = self.scale
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            self.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
