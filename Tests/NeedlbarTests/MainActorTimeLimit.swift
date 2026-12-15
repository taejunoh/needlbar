import Testing

extension Trait where Self == TimeLimitTrait {
    /// The hang guard for suites that run on the main actor.
    ///
    /// Test suites run in parallel but share one main actor, so a test's time includes waiting for
    /// other suites' layout work. On the CI runner a test that takes milliseconds alone measured
    /// 47 to 60 seconds, so a one-minute limit fails without a hang.
    static var mainActorHangGuard: Self { .timeLimit(.minutes(5)) }
}
