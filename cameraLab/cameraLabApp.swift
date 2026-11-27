//
//  cameraLabApp.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/28.
//

import SwiftUI
import UIKit

@main
struct cameraLabApp: App {
    @ObservedObject private var userManager = UserManager.shared
    
    var body: some Scene {
        WindowGroup {
            Group {
                if userManager.isGrantPermission {
                    HomeView()
                } else {
                    LaunchView()
                }
            }
            // 从系统设置返回时重新校验权限，用户可能已关闭授权
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in
                userManager.refreshAuthorization()
            }
        }
    }
}
