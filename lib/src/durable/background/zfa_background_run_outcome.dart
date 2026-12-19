/// How one background wakeup ended, and what that ending does to the task's
/// checkpoint and retry budget.
///
/// The two-tier checkpoint semantics live here. The **background tier** is the
/// OS wakeup, which runs under a finite budget and may be killed at any
/// suspension point; the **foreground tier** is a normal app run, which has
/// the UI/WebView surfaces and an interactive user. An outcome decides which
/// tier owns the task next:
///
/// - [completed] releases both the checkpoint and the retry budget.
/// - [checkpointedForForeground] and [requiresUserAuth] park the task for the
///   foreground tier, keeping its checkpoint and charging no attempt, so a run
///   that could not make progress in the background never exhausts retries.
///   The next foreground open resumes the parked checkpoint through the
///   supervisor.
/// - [failedRetryable] keeps the checkpoint and charges one attempt, which is
///   what the OS scheduler's backoff is allowed to consume.
enum ZfaBackgroundRunOutcome {
  /// Finished inside the OS background budget.
  completed,

  /// The run met work that needs a foreground surface (a JS bot challenge, an
  /// OAuth redirect, a WebView the OS does not allow in the background). The
  /// checkpoint is persisted and no retry is burned; the task auto-resumes on
  /// the next foreground open.
  checkpointedForForeground,

  /// The session expired (`UnauthenticatedFailure`). The task pauses with its
  /// checkpoint intact until the user re-authenticates.
  requiresUserAuth,

  /// A transient failure (network, rate limit) eligible for the OS
  /// scheduler's backoff. The checkpoint survives and one attempt is burned.
  failedRetryable;

  /// Whether this outcome keeps the task's checkpoint for a later run.
  bool get preservesCheckpoint => switch (this) {
    ZfaBackgroundRunOutcome.completed => false,
    ZfaBackgroundRunOutcome.checkpointedForForeground => true,
    ZfaBackgroundRunOutcome.requiresUserAuth => true,
    ZfaBackgroundRunOutcome.failedRetryable => true,
  };

  /// Whether this outcome charges one attempt to the OS retry budget.
  bool get consumesRetryBudget =>
      this == ZfaBackgroundRunOutcome.failedRetryable;

  /// Whether this outcome parks the task until a foreground open.
  bool get parksForForeground => switch (this) {
    ZfaBackgroundRunOutcome.completed => false,
    ZfaBackgroundRunOutcome.checkpointedForForeground => true,
    ZfaBackgroundRunOutcome.requiresUserAuth => true,
    ZfaBackgroundRunOutcome.failedRetryable => false,
  };
}
