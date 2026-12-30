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
    @Test func timerClampingAndToggleState() async throws {
        let manager = DisplayServicesManager.shared
        let previousMinutes = manager.timerMinutes
        defer {
            manager.cancelTimer()
            manager.setTimerMinutes(previousMinutes)
        }

        manager.setTimerMinutes(0)
        #expect(manager.timerMinutes == 1)

        manager.setTimerMinutes(999)
        #expect(manager.timerMinutes == 120)

        manager.setTimerMinutes(5)
        #expect(manager.timerMinutes == 5)

        manager.setTimerEnabled(true)
        #expect(manager.isTimerEnabled == true)
        #expect(manager.timerRemainingSeconds == 300)
        #expect(manager.formattedTimerRemaining == "05:00")

        manager.setTimerEnabled(false)
        #expect(manager.isTimerEnabled == false)
        #expect(manager.timerRemainingSeconds == 0)
    }

}
