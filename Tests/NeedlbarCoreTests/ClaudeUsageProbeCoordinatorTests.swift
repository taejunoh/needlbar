import Foundation
import Testing
@testable import NeedlbarCore

// Everything is synthetic: fake repositories and a manual clock. Nothing here
// touches a process, the network, credentials or the Keychain.
@Suite(.serialized, .timeLimit(.minutes(1)))
struct ClaudeUsageProbeCoordinatorTests {
    static let start = Date(timeIntervalSince1970: 1_800_000_000)

    // MARK: - Triggers

    @Test func appStartRunsOnceAndPassesTheGenerationAsTheRunID() async throws {
        let harness = Harness()
        await harness.coordinator.start()
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.probe.runIDs == [1])
        #expect(harness.events.values.first?.trigger == .startup)
        #expect(harness.probe.everyCallRanOutsideAnyTask, "a 60-second run must not occupy a cooperative thread")
        await harness.coordinator.stop()
    }

    @Test func openingThePopoverAloneNeverStartsARunEvenWithOneOverdue() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset.addingTimeInterval(604_800))))
        await harness.startedAndIdle()
        // The clock passes the displayed reset without waking the tick.
        harness.clock.setNowWithoutWakingSleepers(Self.start.addingTimeInterval(700))
        await harness.coordinator.popoverOpened()
        await harness.other.waitUntilCallCount(2)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        // A run really was overdue: the tick starts it, not the popover.
        await harness.advance(minutes: 1)
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .windowReset)
        await harness.coordinator.stop()
    }

    @Test func wakeAndConnectivityNeverStartARunEvenWithOneOverdue() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset.addingTimeInterval(604_800))))
        await harness.startedAndIdle()
        let token = await harness.coordinator.recoveryRequestToken()
        harness.clock.setNowWithoutWakingSleepers(Self.start.addingTimeInterval(700))
        await token.submit(.wake)
        await harness.other.waitUntilCallCount(2)
        await token.submit(.connectivity)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.advance(minutes: 1)
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .windowReset)
        await harness.coordinator.stop()
    }

    @Test func withAutomaticRunsOnAndNoResetNoRunFollowsTheStartupRunEvenHoursLater() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        // Past the old 15-minute interval, and then hours more.
        await harness.advance(minutes: 16)
        await harness.other.waitUntilCallCount(3) // Codex and Cursor keep their five-minute cadence.
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.advance(minutes: 180)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func manualStillRunsHoursAfterTheStartupRun() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 120)
        await harness.coordinator.manualRefresh()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .manual])
        #expect(harness.probe.startTimes.map { $0.timeIntervalSince(Self.start) } == [0, 7_200])
        await harness.coordinator.stop()
    }

    @Test func aChangedUsageTotalStartsNoRun() async throws {
        let harness = Harness(claudeTotal: 100)
        await harness.startedAndIdle()
        await harness.waitUntilUsageApplied(100)

        // A change inside five minutes of the startup run.
        harness.usage.setClaudeTotal(250)
        await harness.coordinator.requestUsageRefresh()
        await harness.waitUntilUsageApplied(250)

        // A change more than five minutes after it.
        await harness.advance(minutes: 6)
        harness.usage.setClaudeTotal(400)
        await harness.coordinator.requestUsageRefresh()
        await harness.waitUntilUsageApplied(400)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "a change in usage records starts no run")

        // And no timed run follows later.
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func passingADisplayedResetStartsOneRun() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset.addingTimeInterval(604_800))))
        await harness.startedAndIdle()
        await harness.advance(minutes: 9)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.advance(minutes: 1)
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .windowReset)
        // Nothing runs again: not the same reset, and no timer.
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .windowReset])
        await harness.coordinator.stop()
    }

    // MARK: - Automatic runs are opt-in (spec 2026-11-16)

    @Test func withAutomaticRunsOffNothingRunsOverManyTicks() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.startedWithoutARun()
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    @Test func aFailedManualRunWhileOffGivesNoLaterRun() async throws {
        let harness = Harness(automaticRuns: false)
        harness.probe.script(.result(providerUnavailable()))
        await harness.startedWithoutARun()
        await harness.coordinator.manualRefresh()
        await harness.waitUntilCompletedRuns(1)
        // Long enough for every backoff step.
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "no backoff or retry exists while off")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.manual])
        await harness.coordinator.stop()
    }

    @Test func anAutomaticRunThatFailsAfterTurningOffLeavesNoRetry() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        harness.probe.script(.result(providerUnavailable()))
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        await harness.other.waitUntilCallCount(1)
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    @Test func turningOnRightAfterCheckNowStartsNoSecondRun() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.startedWithoutARun()
        await harness.coordinator.manualRefresh()
        await harness.waitUntilCompletedRuns(1)
        await harness.advance(minutes: 1)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "nothing is queued and no timed run follows the manual one")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.manual])
        await harness.coordinator.stop()
    }

    @Test func onOffOnWithinFiveMinutesStartsNoExtraRun() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 1)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        await harness.advance(minutes: 1)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func startWithAutomaticRunsOnGivesOneStartupRunAndNoResume() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        // The value does not change, so this does nothing.
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await harness.advance(minutes: 6)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func turningOnStartsOneResumedRunAndNoTimedRuns() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.startedWithoutARun()
        await harness.advance(minutes: 7)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await harness.probe.waitUntilCallCount(1)
        await harness.waitUntilCompletedRuns(1)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "exactly one resumed run")
        #expect(harness.probe.startTimes.map { $0.timeIntervalSince(Self.start) } == [420])
        #expect(harness.probe.triggersSeen(in: harness.events) == [.automaticResumed])
        await harness.coordinator.stop()
    }

    @Test func turningOffWithARunInFlightLetsItFinishAndAppliesItsReading() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        #expect(await harness.store.snapshot(for: .claude).quota != nil, "the reading is applied")
        #expect(harness.probe.cancelledThrough.isEmpty, "turning off never cancels")
        await harness.other.waitUntilCallCount(1)
        await harness.advance(minutes: 30)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    @Test func theFlagIsOnlyStoredWhileStoppedAndSurvivesStopAndStart() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0, "while stopped the setter only stores the value")
        await harness.coordinator.start()
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])

        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        await harness.coordinator.stop()
        await harness.coordinator.start()
        await harness.other.waitUntilCallCount(2)
        await harness.advance(minutes: 20)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "off survives a restart")
        await harness.coordinator.stop()
    }

    @Test func turningOnWhileStartIsSuspendedInTheWatcherGivesOneStartupRun() async throws {
        let watcher = GatedUsageFileWatcher()
        let harness = Harness(automaticRuns: false, usageFileWatcher: watcher)
        let starting = Task { await harness.coordinator.start() }
        await watcher.waitUntilStartSuspended()
        await harness.coordinator.setClaudeAutomaticRunsAllowed(true)
        await watcher.resumeStart()
        await starting.value
        await harness.waitUntilCompletedRuns(1)
        await harness.advance(minutes: 6)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func anOpenWhileStartIsSuspendedInTheWatcherGivesOnlyTheStartupRun() async throws {
        let watcher = GatedUsageFileWatcher()
        let harness = Harness(usageFileWatcher: watcher)
        let starting = Task { await harness.coordinator.start() }
        await watcher.waitUntilStartSuspended()
        await harness.coordinator.dashboardOpened()
        await watcher.resumeStart()
        await starting.value
        await harness.waitUntilCompletedRuns(1)
        await harness.advance(minutes: 6)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    // MARK: - A dashboard open (spec 2026-11-30 "check on open")

    @Test func openingTheDashboardStartsOneRunAfterTheFloor() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 5)
        await harness.other.waitUntilCallCount(2) // Codex and Cursor's own five-minute refresh.
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        #expect(harness.probe.startTimes.map { $0.timeIntervalSince(Self.start) } == [0, 300])
        await settle(watchingFor: { harness.other.callCount > 2 })
        #expect(harness.other.callCount == 2, "an open reaches Claude only")
        // No timed run follows it.
        await harness.advance(minutes: 4)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        await harness.coordinator.stop()
    }

    @Test func anOpenInsideTheFloorStartsNoRunThenOrLater() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 1)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        // Dropped, not delayed: an hour of ticks starts nothing.
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        // The next open is a new request, and it runs.
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func anOpenWhileARunIsInFlightIsDroppedAndNoRunFollowsIt() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        harness.probe.holdNext()
        await harness.coordinator.manualRefresh()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.dashboardOpened()
        harness.probe.release()
        await harness.waitUntilCompletedRuns(2)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "nothing starts when the held run ends")
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .manual])
        await harness.coordinator.stop()
    }

    @Test func anOpenDuringBackoffStartsNoRunAndNoneWhenItEnds() async throws {
        let harness = Harness()
        harness.probe.script(.result(providerUnavailable()))
        harness.probe.script(.result(providerUnavailable()))
        await harness.startedAndIdle()
        // Six minutes on, the five-minute backoff and the floor have both passed.
        await harness.advance(minutes: 6)
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        // That run failed too, so the backoff is now ten minutes. Six minutes
        // later the floor has passed and the backoff has not.
        await harness.advance(minutes: 6)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "nothing starts when the backoff ends")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func withAutomaticRunsOffOpeningTheDashboardStartsNothing() async throws {
        let harness = Harness(automaticRuns: false)
        await harness.startedWithoutARun()
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 10)
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    // Hiding Claude from the menu bar and the dashboard turns the same flag off.
    @Test func afterAutomaticRunsAreTurnedOffAnOpenStartsNothing() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        await harness.coordinator.setClaudeAutomaticRunsAllowed(false)
        await harness.coordinator.dashboardOpened()
        await harness.advance(minutes: 45)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    @Test func anOpenAfterAPassedResetReplacesTheResetRun() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset.addingTimeInterval(604_800))))
        await harness.startedAndIdle()
        // The clock passes the displayed reset without waking the tick.
        harness.clock.setNowWithoutWakingSleepers(Self.start.addingTimeInterval(700))
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .dashboardOpened)
        await harness.advance(minutes: 60)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "the run that started after the reset covered it")
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func checkNowJoinsAnOpenTriggeredRunInFlight() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.advance(minutes: 6)
        harness.probe.holdNext()
        await harness.coordinator.dashboardOpened()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.manualRefresh()
        harness.probe.release()
        await harness.waitUntilCompletedRuns(2)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .dashboardOpened])
        await harness.coordinator.stop()
    }

    @Test func withoutAClaudeRepositoryAnOpenDoesNothing() async throws {
        let harness = Harness(claudeRepository: false)
        await harness.coordinator.start()
        await harness.other.waitUntilCallCount(1)
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    @Test func anOpenBeforeStartDoesNothing() async throws {
        let harness = Harness()
        await harness.coordinator.dashboardOpened()
        await settle(watchingFor: { harness.probe.callCount > 0 })
        #expect(harness.probe.callCount == 0)
        await harness.startedAndIdle()
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        await harness.coordinator.stop()
    }

    // MARK: - Manual

    @Test func manualRefreshSkipsTheIntervalAndBackoff() async throws {
        let harness = Harness()
        harness.probe.script(.result(providerUnavailable()))
        await harness.startedAndIdle()
        await harness.coordinator.manualRefresh()
        await harness.probe.waitUntilCallCount(2)
        #expect(harness.probe.startTimes == [Self.start, Self.start])
        await harness.coordinator.stop()
    }

    @Test func manualRefreshJoinsARunInFlight() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.manualRefresh()
        await harness.coordinator.manualRefresh()
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    // MARK: - In-flight activity (the dashboard's "Checking…" state)

    @Test func twoManualRequestsDuringAHeldRunGiveOneStartedAndTheActivityFollowsIt() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.manualRefresh()
        await harness.coordinator.manualRefresh()
        #expect(harness.events.values.filter { $0.phase == .started }.count == 1)
        #expect(harness.events.activity().isInFlight)
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        #expect(!harness.events.activity().isInFlight)
        await harness.coordinator.stop()
    }

    @Test func aFailedRunCompletesWithAFailureAndClearsTheActivity() async throws {
        let harness = Harness()
        harness.probe.script(.result(providerUnavailable()))
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        #expect(harness.events.activity().isInFlight)
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.events.values.map(\.phase) == [.started, .completed])
        #expect(harness.events.values.last?.outcome == .failure)
        #expect(!harness.events.activity().isInFlight)
        await harness.coordinator.stop()
    }

    @Test func stopDuringARunInvalidatesItAndClearsTheActivity() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        #expect(harness.events.activity().isInFlight)
        await harness.coordinator.stop()
        #expect(harness.events.values.map(\.phase) == [.started, .invalidated])
        #expect(!harness.events.activity().isInFlight)
        harness.probe.release()
    }

    @Test func aStaleCompletionForOneAttemptDoesNotClearAnother() {
        let a = UUID(), b = UUID()
        var activity = ClaudeQuotaCheckActivity()
        #expect(!activity.isInFlight)
        activity.record(attemptEvent(id: a, phase: .started))
        #expect(activity.activeAttemptID == a)
        activity.record(attemptEvent(id: b, phase: .started))
        #expect(activity.activeAttemptID == b, "a newer start supersedes")
        activity.record(attemptEvent(id: a, phase: .completed))
        #expect(activity.activeAttemptID == b, "a stale completion keeps the newer attempt")
        activity.record(attemptEvent(id: a, phase: .invalidated))
        #expect(activity.isInFlight)
        activity.record(attemptEvent(id: b, phase: .completed))
        #expect(!activity.isInFlight)
        activity.record(attemptEvent(id: b, phase: .started))
        activity.reset()
        #expect(!activity.isInFlight)
    }

    // MARK: - One at a time, and independent of other providers

    @Test func otherProvidersKeepRefreshingWhileARunIsHeld() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.other.waitUntilCallCount(1)
        await harness.coordinator.manualRefresh()
        await harness.other.waitUntilCallCount(2)
        await pollUntil { await harness.store.snapshot(for: .codex).quota != nil }
        #expect(harness.probe.isHeld)
        #expect(harness.probe.callCount == 1)
        harness.probe.release()
        await harness.coordinator.stop()
    }

    // MARK: - Backoff

    @Test func aReadingTurnsLastKnownAfterTwentyMinutesAndNoTimedRunReplacesIt() async throws {
        let far = Self.start.addingTimeInterval(9_000_000)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: far)))
        await harness.startedAndIdle()
        await harness.advance(minutes: 19)
        let current = ClaudeQuotaPresentationSelector.select(
            snapshot: await harness.store.snapshot(for: .claude), now: harness.clock.now).sevenDay
        #expect(current?.isLastKnown == false)

        await harness.advance(minutes: 2)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1, "no run replaces the reading")
        let lastKnown = ClaudeQuotaPresentationSelector.select(
            snapshot: await harness.store.snapshot(for: .claude), now: harness.clock.now).sevenDay
        #expect(lastKnown?.isLastKnown == true)
        #expect(lastKnown?.observedAt == Self.start, "labelled with the time it was checked")
        await harness.coordinator.stop()
    }

    @Test(arguments: ["providerUnavailable", "notInstalled", "requiresAuthentication", "schemaChanged"])
    func aFailedStartupRunIsNeverRetriedAutomatically(code: String) async throws {
        let harness = Harness()
        harness.probe.script(.result(claudeError(code)))
        await harness.startedAndIdle()
        // Long enough for every backoff step: nothing starts when a backoff ends.
        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup])
        #expect(harness.events.values.last?.outcome == .failure)
        await harness.coordinator.stop()
    }

    @Test func aFailedThrownRunIsNeverRetriedAutomatically() async throws {
        let harness = Harness()
        harness.probe.script(.failure(BridgeFailure.nullPointer))
        await harness.startedAndIdle()
        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    @Test func aFailedResetRunKeepsTheReadingAsLastKnownAndSchedulesNoRetry() async throws {
        let reset = Self.start.addingTimeInterval(600)
        let harness = Harness()
        harness.probe.script(.result(try weeklyQuota(resetsAt: reset)))
        harness.probe.script(.result(providerUnavailable()))
        await harness.startedAndIdle()
        await harness.advance(minutes: 10)
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(harness.events.values.last?.trigger == .windowReset)
        #expect(harness.events.values.last?.outcome == .failure)
        let selected = ClaudeQuotaPresentationSelector.select(
            snapshot: await harness.store.snapshot(for: .claude), now: harness.clock.now).sevenDay
        #expect(selected?.isLastKnown == true)
        #expect(selected?.remainingPercent == 26)
        #expect(selected?.observedAt == Self.start, "labelled with the time it was checked")

        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2, "no retry when the backoff ends")
        await harness.coordinator.stop()
    }

    // MARK: - Stop and generation

    @Test func stopCancelsTheRunInFlightAndDropsItsResult() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.stop()
        #expect(harness.probe.cancelledThrough == [1])
        harness.probe.script(.result(try weeklyQuota(resetsAt: nil)))
        // The restarted run holds, so the state read below is exactly what the
        // old run left. It can only enter the fake after the old run finished
        // and freed its slot, so the old result has been applied or dropped by then.
        harness.probe.holdNext()
        await harness.coordinator.start()
        harness.probe.release()
        await harness.probe.waitUntilCallCount(2)
        #expect(await harness.store.snapshot(for: .claude).quota == nil, "the old result was dropped")
        #expect(harness.events.values.map(\.phase) == [.started, .invalidated, .started])
        harness.probe.release()
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.events.values.map(\.phase) == [.started, .invalidated, .started, .completed])
        await harness.coordinator.stop()
    }

    @Test func stopWithNoRunInFlightCancelsNothing() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.coordinator.stop()
        #expect(harness.probe.cancelledThrough.isEmpty)
    }

    @Test func restartWaitsForTheOldPhysicalCallThenRunsOnce() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.stop()
        await harness.coordinator.start()
        harness.probe.release()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.probe.runIDs == [1, 3], "a stop and a start each advance the generation")
        #expect(harness.probe.maxConcurrentCalls == 1, "the new run waited for the old physical call")
        await harness.coordinator.stop()
    }

    @Test func aThrownFailureMarksOnlyClaude() async throws {
        let harness = Harness()
        harness.probe.script(.failure(BridgeFailure.nullPointer))
        await harness.startedAndIdle()
        await pollUntil { await harness.store.snapshot(for: .claude).claudeQuotaFailureReason == .couldNotUpdateQuota }
        await pollUntil { await harness.store.snapshot(for: .codex).quota != nil }
        #expect(await harness.store.snapshot(for: .codex).quotaStatus == .fresh)
        await harness.coordinator.stop()
    }

    @Test func aBackgroundBridgeFailureLeavesClaudeAlone() async throws {
        let harness = Harness()
        harness.other.scriptFailure(BridgeFailure.nullPointer)
        harness.probe.script(.result(try weeklyQuota(resetsAt: nil)))
        await harness.startedAndIdle()
        await pollUntil { await harness.store.snapshot(for: .codex).quotaStatus != .unavailable }
        let claude = await harness.store.snapshot(for: .claude)
        #expect(claude.quotaStatus == .fresh)
        #expect(claude.claudeQuotaFailureReason == nil)
        await harness.coordinator.stop()
    }

    // MARK: - What a run tells the schedule

    @Test func aStaleRunsFailureNeverTouchesTheScheduleOfTheRunAfterARestart() async throws {
        let harness = Harness()
        harness.probe.holdNext()
        harness.probe.script(.result(providerUnavailable()))
        await harness.coordinator.start()
        await harness.probe.waitUntilHeld()
        await harness.coordinator.stop()
        await harness.coordinator.start()
        harness.probe.release()
        // A recorded failure would put the new generation under backoff and refuse this run.
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(1)
        #expect(harness.probe.runIDs == [1, 3])
        #expect(harness.events.values.last?.outcome == .success)
        #expect(await harness.store.snapshot(for: .claude).claudeQuotaFailureReason == nil)

        // And it left no retry behind: nothing else runs.
        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        await harness.coordinator.stop()
    }

    @Test func aRunWithNeitherReadingNorErrorIsAFailureAndIsNotRetried() async throws {
        let harness = Harness()
        harness.probe.script(.result(.init(snapshots: [:], errors: [:])))
        await harness.startedAndIdle()
        #expect(harness.events.values.last?.outcome != .success)
        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 1 })
        #expect(harness.probe.callCount == 1)
        await harness.coordinator.stop()
    }

    @Test func aManualRunAfterAFailedStartupStartsNoAutomaticRun() async throws {
        let harness = Harness()
        harness.probe.script(.result(providerUnavailable()))
        harness.probe.script(.result(try weeklyQuota(resetsAt: Self.start.addingTimeInterval(9_000_000))))
        await harness.startedAndIdle()
        await harness.coordinator.manualRefresh()
        await harness.probe.waitUntilCallCount(2)
        await harness.waitUntilCompletedRuns(2)
        #expect(await harness.store.snapshot(for: .claude).claudeQuotaFailureReason == nil, "the manual run succeeded")

        await harness.advance(minutes: 90)
        await settle(watchingFor: { harness.probe.callCount > 2 })
        #expect(harness.probe.callCount == 2)
        #expect(harness.probe.triggersSeen(in: harness.events) == [.startup, .manual])
        await harness.coordinator.stop()
    }

    @Test func stopEndsTheTickAndTheOtherTimers() async throws {
        let harness = Harness()
        await harness.startedAndIdle()
        await harness.clock.waitUntilSleeperCount(3)
        await harness.coordinator.stop()
        await settle(watchingFor: { harness.clock.sleeperCount == 0 })
        #expect(harness.clock.sleeperCount == 0, "usage, quota and Claude tick loops all stopped sleeping")
    }

    // MARK: - Diagnostics

    @Test func diagnosticsAreReadOncePerRunSharedWithTheReporterAndAddedToTheEvent() async throws {
        let harness = Harness()
        harness.probe.script(.result(claudeError("schemaChanged")))
        harness.diagnostics.script { now in
            diagnosticsRead(origin: "usageReportFormatChanged", lastAttemptAt: now)
        }
        await harness.startedAndIdle()
        #expect(harness.diagnostics.readCount == 1)
        #expect(harness.diagnostics.reportCount == 1)
        #expect(harness.events.values.last?.claudeUsageProbe == ClaudeUsageProbeDiagnostics(
            durationMs: 1_500, rowKinds: [.weeklyAll], unknownRowCount: 2, skippedRowCount: 1))
        #expect(harness.events.values.last?.outcome == .failure)
        await harness.coordinator.stop()
    }

    @Test func aBackgroundRefreshReadsNoClaudeDiagnosticsAndEmitsNoAttempt() async throws {
        let harness = Harness(claudeRepository: false)
        await harness.coordinator.start()
        await harness.other.waitUntilCallCount(1)
        await pollUntil { await harness.store.snapshot(for: .codex).quota != nil }
        await settle(watchingFor: { harness.diagnostics.readCount > 0 })
        #expect(harness.diagnostics.readCount == 0)
        #expect(harness.events.values.isEmpty)
        await harness.coordinator.stop()
    }

    @Test func withoutAClaudeRepositoryThereIsNoTick() async throws {
        let harness = Harness(claudeRepository: false)
        await harness.coordinator.start()
        await harness.clock.waitUntilSleeperCount(2)
        await settle(watchingFor: { harness.clock.sleeperCount > 2 })
        #expect(harness.clock.sleeperCount == 2)
        await harness.coordinator.stop()
    }

    @Test(arguments: [
        ("requiresAuthentication", ClaudeQuotaFailureReason.planUsageUnavailable),
        ("notInstalled", .claudeCodeNotInstalled),
        ("providerUnavailable", .claudeCodeCheckFailed),
        ("rateLimited", .temporarilyLimited),
        ("schemaChanged", .usageReportFormatChanged),
        ("unknown-code", .couldNotUpdateQuota),
    ])
    func aBridgeFailureThrownByARunMapsToItsSafeReason(code: String, expected: ClaudeQuotaFailureReason) async throws {
        let harness = Harness()
        harness.probe.script(.failure(BridgeFailure.bridgeFailed([
            .init(provider: "claude", code: code, message: canaryMessage, action: nil),
        ])))
        await harness.startedAndIdle()
        #expect(await harness.store.snapshot(for: .claude).claudeQuotaFailureReason == expected)
        await harness.coordinator.stop()
    }

    /// The failure reason is a closed enum and an attempt event has no message
    /// field, so a server message cannot become either. The coordinator does store
    /// the error's message in the failure status, so this does not prove that
    /// messages hold no server text: that guarantee lives in the Rust provider's
    /// canary test, which checks what the provider puts in a message.
    @Test func theFailureReasonAndAttemptEventsCarryNoErrorMessage() async throws {
        let harness = Harness()
        harness.probe.script(.result(claudeError("schemaChanged")))
        await harness.startedAndIdle()
        let reason = await harness.store.snapshot(for: .claude).claudeQuotaFailureReason
        let surfaces = "\(String(describing: reason)) \(harness.events.values)"
        #expect(!surfaces.contains(canaryMessage))
        await harness.coordinator.stop()
    }
}

// MARK: - Fixtures

private let canaryMessage = "RAW_OUTPUT_TOKEN_PATH_CANARY"

private func claudeError(_ code: String) -> QuotaRefreshResult {
    .init(snapshots: [:], errors: [.claude: .init(provider: "claude", code: code, message: canaryMessage, action: nil)])
}

private func attemptEvent(id: UUID, phase: QuotaAttemptPhase) -> QuotaAttemptEvent {
    QuotaAttemptEvent(
        id: id, generation: 1, trigger: .manual, phase: phase,
        startedAt: ClaudeUsageProbeCoordinatorTests.start, completedAt: nil, outcome: nil,
        directLastSuccessfulAt: nil, failureAttemptAt: nil,
        fiveHourSource: .unavailable, sevenDaySource: .unavailable, fableSource: .unavailable,
        fiveHourReceiptAt: nil, sevenDayReceiptAt: nil)
}

private func providerUnavailable() -> QuotaRefreshResult { claudeError("providerUnavailable") }

private func weeklyQuota(resetsAt: Date?) throws -> QuotaRefreshResult {
    .init(snapshots: [.claude: QuotaSnapshot(windows: [
        try QuotaWindow(id: "claude.weekly", title: "Weekly", usedPercent: 74, resetsAt: resetsAt),
    ])], errors: [:])
}

private func diagnosticsRead(origin: String, lastAttemptAt: Date) -> ClaudeQuotaDiagnosticsRead {
    let attempt = ISO8601DateFormatter().string(from: Date(timeIntervalSince1970: floor(lastAttemptAt.timeIntervalSince1970)))
    let json = """
    {"schemaVersion":"needlbar.v1","ok":true,"generatedAt":"\(attempt)","data":{"providers":[{"provider":"claude","usageStatus":"available","quotaStatus":"error","usageSource":"local","quotaSource":"usageReport","lastAttemptAt":"\(attempt)","claudeQuotaFailureOrigin":"\(origin)","claudeUsageProbe":{"durationMs":1500,"rowKinds":["weeklyAll"],"unknownRowCount":2,"skippedRowCount":1}}]},"errors":[]}
    """
    return Result { try BridgeDecoder().decodeDiagnosticsEnvelope(Data(json.utf8)) }
}

private func usage(total: UInt64) -> UsageSnapshot {
    let period = UsagePeriod(inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
                             totalTokens: total, estimatedCostUSD: 0)
    return UsageSnapshot(inputTokens: total, outputTokens: 0, cacheReadTokens: 0, cacheWriteTokens: 0,
                         totalTokens: total, estimatedCostUSD: 0, today: period, last7Days: period, last30Days: period)
}

// MARK: - Test doubles

private struct Harness {
    let store: ProviderSnapshotStore
    let probe: ProbeRepository
    let other: BackgroundRepository
    let usage: ScriptedUsageRepository
    let diagnostics: FakeDiagnostics
    let clock: ManualClock
    let events = AttemptEvents()
    let coordinator: RefreshCoordinator

    init(claudeRepository: Bool = true, claudeTotal: UInt64 = 0, automaticRuns: Bool = true,
         usageFileWatcher: (any UsageFileWatching)? = nil) {
        let clock = ManualClock(now: ClaudeUsageProbeCoordinatorTests.start)
        let events = self.events
        let probe = ProbeRepository(clock: clock)
        let diagnostics = FakeDiagnostics(clock: clock)
        let other = BackgroundRepository()
        let usage = ScriptedUsageRepository(claudeTotal: claudeTotal)
        let store = ProviderSnapshotStore(now: { clock.now })
        self.store = store
        self.probe = probe
        self.other = other
        self.usage = usage
        self.diagnostics = diagnostics
        self.clock = clock
        coordinator = RefreshCoordinator(
            usageRepository: usage,
            quotaRepository: other,
            claudeUsageRepository: claudeRepository ? probe : nil,
            claudeAutomaticRunsAllowed: automaticRuns,
            store: store,
            clock: clock,
            usageFileWatcher: usageFileWatcher,
            claudeQuotaDiagnostics: diagnostics.completion,
            quotaAttemptObserver: { events.record($0) }
        )
    }

    func startedAndIdle() async {
        await coordinator.start()
        await waitUntilCompletedRuns(1)
        await other.waitUntilCallCount(1)
    }

    /// For a coordinator whose automatic runs are off: start, and wait for the
    /// Codex and Cursor refresh instead of a Claude run that must not come.
    func startedWithoutARun() async {
        await coordinator.start()
        await other.waitUntilCallCount(1)
    }

    /// `QuotaAttemptLedger.complete` is the last thing a run does before it
    /// frees its slot, with no suspension between them.
    func waitUntilCompletedRuns(_ expected: Int) async {
        await events.changes.wait { events.values.filter { $0.phase == .completed }.count >= expected }
    }

    func waitUntilUsageApplied(_ total: UInt64) async {
        await pollUntil { await store.snapshot(for: .claude).usage?.totalTokens == total }
    }

    /// Moves time a minute at a time, each minute only after every loop sleeps.
    func advance(minutes: Int) async {
        for _ in 0 ..< minutes {
            await clock.waitUntilSleeperCount(3)
            clock.advance(by: 60)
            await clock.waitUntilSleeperCount(3)
        }
    }
}

/// A watcher whose `start` stays suspended until the test resumes it.
private actor GatedUsageFileWatcher: UsageFileWatching {
    private var startContinuation: CheckedContinuation<Void, Never>?
    private var suspendedWaiters: [CheckedContinuation<Void, Never>] = []

    func start(using refreshRequest: UsageRefreshRequestToken) async {
        await withCheckedContinuation { continuation in
            startContinuation = continuation
            let waiters = suspendedWaiters
            suspendedWaiters = []
            for waiter in waiters { waiter.resume() }
        }
    }

    func stop() {}

    func waitUntilStartSuspended() async {
        if startContinuation != nil { return }
        await withCheckedContinuation { suspendedWaiters.append($0) }
    }

    func resumeStart() {
        let continuation = startContinuation
        startContinuation = nil
        continuation?.resume()
    }
}

private final class AttemptEvents: @unchecked Sendable {
    private let lock = NSLock()
    let changes = ConditionWaiters()
    private var recorded: [QuotaAttemptEvent] = []
    var values: [QuotaAttemptEvent] { lock.withLock { recorded } }
    /// What the dashboard would show after these events, in order.
    func activity() -> ClaudeQuotaCheckActivity {
        var activity = ClaudeQuotaCheckActivity()
        for event in values { activity.record(event) }
        return activity
    }
    func record(_ event: QuotaAttemptEvent) {
        lock.withLock { recorded.append(event) }
        changes.signal()
    }
}

private final class ProbeRepository: QuotaRepository, @unchecked Sendable {
    enum Outcome {
        case result(QuotaRefreshResult)
        case failure(any Error)

        func get() throws -> QuotaRefreshResult {
            switch self {
            case .result(let result): return result
            case .failure(let error): throw error
            }
        }
    }

    private let clock: ManualClock
    private let lock = NSLock()
    private let changes = ConditionWaiters()
    private let gate = DispatchSemaphore(value: 0)
    private var outcomes: [Outcome] = []
    private var holds = false
    private var held = false
    private var recordedRunIDs: [UInt64] = []
    private var recordedStarts: [Date] = []
    private var recordedCancels: [UInt64] = []
    private var concurrentCalls = 0
    private var highestConcurrentCalls = 0
    private var callsOutsideAnyTask: [Bool] = []

    init(clock: ManualClock) { self.clock = clock }

    var callCount: Int { lock.withLock { recordedRunIDs.count } }
    var runIDs: [UInt64] { lock.withLock { recordedRunIDs } }
    var startTimes: [Date] { lock.withLock { recordedStarts } }
    var cancelledThrough: [UInt64] { lock.withLock { recordedCancels } }
    var isHeld: Bool { lock.withLock { held } }
    /// The most calls that were inside `refresh` at once.
    var maxConcurrentCalls: Int { lock.withLock { highestConcurrentCalls } }
    /// True when every call ran outside any Swift task, so on a dispatch thread
    /// and not on the cooperative pool.
    var everyCallRanOutsideAnyTask: Bool { lock.withLock { !callsOutsideAnyTask.isEmpty && !callsOutsideAnyTask.contains(false) } }

    func script(_ outcome: Outcome) { lock.withLock { outcomes.append(outcome) } }
    func holdNext() { lock.withLock { holds = true } }
    func release() { gate.signal() }
    func waitUntilHeld() async { await changes.wait { self.isHeld } }
    func waitUntilCallCount(_ expected: Int) async { await changes.wait { self.callCount >= expected } }

    func triggersSeen(in events: AttemptEvents) -> [QuotaRefreshTrigger] {
        events.values.filter { $0.phase == .started }.map(\.trigger)
    }

    func refresh(intent: QuotaRefreshIntent) throws -> QuotaRefreshResult {
        guard case .claudeUsageReport(let runID) = intent else { throw BridgeFailure.nullPointer }
        let outsideAnyTask = withUnsafeCurrentTask { $0 == nil }
        let hold = lock.withLock { () -> Bool in
            callsOutsideAnyTask.append(outsideAnyTask)
            concurrentCalls += 1
            highestConcurrentCalls = max(highestConcurrentCalls, concurrentCalls)
            recordedRunIDs.append(runID)
            recordedStarts.append(clock.now)
            let hold = holds
            holds = false
            held = hold
            return hold
        }
        changes.signal()
        defer { lock.withLock { concurrentCalls -= 1 } }
        if hold {
            _ = gate.wait(timeout: .now() + .seconds(30))
            lock.withLock { held = false }
            changes.signal()
        }
        // With nothing scripted a run succeeds. An empty result would count as a
        // failure and start a backoff window.
        let scripted = lock.withLock { outcomes.isEmpty ? nil : outcomes.removeFirst() }
        return try scripted?.get() ?? weeklyQuota(resetsAt: nil)
    }

    func cancelClaudeUsageReport(through runID: UInt64) {
        lock.withLock { recordedCancels.append(runID) }
    }
}

/// The Codex and Cursor refresh.
private final class BackgroundRepository: QuotaRepository, @unchecked Sendable {
    private let lock = NSLock()
    private let changes = ConditionWaiters()
    private var calls = 0
    private var failure: (any Error)?

    var callCount: Int { lock.withLock { calls } }
    func scriptFailure(_ error: any Error) { lock.withLock { failure = error } }
    func waitUntilCallCount(_ expected: Int) async { await changes.wait { self.callCount >= expected } }

    func refresh(intent: QuotaRefreshIntent) throws -> QuotaRefreshResult {
        guard intent == .backgroundAll else { throw BridgeFailure.nullPointer }
        let error = lock.withLock { () -> (any Error)? in
            calls += 1
            return failure
        }
        changes.signal()
        if let error { throw error }
        return .init(snapshots: [.codex: QuotaSnapshot(windows: [
            try QuotaWindow(id: "codex.primary", title: "Primary", usedPercent: 10, resetsAt: nil),
        ])], errors: [:])
    }
}

private final class ScriptedUsageRepository: UsageRepository, @unchecked Sendable {
    private let lock = NSLock()
    private var total: UInt64

    init(claudeTotal: UInt64) { total = claudeTotal }

    func setClaudeTotal(_ value: UInt64) { lock.withLock { total = value } }

    func refresh() throws -> UsageRefreshResult {
        let current = lock.withLock { total }
        return .init(snapshots: [.claude: usage(total: current)], errors: [:])
    }
}

private final class FakeDiagnostics: @unchecked Sendable {
    private let lock = NSLock()
    private let clock: ManualClock
    private var respond: @Sendable (Date) -> ClaudeQuotaDiagnosticsRead = { _ in .failure(BridgeFailure.nullPointer) }
    private var reads = 0
    private var reports = 0

    init(clock: ManualClock) { self.clock = clock }

    var readCount: Int { lock.withLock { reads } }
    var reportCount: Int { lock.withLock { reports } }

    func script(_ respond: @escaping @Sendable (Date) -> ClaudeQuotaDiagnosticsRead) {
        lock.withLock { self.respond = respond }
    }

    var completion: ClaudeQuotaCompletionDiagnostics {
        ClaudeQuotaCompletionDiagnostics(
            read: { [self] in
                let respond = lock.withLock { () -> @Sendable (Date) -> ClaudeQuotaDiagnosticsRead in
                    reads += 1
                    return self.respond
                }
                return respond(clock.now)
            },
            report: { [self] _ in lock.withLock { reports += 1 } }
        )
    }
}

private final class ManualClock: ClockLike, @unchecked Sendable {
    private struct Sleeper {
        let deadline: Date
        let continuation: CheckedContinuation<Void, Error>
    }

    private let lock = NSLock()
    private let changes = ConditionWaiters()
    private var date: Date
    private var sleepers: [UUID: Sleeper] = [:]

    init(now: Date) { date = now }

    var now: Date { lock.withLock { date } }
    var sleeperCount: Int { lock.withLock { sleepers.count } }

    func setNowWithoutWakingSleepers(_ value: Date) { lock.withLock { date = value } }

    func waitUntilSleeperCount(_ expected: Int) async {
        await changes.wait { self.sleeperCount >= expected }
    }

    func sleep(for duration: Duration) async throws {
        try Task.checkCancellation()
        let id = UUID()
        let seconds = TimeInterval(duration.components.seconds)
        try await withTaskCancellationHandler(operation: {
            try await withCheckedThrowingContinuation { continuation in
                let cancelled = lock.withLock { () -> Bool in
                    if Task.isCancelled { return true }
                    sleepers[id] = .init(deadline: date.addingTimeInterval(seconds), continuation: continuation)
                    return false
                }
                if cancelled {
                    continuation.resume(throwing: CancellationError())
                } else {
                    changes.signal()
                }
            }
        }, onCancel: {
            let sleeper = self.lock.withLock { self.sleepers.removeValue(forKey: id) }
            sleeper?.continuation.resume(throwing: CancellationError())
        })
    }

    func advance(by interval: TimeInterval) {
        let due = lock.withLock { () -> [CheckedContinuation<Void, Error>] in
            date = date.addingTimeInterval(interval)
            let ready = sleepers.filter { $0.value.deadline <= date }
            ready.keys.forEach { sleepers.removeValue(forKey: $0) }
            return ready.values.map(\.continuation)
        }
        due.forEach { $0.resume() }
    }
}
