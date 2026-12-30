//
//  AppDelegate.swift
//  BlacSCR
//
//  Created by ERLMACPD1_02 on 04/09/26.
//

import AppKit

class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - Properties
    private var globalEventMonitor: Any?
    private var localEventMonitor: Any?
    private var screenState: ScreenState { .shared }
    private var displayManager: DisplayServicesManager { .shared }

    // MARK: - App Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide app icon from macOS Dock (Menu Bar Only / Accessory App)
        NSApp.setActivationPolicy(.accessory)

        setupKeyboardShortcut()
        setupScreenChangeObserver()
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Safety: Always restore screen hardware on exit
        displayManager.cancelTimer()
        displayManager.disableBlackout()

        if let monitor = globalEventMonitor { NSEvent.removeMonitor(monitor) }
        if let monitor = localEventMonitor  { NSEvent.removeMonitor(monitor) }
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Keyboard Shortcuts & Media Keys (⌘ ⇧ B, F1, F2)

    private func setupKeyboardShortcut() {
        let mask: NSEvent.EventTypeMask = [.keyDown, .systemDefined]

        // Global — aktif meski app tidak fokus
        globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            self?.handleKeyEvent(event)
        }
        // Local — aktif saat app fokus
        localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return event }
            return self.handleKeyEvent(event) ? nil : event
        }
    }

    @discardableResult
    private func handleKeyEvent(_ event: NSEvent) -> Bool {
        // 1. Magic Keyboard Media Keys (F1 Brightness Down, F2 Brightness Up)
        if event.type == .systemDefined && event.subtype.rawValue == 8 {
            let keyCode = (event.data1 & 0xFFFF0000) >> 16
            let keyFlags = (event.data1 & 0x0000FF00) >> 8
            let isKeyDown = (keyFlags == 0x0A)

            if isKeyDown {
                if keyCode == 3 { // NX_KEYTYPE_BRIGHTNESS_DOWN (F1)
                    DispatchQueue.main.async { [weak self] in
                        self?.displayManager.stepBrightnessDown()
                    }
                    return true
                } else if keyCode == 2 { // NX_KEYTYPE_BRIGHTNESS_UP (F2)
                    DispatchQueue.main.async { [weak self] in
                        self?.displayManager.stepBrightnessUp()
                    }
                    return true
                }
            }
            return false
        }

        // 2. Standard Key Down Events
        if event.type == .keyDown {
            // Function keys (if F1 / F2 are set as standard function keys)
            if event.keyCode == 122 || event.keyCode == 145 { // F1
                DispatchQueue.main.async { [weak self] in
                    self?.displayManager.stepBrightnessDown()
                }
                return true
            }
            if event.keyCode == 120 || event.keyCode == 144 { // F2
                DispatchQueue.main.async { [weak self] in
                    self?.displayManager.stepBrightnessUp()
                }
                return true
            }

            // Toggle Shortcut: ⌘ ⇧ B
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == [.command, .shift], event.keyCode == 11 { // keyCode 11 = 'b'
                DispatchQueue.main.async { [weak self] in self?.toggleBlackScreen() }
                return true
            }
        }

        return false
    }

    // MARK: - Screen Change Observer

    private func setupScreenChangeObserver() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensDidChange),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screensDidChange() {
        guard screenState.isActive else { return }
        // Re-apply zero dim to newly configured screens
        displayManager.enableBlackout()
    }

    // MARK: - Toggle

    @objc func toggleBlackScreen() {
        displayManager.toggleBlackout()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.screenState.isActive = self.displayManager.isBlackoutActive
        }
    }

    func enableBlackout() {
        displayManager.enableBlackout()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.screenState.isActive = self.displayManager.isBlackoutActive
        }
    }

    func disableBlackout() {
        displayManager.disableBlackout()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.screenState.isActive = self.displayManager.isBlackoutActive
        }
    }
}
