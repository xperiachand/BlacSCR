//
//  BlacSCRApp.swift
//  BlacSCR
//
//  Created by ERLMACPD1_02 on 04/09/26.
//

import SwiftUI
import Combine

// MARK: - Shared State
class ScreenState: ObservableObject {
    static let shared = ScreenState()
    @Published var isActive: Bool = false
}

// MARK: - App Entry Point
@main
struct BlacSCRApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @StateObject private var screenState = ScreenState.shared

    var body: some Scene {
        MenuBarExtra {
            LunarDisplayWidgetView()
        } label: {
            // Icon mata: tertutup/dicoret saat BlackOut aktif, terbuka saat normal
            Image(systemName: screenState.isActive ? "eye.slash.fill" : "eye.fill")
                .symbolRenderingMode(.hierarchical)
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Lunar Display Widget View
struct LunarDisplayWidgetView: View {
    @ObservedObject var displayManager = DisplayServicesManager.shared

    var body: some View {
        VStack(spacing: 16) {
            // MARK: - Header: Title & Toggle Switch
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: displayManager.isBlackoutActive ? "eye.slash.fill" : "eye.fill")
                            .foregroundColor(displayManager.isBlackoutActive ? Color(red: 1.0, green: 0.25, blue: 0.4) : Color.white)
                            .font(.system(size: 13, weight: .bold))

                        Text("BlackOut (0 Nits)")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }

                    Text(displayManager.isBlackoutActive ? "Layar Mati Total • Remote Aktif" : "Layar Normal • Siap Remote")
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(displayManager.isBlackoutActive ? Color(red: 1.0, green: 0.35, blue: 0.5) : Color.gray)
                }

                Spacer()

                // Toggle Switch
                Toggle("", isOn: Binding(
                    get: { displayManager.isBlackoutActive },
                    set: { newValue in
                        if newValue {
                            displayManager.enableBlackout()
                        } else {
                            displayManager.disableBlackout()
                        }
                    }
                ))
                .toggleStyle(SwitchToggleStyle(tint: Color(red: 1.0, green: 0.2, blue: 0.38)))
                .labelsHidden()
            }
            .padding(.horizontal, 4)

            // MARK: - Slider 1: Hardware Brightness (0 - 100)
            PillSlider(
                value: Double(displayManager.isBlackoutActive ? 0.0 : displayManager.currentBrightness),
                trackBackground: Color(red: 0.20, green: 0.18, blue: 0.16),
                fillColor: Color(red: 0.32, green: 0.26, blue: 0.20),
                thumbColor: Color(red: 0.99, green: 0.79, blue: 0.58), // Warm Peach/Amber
                thumbTextColor: Color(red: 0.1, green: 0.1, blue: 0.1),
                iconName: nil,
                iconBgColor: nil
            ) { newValue in
                displayManager.userSetBrightness(Float(newValue))
            }

            // MARK: - Slider 2: Sub-zero Dimming / Gamma (0 - 100)
            PillSlider(
                value: Double(displayManager.subzeroDim),
                trackBackground: Color(red: 0.22, green: 0.16, blue: 0.18),
                fillColor: Color(red: 0.85, green: 0.38, blue: 0.45), // Salmon / Rose Pink
                thumbColor: Color(red: 1.0, green: 0.46, blue: 0.56),  // Bright soft pink
                thumbTextColor: Color(red: 0.1, green: 0.1, blue: 0.1),
                iconName: "moon.fill",
                iconBgColor: Color(red: 0.35, green: 0.12, blue: 0.18)
            ) { newValue in
                displayManager.userSetSubzeroDim(Float(newValue))
            }

            // MARK: - Footer
            HStack {
                HStack(spacing: 4) {
                    Text("F1 / F2")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(4)
                        .foregroundColor(.white.opacity(0.85))

                    Text("⌘⇧B")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 2.5)
                        .background(Color.white.opacity(0.12))
                        .cornerRadius(4)
                        .foregroundColor(.white.opacity(0.85))

                    Text("Shortcuts")
                        .font(.system(size: 9.5))
                        .foregroundColor(.gray)
                }

                Spacer()

                Button(action: {
                    NSApplication.shared.terminate(nil)
                }) {
                    Text("Quit")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(.gray)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 2)
            .padding(.top, 2)
        }
        .padding(16)
        .frame(width: 290)
        .background(Color(red: 0.12, green: 0.12, blue: 0.13))
        .cornerRadius(16)
    }
}

// MARK: - Reusable Custom Pill Slider
struct PillSlider: View {
    let value: Double // 0.0 ... 1.0
    let trackBackground: Color
    let fillColor: Color
    let thumbColor: Color
    let thumbTextColor: Color
    let iconName: String?
    let iconBgColor: Color?
    let onEditingChanged: (Double) -> Void

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let thumbDiameter: CGFloat = 30
            let minX = thumbDiameter / 2 + 2
            let maxX = width - thumbDiameter / 2 - 2
            let clampedVal = max(0.0, min(1.0, value))
            let currentX = minX + CGFloat(clampedVal) * (maxX - minX)

            ZStack(alignment: .leading) {
                // Background Track
                Capsule()
                    .fill(trackBackground)

                // Fill portion
                Capsule()
                    .fill(fillColor)
                    .frame(width: max(thumbDiameter, currentX + thumbDiameter / 2))

                // Left Icon (optional)
                if let iconName {
                    ZStack {
                        Circle()
                            .fill(iconBgColor ?? Color.black.opacity(0.3))
                            .frame(width: 22, height: 22)
                        Image(systemName: iconName)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.white.opacity(0.85))
                    }
                    .padding(.leading, 5)
                }

                // Draggable Thumb
                Circle()
                    .fill(thumbColor)
                    .frame(width: thumbDiameter, height: thumbDiameter)
                    .overlay(
                        Text("\(Int(round(clampedVal * 100)))")
                            .font(.system(size: 11.5, weight: .heavy, design: .rounded))
                            .foregroundColor(thumbTextColor)
                    )
                    .shadow(color: Color.black.opacity(0.3), radius: 3, x: 0, y: 1)
                    .position(x: currentX, y: height / 2)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in
                        let clampedX = max(minX, min(maxX, gesture.location.x))
                        let newValue = Double((clampedX - minX) / (maxX - minX))
                        onEditingChanged(max(0.0, min(1.0, newValue)))
                    }
            )
        }
        .frame(height: 34)
    }
}
