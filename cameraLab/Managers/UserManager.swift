//
//  UserManager.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/31.
//

import SwiftUI
import Combine

class UserManager : ObservableObject {
    static let shared = UserManager()

    @AppStorage("isGrantPermission") var isGrantPermission: Bool = false

    func grantSuccess() {
        isGrantPermission = true
    }
}
