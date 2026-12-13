/// Scenario selection policy for generated mock/fake providers and ports.
///
/// Consumed by `zuraffa_codegen`'s mock emitters so test doubles can switch
/// between nominal, empty, and typed-failure outcomes without boolean flags.
enum MockScenarioPolicy {
  /// Returns the deterministic nominal fixture.
  happyPath,

  /// Returns an empty collection or absent result.
  empty,

  /// Returns a typed failure instead of succeeding.
  failure,

  /// Returns a typed timeout failure.
  timeout,

  /// Returns a typed cancellation failure.
  cancelled,
}
