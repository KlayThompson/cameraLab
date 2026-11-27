//
//  PhotoPicker.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI
import PhotosUI
import Photos
import UniformTypeIdentifiers

struct PhotoPicker: UIViewControllerRepresentable {
    @Binding var selectedImage: UIImage?
    @Binding var selectedAsset: PHAsset?
    @Binding var selectedOriginalData: Data?
    @Environment(\.dismiss) private var dismiss
    
    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration(photoLibrary: .shared())
        configuration.selectionLimit = 1
        configuration.filter = .images
        configuration.preferredAssetRepresentationMode = .current
        
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }
    
    func updateUIViewController(_ uiViewController: PHPickerViewController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let parent: PhotoPicker
        
        init(_ parent: PhotoPicker) {
            self.parent = parent
        }
        
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            picker.dismiss(animated: true)
            
            guard let result = results.first else { return }
            
            if let identifier = result.assetIdentifier {
                let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [identifier], options: nil)
                Task { @MainActor [weak self] in
                    self?.parent.selectedAsset = fetchResult.firstObject
                }
            }
            
            loadImage(from: result.itemProvider)
        }
        
        /// 优先加载原始文件数据（保留 EXIF 等信息），并据此生成图片，保证两者一致。
        private func loadImage(from provider: NSItemProvider) {
            let typeIdentifier = provider.registeredTypeIdentifiers
                .first { UTType($0)?.conforms(to: .image) == true }
            
            guard let typeIdentifier else {
                loadImageObject(from: provider)
                return
            }
            
            provider.loadDataRepresentation(forTypeIdentifier: typeIdentifier) { [weak self] data, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    if let data, let image = UIImage(data: data) {
                        self.parent.selectedOriginalData = data
                        self.parent.selectedImage = image
                    } else {
                        self.loadImageObject(from: provider)
                    }
                }
            }
        }
        
        private func loadImageObject(from provider: NSItemProvider) {
            guard provider.canLoadObject(ofClass: UIImage.self) else { return }
            provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                Task { @MainActor [weak self] in
                    self?.parent.selectedImage = object as? UIImage
                }
            }
        }
    }
}
