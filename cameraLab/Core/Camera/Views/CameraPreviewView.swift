//
//  CameraPreviewView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI
import AVFoundation

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession
    
    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.frame = view.bounds
        view.previewLayer = previewLayer
        view.layer.addSublayer(previewLayer)
        return view
    }
    
    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.previewLayer?.frame = uiView.bounds
        if let connection = uiView.previewLayer?.connection,
           connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }
    
    final class PreviewUIView: UIView {
        var previewLayer: AVCaptureVideoPreviewLayer?
        
        override func layoutSubviews() {
            super.layoutSubviews()
            previewLayer?.frame = bounds
        }
    }
}
