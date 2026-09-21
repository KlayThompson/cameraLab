//
//  ContentView.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/8/28.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack {
            Image("logo")
                .imageScale(.large)
                .foregroundStyle(.tint)
            Text("Hello, world!")
        }
        .padding()
    }
}

