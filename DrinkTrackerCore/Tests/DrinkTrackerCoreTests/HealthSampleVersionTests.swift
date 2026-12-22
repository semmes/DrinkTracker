import Foundation
import Testing

@testable import DrinkTrackerCore

/// The one number that orders a drink's samples, on every device, and says which
/// was its first (ADR-0071).
@Suite("Health sample versions")
struct HealthSampleVersionTests {
  private let moment = Date(timeIntervalSince1970: 1_700_000_000)

  @Test("A version is when the sample was written, to a millisecond or two", arguments: [true, false])
  func written(_ isFirst: Bool) {
    let version = HealthSampleVersion.next(after: [], isFirst: isFirst, at: moment)
    let expected: Int = isFirst ? 1_700_000_000_000 : 1_700_000_000_001
    #expect(version.number == expected)
    #expect(version.isFirst == isFirst)
  }

  @Test("It is above every one it takes the place of, whatever the clock says", arguments: [true, false])
  func above(_ isFirst: Bool) {
    let ahead: [HealthSampleVersion] = [.init(1_800_000_000_000), .init(1_800_000_000_003), .init(5)]
    let version = HealthSampleVersion.next(after: ahead, isFirst: isFirst, at: moment)
    #expect(version > .init(1_800_000_000_003))
    #expect(version.number <= 1_800_000_000_005)
    #expect(version.isFirst == isFirst)
  }

  @Test("Each edit of a drink is above the one before, within the same millisecond too")
  func inTurn() {
    var standing = HealthSampleVersion.next(after: [], isFirst: true, at: moment)
    for _ in 0..<5 {
      let edit = HealthSampleVersion.next(after: [standing], isFirst: false, at: moment)
      #expect(edit > standing)
      #expect(!edit.isFirst)
      standing = edit
    }
  }

  /// How Health is asked for the samples written up to a moment.
  @Test("One written by a moment is not above that moment's own number")
  func upTo() {
    let limit = HealthSampleVersion(upTo: moment)
    let before = HealthSampleVersion.next(after: [], isFirst: false, at: moment.addingTimeInterval(-1))
    let after = HealthSampleVersion.next(after: [], isFirst: true, at: moment.addingTimeInterval(1))
    #expect(before < limit)
    #expect(after > limit)
  }
}
