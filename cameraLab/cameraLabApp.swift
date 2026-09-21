//
//  cameraLabApp.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/28.
//

import SwiftUI

@main
struct cameraLabApp: App {
    @ObservedObject private var userManager = UserManager.shared
    
    var body: some Scene {
        WindowGroup {
            if userManager.isGrantPermission {
                HomeView()
            } else {
                LaunchView()
            }
        }
    }
}
