//
//  SegmentedPicker.swift
//  cameraLab
//
//  Created by Denis LIU on 2026/9/16.
//

import SwiftUI

struct SegmentedPicker<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    
    var body: some View {
        GeometryReader { geometry in
            let count = CGFloat(items.count)
            let segmentWidth = geometry.size.width / count
            let selectedIndex = items.firstIndex(of: selection) ?? 0
            
            ZStack {
                // 玻璃底
                Capsule()
                    .fill(.white.opacity(0.12))
                    .glassEffect(.regular, in: .capsule)
                
                // 滑块指示器
                Capsule()
                    .fill(.white)
                    .frame(width: segmentWidth - 8, height: geometry.size.height - 8)
                    .position(
                        x: segmentWidth * CGFloat(selectedIndex) + segmentWidth / 2,
                        y: geometry.size.height / 2
                    )
                    .animation(.spring(response: 0.32, dampingFraction: 0.82), value: selection)
                
                // 选项文字
                HStack(spacing: 0) {
                    ForEach(items, id: \.self) { item in
                        Button(action: {
                            selection = item
                        }) {
                            Text(title(item))
                                .font(.system(size: 15, weight: selection == item ? .semibold : .medium))
                                .foregroundStyle(selection == item ? Color.black : Color.white)
                                .frame(width: segmentWidth, height: geometry.size.height)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .contentShape(Rectangle())
            .highPriorityGesture(
                DragGesture(minimumDistance: 10)
                    .onChanged { value in
                        let index = min(max(Int(value.location.x / segmentWidth), 0), items.count - 1)
                        let newItem = items[index]
                        if newItem != selection {
                            selection = newItem
                        }
                    }
            )
        }
    }
}
