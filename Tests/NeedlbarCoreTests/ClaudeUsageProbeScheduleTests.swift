import Foundation
import Testing
@testable import NeedlbarCore

@Suite("ClaudeUsageProbeSchedule")
struct ClaudeUsageProbeScheduleTests {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    private func at(_ seconds: TimeInterval) -> Date { start.addingTimeInterval(seconds) }

    @Test func theFirstAutomaticRequestStartsAtOnce() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.request(.startup, now: start, inFlight: false) == .start)
    }

    @Test func automaticRunsAreAtLeastFiveMinutesApartAndARefusedRequestStaysPending() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.startup, now: at(299), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(299), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == .startup)
        schedule.recordStart(at: at(300))
        #expect(schedule.pendingTrigger == nil)
    }

    @Test func onlyOneRunAtATime() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.request(.startup, now: at(600), inFlight: true) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(600), inFlight: true) == nil)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(600), inFlight: false) == .startup)
    }

    @Test func manualSkipsIntervalAndBackoffButJoinsARunInFlight() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        #expect(schedule.request(.manual, now: at(1), inFlight: false) == .start)
        #expect(schedule.request(.manual, now: at(1), inFlight: true) == .none)
        #expect(schedule.pendingTrigger == nil, "joining leaves nothing queued")
    }

    @Test func backoffIsFiveTenTwentyThenThirtyMinutesAndAnySuccessResetsIt() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        var clock: TimeInterval = 0
        for wait in [300.0, 600, 1_200, 1_800, 1_800] {
            schedule.recordStart(at: at(clock))
            schedule.recordFailure(trigger: .windowReset, at: at(clock))
            #expect(schedule.request(.startup, now: at(clock + wait - 1), inFlight: false) == .none)
            #expect(schedule.request(.startup, now: at(clock + wait), inFlight: false) == .start)
            clock += wait
        }
        schedule.recordStart(at: at(clock))
        schedule.recordSuccess()
        schedule.recordFailure(trigger: .windowReset, at: at(clock))
        #expect(schedule.request(.startup, now: at(clock + 299), inFlight: false) == .none)
        #expect(schedule.request(.startup, now: at(clock + 300), inFlight: false) == .start,
                "the count restarted at five minutes")
    }

    @Test func aManualFailureNeitherCountsNorClearsAutomaticBackoff() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        schedule.recordStart(at: at(10))
        schedule.recordFailure(trigger: .manual, at: at(10))
        #expect(schedule.consecutiveAutomaticFailures == 1)
        #expect(schedule.request(.startup, now: at(299), inFlight: false) == .none, "the backoff still holds")
        #expect(schedule.request(.startup, now: at(310), inFlight: false) == .start)
    }

    @Test func aManualFailureAloneStartsNoBackoff() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .manual, at: start)
        #expect(schedule.consecutiveAutomaticFailures == 0)
        #expect(schedule.backoffUntil == nil)
    }

    @Test func aFailedAutomaticRunSchedulesNoRetryWhenBackoffEnds() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        for seconds: TimeInterval in [300, 900, 3_600, 86_400] {
            #expect(schedule.dueTrigger(resetTimes: [], now: at(seconds), inFlight: false) == nil, "\(seconds)")
        }
    }

    @Test func aRefusedStartupWaitsForBackoffToEndAndThenStarts() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        #expect(schedule.request(.startup, now: at(60), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(299), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == .startup)
    }

    @Test func aPassedResetIsDueOncePerRun() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        let reset = at(400)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(399), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(400), inFlight: false) == .windowReset)
        schedule.recordStart(at: at(400))
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(1_299), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(9_000), inFlight: false) == nil,
                "a run that started at or after the reset has covered it, whatever it returned")
    }

    @Test func aResetInsideTheIntervalWaitsForTheInterval() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.dueTrigger(resetTimes: [at(100)], now: at(200), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [at(100)], now: at(300), inFlight: false) == .windowReset)
    }

    @Test func aClockSetBackwardsDoesNotBlockAutomaticRuns() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        #expect(schedule.request(.startup, now: at(-86_400), inFlight: false) == .start)
    }

    // MARK: - No timed run

    @Test func aQuietScheduleNeverBecomesDue() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordSuccess()
        for seconds: TimeInterval in [300, 900, 1_800, 3_600, 6 * 3_600, 86_400] {
            #expect(schedule.dueTrigger(resetTimes: [], now: at(seconds), inFlight: false) == nil, "\(seconds)")
        }
    }

    @Test func thereIsNoDueRunBeforeTheFirstRun() {
        let schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(86_400), inFlight: false) == nil)
    }

    @Test func aPendingRequestComesBeforeAPassedReset() {
        var pending = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        pending.recordStart(at: start)
        _ = pending.request(.startup, now: at(1), inFlight: false)
        #expect(pending.dueTrigger(resetTimes: [at(500)], now: at(900), inFlight: false) == .startup)

        var reset = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        reset.recordStart(at: start)
        #expect(reset.dueTrigger(resetTimes: [at(500)], now: at(900), inFlight: false) == .windowReset)
    }

    @Test func aPassedResetStaysBehindBackoffAndASingleRun() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        for _ in 0 ..< 3 {
            schedule.recordFailure(trigger: .startup, at: start)
        }
        let reset = at(100)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(900), inFlight: false) == nil, "twenty minutes of backoff")
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(1_199), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(1_200), inFlight: false) == .windowReset)
        #expect(schedule.dueTrigger(resetTimes: [reset], now: at(1_200), inFlight: true) == nil)
    }

    @Test func aClockSetBackwardsNeverMakesARunDue() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(-1), inFlight: false) == nil)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(-86_400), inFlight: false) == nil)
    }

    // MARK: - Automatic runs off by default (spec 2026-11-16)

    @Test func automaticRunsAreOffByDefault() {
        #expect(!ClaudeUsageProbeSchedule().automaticRunsEnabled)
    }

    @Test func whileOffEveryAutomaticTriggerIsRefusedAndNothingIsLeftPending() {
        var schedule = ClaudeUsageProbeSchedule()
        for trigger in [QuotaRefreshTrigger.startup, .windowReset, .automaticResumed] {
            #expect(schedule.request(trigger, now: start, inFlight: false) == .none, "\(trigger)")
            #expect(schedule.request(trigger, now: start, inFlight: true) == .none, "\(trigger)")
            #expect(schedule.pendingTrigger == nil, "\(trigger)")
        }
        // A manual run happened; a passed reset and a whole day still make nothing due.
        schedule.recordStart(at: start)
        #expect(schedule.dueTrigger(resetTimes: [at(60)], now: at(86_400), inFlight: false) == nil)
    }

    @Test func aManualRequestStartsWhileOffAndDoesNotTurnTheScheduleOn() {
        var schedule = ClaudeUsageProbeSchedule()
        #expect(schedule.request(.manual, now: start, inFlight: false) == .start)
        #expect(schedule.request(.manual, now: start, inFlight: true) == .none)
        #expect(!schedule.automaticRunsEnabled)
    }

    @Test func whileOffAFailureCreatesNoBackoff() {
        var schedule = ClaudeUsageProbeSchedule()
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        schedule.recordFailure(trigger: .manual, at: start)
        #expect(schedule.backoffUntil == nil)
        #expect(schedule.consecutiveAutomaticFailures == 0)
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == nil, "no retry was left behind")
        #expect(schedule.dueTrigger(resetTimes: [], now: at(900), inFlight: false) == nil)
    }

    @Test func turningOffClearsPendingRequestAndBackoffAndKeepsTheLastStart() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        #expect(schedule.request(.startup, now: at(60), inFlight: false) == .none)
        #expect(schedule.pendingTrigger == .startup)
        #expect(schedule.backoffUntil == at(300))
        schedule.setAutomaticRunsEnabled(false)
        #expect(schedule.pendingTrigger == nil)
        #expect(schedule.backoffUntil == nil)
        #expect(schedule.consecutiveAutomaticFailures == 0)
        #expect(schedule.lastStartedAt == start)
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == nil, "the pending request was cleared")
        #expect(schedule.dueTrigger(resetTimes: [], now: at(900), inFlight: false) == nil)
    }

    @Test func turningOnLetsADueRunStart() {
        var schedule = ClaudeUsageProbeSchedule()
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule.request(.automaticResumed, now: start, inFlight: false) == .start)
        schedule.recordStart(at: start)
        #expect(schedule.dueTrigger(resetTimes: [], now: at(900), inFlight: false) == nil, "no timed run follows")
    }

    @Test func aRefusedResumeIsQueuedOnlyWhenNoRunHasStarted() {
        // After a restart an older run can still be in flight with no start recorded.
        var fresh = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        #expect(fresh.request(.automaticResumed, now: start, inFlight: true) == .none)
        #expect(fresh.pendingTrigger == .automaticResumed)

        // Turning on right after Check now: nothing is queued and no run follows.
        var afterCheckNow = ClaudeUsageProbeSchedule()
        #expect(afterCheckNow.request(.manual, now: start, inFlight: false) == .start)
        afterCheckNow.recordStart(at: start)
        afterCheckNow.setAutomaticRunsEnabled(true)
        #expect(afterCheckNow.request(.automaticResumed, now: at(60), inFlight: true) == .none)
        #expect(afterCheckNow.request(.automaticResumed, now: at(60), inFlight: false) == .none)
        #expect(afterCheckNow.pendingTrigger == nil)
        #expect(afterCheckNow.dueTrigger(resetTimes: [], now: at(300), inFlight: false) == nil)
        #expect(afterCheckNow.dueTrigger(resetTimes: [], now: at(900), inFlight: false) == nil)
    }

    @Test func settingTheSameValueChangesNothing() {
        var schedule = ClaudeUsageProbeSchedule(automaticRunsEnabled: true)
        schedule.recordStart(at: start)
        schedule.recordFailure(trigger: .startup, at: start)
        let before = schedule
        schedule.setAutomaticRunsEnabled(true)
        #expect(schedule == before)
    }
}
