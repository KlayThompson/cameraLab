//
//  Color.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/1.
//

import SwiftUI

struct ColorTheme {
    let primary = Color("primaryColor")
    let body = Color("BodyColor")
    let secondary = Color("SecondaryColor")
    let background = Color("BackgroundColor")
    let title = Color("TitleColor")
    let subTitle = Color("SubTitleColor")
    let tabBarNormal = Color("TabBarButtonSelectedColor")
    let dager = Color("DangerColor")
    let dark = Color("DarkColor")
}

extension Color {
    init(hex: UInt32) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue)
    }
}
