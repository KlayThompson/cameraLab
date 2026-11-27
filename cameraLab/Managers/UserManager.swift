//
//  UserManager.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/31.
//

import SwiftUI
import Combine
import AVFoundation
import Photos
import CoreLocation

class UserManager : ObservableObject {
    static let shared = UserManager()

    /// 是否已通过全部授权（相机、相册、位置）。
    /// 以系统真实授权状态为准，避免用户事后在系统设置中关闭权限后仍停留在首页。
    @Published private(set) var isGrantPermission: Bool

    private init() {
        isGrantPermission = UserManager.hasAllPermissionsGranted()
    }

    /// 重新读取系统真实授权状态并同步本地状态。
    func refreshAuthorization() {
        isGrantPermission = UserManager.hasAllPermissionsGranted()
    }

    private static func hasAllPermissionsGranted() -> Bool {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else { return false }

        let albumStatus = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard albumStatus == .authorized || albumStatus == .limited else { return false }

        let locationStatus = CLLocationManager().authorizationStatus
        return locationStatus == .authorizedWhenInUse || locationStatus == .authorizedAlways
    }
}
