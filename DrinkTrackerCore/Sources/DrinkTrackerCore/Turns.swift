import Foundation

/// Async work done one piece at a time, in the order it was asked for.
///
/// Main-actor code gives way at every `await`, so two pieces of work that each
/// read the log, wait for Health and then write can land inside one another.
/// Two edits of one drink that did so could leave Health without it (ADR-0004's
/// second 2026-12-22 amendment). A turn starts when the one before it has finished.
///
/// It runs to its end whoever asked: cancelling the caller neither stops it nor
/// lets the next one start early. Work that asks for a turn inside its own would
/// wait for itself.
@MainActor
public final class Turns {
  private var last: Task<Void, Never>?

  public init() {}

  /// Runs `work` once everything asked for before it is done, and returns what
  /// it returns.
  public func take<Value: Sendable>(_ work: @escaping @MainActor () async -> Value) async -> Value {
    let before = last
    let turn = Task { @MainActor in
      await before?.value
      return await work()
    }
    last = Task { @MainActor in _ = await turn.value }
    return await turn.value
  }
}
