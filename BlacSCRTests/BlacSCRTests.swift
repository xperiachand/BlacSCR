//
//  BlacSCRTests.swift
//  BlacSCRTests
//
//  Created by ERLMACPD1_02 on 04/09/26.
//

import Testing
@testable import BlacSCR

struct BlacSCRTests {

    @MainActor
    @Test func blackoutTimerClampingAndToggleState() async throws {
        let manager = DisplayServicesManager.shared
        let previousMinutes = manager.timerMinutes
        defer {
            manager.restoreAllDisplays()
            manager.setTimerMinutes(previousMinutes)
        }

        manager.restoreAllDisplays()

        manager.setTimerMinutes(0)
        #expect(manager.timerMinutes == 1)

        manager.setTimerMinutes(999)
        #expect(manager.timerMinutes == 120)

        manager.setTimerMinutes(5)
        #expect(manager.timerMinutes == 5)

        manager.setTimerEnabled(true)
        #expect(manager.isTimerEnabled == true)
        #expect(manager.isBlackoutTimerActive == true)
        #expect(manager.activeTimerMode == .blackout)
        #expect(manager.timerRemainingSeconds == 300)
        #expect(manager.formattedTimerRemaining == "05:00")

        manager.setTimerEnabled(false)
        #expect(manager.isTimerEnabled == false)
        #expect(manager.activeTimerMode == nil)
        #expect(manager.timerRemainingSeconds == 0)
    }

    @MainActor
    @Test func wakeTimerClampingAndLifecycle() async throws {
        let manager = DisplayServicesManager.shared
        let previousWakeMinutes = manager.wakeTimerMinutes
        defer {
            manager.restoreAllDisplays()
            manager.setWakeTimerMinutes(previousWakeMinutes)
        }

        manager.restoreAllDisplays()

        manager.setWakeTimerMinutes(0)
        #expect(manager.wakeTimerMinutes == 1)

        manager.setWakeTimerMinutes(500)
        #expect(manager.wakeTimerMinutes == 120)

        manager.setWakeTimerMinutes(10)
        #expect(manager.wakeTimerMinutes == 10)

        // Starting wake timer from normal state enables BlackOut and schedules wake countdown
        manager.setWakeTimerEnabled(true)
        #expect(manager.isBlackoutActive == true)
        #expect(manager.isTimerEnabled == true)
        #expect(manager.isWakeTimerActive == true)
        #expect(manager.activeTimerMode == .wake)
        #expect(manager.timerRemainingSeconds == 600)
        #expect(manager.formattedTimerRemaining == "10:00")

        // Waking screen manually cancels the wake timer
        manager.disableBlackout()
        #expect(manager.isBlackoutActive == false)
        #expect(manager.isTimerEnabled == false)
        #expect(manager.activeTimerMode == nil)
        #expect(manager.timerRemainingSeconds == 0)
    }

    @MainActor
    @Test func stepBrightnessUpFromBlackoutAndRestoreAllDisplays() async throws {
        let manager = DisplayServicesManager.shared
        defer {
            manager.restoreAllDisplays()
        }

        manager.restoreAllDisplays()
        manager.enableBlackout()
        #expect(manager.isBlackoutActive == true)

        // Waking via F2 should immediately exit blackout into low sub-zero dim without race conditions
        manager.stepBrightnessUp()
        #expect(manager.isBlackoutActive == false)
        #expect(abs(manager.subzeroDim - 0.25) < 0.001)
        #expect(abs(manager.currentBrightness - 0.05) < 0.001)

        // Failsafe restore on quit should reset sub-zero dim back to 1.0
        manager.restoreAllDisplays()
        #expect(manager.isBlackoutActive == false)
        #expect(abs(manager.subzeroDim - 1.0) < 0.001)
    }

}
