//
//  DisplayServicesManager.swift
//  BlacSCR
//
//  Created by ERLMACPD1_02 on 04/09/26.
//

import Foundation
import CoreGraphics
import AppKit
import Combine

final class DisplayServicesManager: ObservableObject {
    static let shared = DisplayServicesManager()

    enum TimerMode: String, Equatable {
        case blackout
        case wake
    }

    // MARK: - Function Pointers (DisplayServices.framework & CoreDisplay.framework)
    private typealias DisplayServicesGetBrightnessFunc = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias DisplayServicesSetBrightnessFunc = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private typealias CoreDisplayGetUserBrightnessFunc = @convention(c) (CGDirectDisplayID) -> Double
    private typealias CoreDisplaySetUserBrightnessFunc = @convention(c) (CGDirectDisplayID, Double) -> Void

    private var dsGetBrightness: DisplayServicesGetBrightnessFunc?
    private var dsSetBrightness: DisplayServicesSetBrightnessFunc?

    private var cdGetUserBrightness: CoreDisplayGetUserBrightnessFunc?
    private var cdSetUserBrightness: CoreDisplaySetUserBrightnessFunc?

    // MARK: - Published State
    @Published var isBlackoutActive: Bool = false
    @Published var currentBrightness: Float = 0.5
    @Published var subzeroDim: Float = 1.0 // 1.0 = 100% normal, < 1.0 = sub-zero dimmer
    @Published var isTimerEnabled: Bool = false
    @Published var activeTimerMode: TimerMode? = nil
    @Published var timerMinutes: Int = 5
    @Published var wakeTimerMinutes: Int = 5
    @Published var timerRemainingSeconds: Int = 0

    private static let timerMinutesKey = "BlacSCR.timerMinutes"
    private static let wakeTimerMinutesKey = "BlacSCR.wakeTimerMinutes"
    private var savedBrightness: [CGDirectDisplayID: Float] = [:]
    private var activeTimer: Timer?
    private var timerEndDate: Date?

    var isBlackoutTimerActive: Bool {
        isTimerEnabled && activeTimerMode == .blackout
    }

    var isWakeTimerActive: Bool {
        isTimerEnabled && activeTimerMode == .wake
    }

    var formattedTimerRemaining: String {
        let mins = timerRemainingSeconds / 60
        let secs = timerRemainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    private init() {
        let savedMinutes = UserDefaults.standard.integer(forKey: Self.timerMinutesKey)
        if savedMinutes >= 1 && savedMinutes <= 120 {
            self.timerMinutes = savedMinutes
        }
        let savedWakeMinutes = UserDefaults.standard.integer(forKey: Self.wakeTimerMinutesKey)
        if savedWakeMinutes >= 1 && savedWakeMinutes <= 120 {
            self.wakeTimerMinutes = savedWakeMinutes
        }
        loadPrivateFrameworks()
        let initial = getBrightness(for: CGMainDisplayID())
        self.currentBrightness = initial > 0.0 ? initial : 0.5
    }

    // MARK: - Dynamic Framework Loader
    private func loadPrivateFrameworks() {
        // 1. DisplayServices.framework
        if let dsHandle = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY) {
            if let sym = dlsym(dsHandle, "DisplayServicesGetBrightness") {
                dsGetBrightness = unsafeBitCast(sym, to: DisplayServicesGetBrightnessFunc.self)
            }
            if let sym = dlsym(dsHandle, "DisplayServicesSetBrightness") {
                dsSetBrightness = unsafeBitCast(sym, to: DisplayServicesSetBrightnessFunc.self)
            }
        }

        // 2. CoreDisplay.framework (Fallback / Parallel control)
        if let cdHandle = dlopen("/System/Library/Frameworks/CoreDisplay.framework/CoreDisplay", RTLD_LAZY) {
            if let sym = dlsym(cdHandle, "CoreDisplay_Display_GetUserBrightness") {
                cdGetUserBrightness = unsafeBitCast(sym, to: CoreDisplayGetUserBrightnessFunc.self)
            }
            if let sym = dlsym(cdHandle, "CoreDisplay_Display_SetUserBrightness") {
                cdSetUserBrightness = unsafeBitCast(sym, to: CoreDisplaySetUserBrightnessFunc.self)
            }
        }
    }

    // MARK: - Display Enumeration
    func getActiveDisplayIDs() -> [CGDirectDisplayID] {
        var displayCount: UInt32 = 0
        var activeDisplays = [CGDirectDisplayID](repeating: 0, count: 16)
        let result = CGGetActiveDisplayList(16, &activeDisplays, &displayCount)
        if result == .success && displayCount > 0 {
            return Array(activeDisplays.prefix(Int(displayCount)))
        }
        return [CGMainDisplayID()]
    }

    // MARK: - Brightness Helpers
    func getBrightness(for displayID: CGDirectDisplayID) -> Float {
        if let dsGetBrightness {
            var val: Float = 0.0
            if dsGetBrightness(displayID, &val) == 0 {
                return val
            }
        }
        if let cdGetUserBrightness {
            return Float(cdGetUserBrightness(displayID))
        }
        return 0.5
    }

    func setBrightnessHardware(_ brightness: Float, for displayID: CGDirectDisplayID) {
        let clamped = max(0.0, min(1.0, brightness))
        if let dsSetBrightness {
            _ = dsSetBrightness(displayID, clamped)
        }
        if let cdSetUserBrightness {
            cdSetUserBrightness(displayID, Double(clamped))
        }
    }

    func userSetBrightness(_ brightness: Float) {
        let clamped = max(0.0, min(1.0, brightness))

        if isBlackoutActive {
            if clamped > 0.02 {
                // User moved slider up while in blackout -> wake up at the requested brightness
                disableBlackout(targetBrightness: clamped)
            }
            return
        }

        runOnMain {
            self.currentBrightness = clamped
        }

        let displays = getActiveDisplayIDs()
        for displayID in displays {
            setBrightnessHardware(clamped, for: displayID)
        }
    }

    // MARK: - Gamma & Sub-zero Dimmer Helpers
    func applyZeroGamma(for displayID: CGDirectDisplayID) {
        let zeroTable = [CGGammaValue](repeating: 0.0, count: 256)
        _ = CGSetDisplayTransferByTable(displayID, 256, zeroTable, zeroTable, zeroTable)
    }

    func restoreColorSyncGamma() {
        CGDisplayRestoreColorSyncSettings()
    }

    private func applySubzeroGamma(_ factor: Float, for displays: [CGDirectDisplayID]) {
        if factor >= 0.99 {
            restoreColorSyncGamma()
        } else {
            let count = 256
            let table = (0..<count).map { CGGammaValue(Float($0) / Float(count - 1) * factor) }
            for displayID in displays {
                _ = CGSetDisplayTransferByTable(displayID, UInt32(count), table, table, table)
            }
        }
    }

    func userSetSubzeroDim(_ factor: Float) {
        let clamped = max(0.0, min(1.0, factor))
        runOnMain {
            self.subzeroDim = clamped
        }

        guard !isBlackoutActive else { return }
        applySubzeroGamma(clamped, for: getActiveDisplayIDs())
    }

    // MARK: - BlackOut Controls
    func enableBlackout() {
        if activeTimerMode == .blackout {
            cancelTimer()
        }
        guard !isBlackoutActive else { return }

        let displays = getActiveDisplayIDs()
        for displayID in displays {
            let current = getBrightness(for: displayID)
            if savedBrightness[displayID] == nil {
                savedBrightness[displayID] = current > 0.02 ? current : (currentBrightness > 0.02 ? currentBrightness : 0.5)
            }

            // 1. Zero out gamma
            applyZeroGamma(for: displayID)

            // 2. Backlight to 0.0 (0 nits)
            setBrightnessHardware(0.0, for: displayID)
        }

        runOnMain {
            self.isBlackoutActive = true
        }
    }

    func disableBlackout(targetBrightness overrideBrightness: Float? = nil) {
        guard isBlackoutActive else { return }

        if activeTimerMode == .wake {
            cancelTimer()
        }

        let displays = getActiveDisplayIDs()
        let clampedOverride = overrideBrightness.map { max(0.0, min(1.0, $0)) }

        // 1. Restore ColorSync gamma (or apply current subzero dimming)
        applySubzeroGamma(subzeroDim, for: displays)

        // 2. Restore hardware brightness
        var restoredMainBrightness: Float?
        let mainDisplayID = CGMainDisplayID()
        for displayID in displays {
            let target = clampedOverride ?? savedBrightness[displayID] ?? (currentBrightness > 0.02 ? currentBrightness : 0.5)
            setBrightnessHardware(target, for: displayID)
            if displayID == mainDisplayID || restoredMainBrightness == nil {
                restoredMainBrightness = target
            }
        }

        savedBrightness.removeAll()
        runOnMain {
            if let restoredMainBrightness {
                self.currentBrightness = restoredMainBrightness
            }
            self.isBlackoutActive = false
        }
    }

    func toggleBlackout() {
        if isBlackoutActive {
            disableBlackout()
        } else {
            enableBlackout()
        }
    }

    /// Re-applies active blackout or sub-zero dimming when display configurations change.
    func reapplyDisplayState() {
        let displays = getActiveDisplayIDs()
        if isBlackoutActive {
            for displayID in displays {
                if savedBrightness[displayID] == nil {
                    let current = getBrightness(for: displayID)
                    savedBrightness[displayID] = current > 0.02 ? current : (currentBrightness > 0.02 ? currentBrightness : 0.5)
                }
                applyZeroGamma(for: displayID)
                setBrightnessHardware(0.0, for: displayID)
            }
        } else if subzeroDim < 0.99 {
            applySubzeroGamma(subzeroDim, for: displays)
        }
    }

    /// Failsafe restore called on app termination so neither BlackOut nor Sub-zero Dimming lingers.
    func restoreAllDisplays() {
        cancelTimer()
        runOnMain {
            self.subzeroDim = 1.0
        }
        if isBlackoutActive {
            disableBlackout()
        } else {
            restoreColorSyncGamma()
        }
    }

    // MARK: - Auto-BlackOut & Auto-Wake Timers
    private func runOnMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    func setTimerEnabled(_ enabled: Bool) {
        if enabled {
            startTimer()
        } else {
            cancelTimer()
        }
    }

    func setWakeTimerEnabled(_ enabled: Bool) {
        if enabled {
            startWakeTimer()
        } else {
            cancelTimer()
        }
    }

    func setTimerMinutes(_ minutes: Int) {
        let clamped = max(1, min(120, minutes))
        UserDefaults.standard.set(clamped, forKey: Self.timerMinutesKey)
        runOnMain {
            self.timerMinutes = clamped
            if self.isBlackoutTimerActive {
                self.startTimer()
            }
        }
    }

    func setWakeTimerMinutes(_ minutes: Int) {
        let clamped = max(1, min(120, minutes))
        UserDefaults.standard.set(clamped, forKey: Self.wakeTimerMinutesKey)
        runOnMain {
            self.wakeTimerMinutes = clamped
            if self.isWakeTimerActive {
                self.startWakeTimer()
            }
        }
    }

    func startTimer() {
        runOnMain {
            guard !self.isBlackoutActive else {
                self.cancelTimer()
                return
            }
            self.scheduleTimer(mode: .blackout, minutes: self.timerMinutes)
        }
    }

    func startWakeTimer() {
        runOnMain {
            if !self.isBlackoutActive {
                self.enableBlackout()
            }
            self.scheduleTimer(mode: .wake, minutes: self.wakeTimerMinutes)
        }
    }

    private func scheduleTimer(mode: TimerMode, minutes: Int) {
        let totalSeconds = max(60, minutes * 60)
        let endDate = Date().addingTimeInterval(TimeInterval(totalSeconds))

        activeTimer?.invalidate()
        timerEndDate = endDate
        timerRemainingSeconds = totalSeconds
        activeTimerMode = mode
        isTimerEnabled = true

        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.handleTimerTick()
        }
        RunLoop.main.add(timer, forMode: .common)
        activeTimer = timer
    }

    func cancelTimer() {
        runOnMain {
            self.activeTimer?.invalidate()
            self.activeTimer = nil
            self.timerEndDate = nil
            self.timerRemainingSeconds = 0
            self.activeTimerMode = nil
            self.isTimerEnabled = false
        }
    }

    private func handleTimerTick() {
        guard let endDate = timerEndDate, let mode = activeTimerMode else {
            cancelTimer()
            return
        }

        let remaining = Int(ceil(endDate.timeIntervalSinceNow))
        if remaining <= 0 {
            cancelTimer()
            switch mode {
            case .blackout:
                enableBlackout()
            case .wake:
                disableBlackout()
            }
        } else {
            timerRemainingSeconds = remaining
        }
    }

    // MARK: - Step Brightness Controls (F1 / F2 Keyboard Integration)

    /// Called by F1 (Brightness Down): Dims hardware brightness, then enters Sub-zero Gamma Dimming, then True BlackOut (0 Nits)
    func stepBrightnessDown() {
        if isBlackoutActive {
            return // Already at 0 nits
        }

        // 1. If hardware brightness is above minimum (~0.05)
        if currentBrightness > 0.06 {
            let next = max(0.0, currentBrightness - 0.0625)
            userSetBrightness(next)
        } else if subzeroDim > 0.15 {
            // 2. Hardware brightness reached 0, now step down Sub-zero Dimmer (Gamma)
            userSetBrightness(0.0)
            let nextDim = max(0.0, subzeroDim - 0.25)
            userSetSubzeroDim(nextDim)
            if nextDim <= 0.05 {
                enableBlackout()
            }
        } else {
            // 3. Reached bottom of subzero dimming -> full BlackOut (0 nits)
            enableBlackout()
        }
    }

    /// Called by F2 (Brightness Up): Wakes display from BlackOut, restores Sub-zero Gamma, then increases Hardware Brightness
    func stepBrightnessUp() {
        // 1. If currently in BlackOut (0 nits) -> Wake up gently into lowest Sub-zero Dimming
        if isBlackoutActive {
            runOnMain {
                self.subzeroDim = 0.25
            }
            disableBlackout(targetBrightness: 0.05)
            return
        }

        // 2. If Sub-zero Dimmer is below 100% -> increase gamma back to normal
        if subzeroDim < 0.95 {
            let nextDim = min(1.0, subzeroDim + 0.25)
            userSetSubzeroDim(nextDim)
            if currentBrightness < 0.05 {
                userSetBrightness(0.05)
            }
        } else {
            // 3. Normal hardware brightness increase
            userSetSubzeroDim(1.0)
            let next = min(1.0, currentBrightness + 0.0625)
            userSetBrightness(next)
        }
    }
}
