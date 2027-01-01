import Foundation
import Testing

/// Saving a picture of a month or a year to Photos (ADR-0074), read from the
/// source because the share sheet and its question are Apple's.
///
/// - **The app says why it adds to Photos.** iOS offers Save Image only to an
///   app that does. Lose the text and the choice is gone from the sheet, with
///   no error anywhere. Lose it in Release alone and it is gone from TestFlight
///   and the App Store, and still there in every build run from Xcode.
/// - **It only ever adds.** The privacy policy says that Tallyist can't see
///   anybody's photos.
@Suite("Saving a picture to Photos")
struct PhotosAccessTests {
  @Test("The app's own two builds say why Tallyist adds to Photos")
  func bothBuildsSayWhy() throws {
    let project = try SourceScan.code("DrinkTracker.xcodeproj/project.pbxproj")
    let builds: [String] = project.components(separatedBy: "isa = XCBuildConfiguration;").filter {
      $0.contains(#"PRODUCT_BUNDLE_IDENTIFIER = "$(BUNDLE_ID_PREFIX).DrinkTracker";"#)
    }
    #expect(builds.count == 2)
    for build in builds {
      #expect(build.contains("INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription = \"\(Self.reason)\";"))
    }
  }

  /// What iOS shows when it asks. Word for word, because the second sentence is
  /// a promise, and the rest of this suite is what keeps it.
  private static let reason =
    "Tallyist adds a picture of your month or year when you choose to save one. "
    + "It can't see any of your photos."

  @Test("Nothing asks to see anybody's photos, or goes near the library")
  func addsAndNeverLooks() throws {
    let settings = try files(in: ["DrinkTracker.xcodeproj"], ending: "project.pbxproj")
    let plists = try files(in: Self.targets, ending: ".plist")
    #expect(!plists.isEmpty)
    for path in settings + plists {
      #expect(!(try SourceScan.code(path).contains("NSPhotoLibraryUsageDescription")), "\(path)")
    }

    let sources = try files(in: Self.targets, ending: ".swift")
    #expect(sources.count > 100)
    for path in sources {
      let code = try SourceScan.code(path)
      for name in Self.photosCode {
        #expect(!code.contains(name), "\(path) uses \(name)")
      }
    }
  }

  /// A new permission and the policy's words about it arrive together, and
  /// neither leaves alone.
  @Test(
    "Both copies of the policy say what the access is",
    arguments: ["docs/privacy-policy.md", "DrinkTracker/Features/Settings/PrivacyPolicyView.swift"])
  func thePolicySaysSo(_ path: String) throws {
    let words: [Substring] = try SourceScan.code(path).split { $0.isWhitespace || $0 == "\\" }
    let text: String = words.joined(separator: " ")
    #expect(text.contains("iOS asks whether Tallyist may add to your photo library"))
    #expect(text.contains("Tallyist can only add to it, and can't see any of your photos."))
  }

  private static let targets = [
    "DrinkTracker", "DrinkTrackerWidget", "DrinkTrackerWatch", "DrinkTrackerWatchWidget", "Shared",
    "DrinkTrackerCore/Sources",
  ]

  /// Ways to read the library, show it, or write to it without the share
  /// sheet. `import Photos` is the start of `import PhotosUI` too.
  private static let photosCode = [
    "import Photos", "PHPhotoLibrary", "PHAsset", "PhotosPicker", "UIImagePickerController",
    "UIImageWriteToSavedPhotosAlbum",
  ]

  /// Every file under these folders whose path ends so, by its path in the
  /// repository.
  private func files(in folders: [String], ending: String) throws -> [String] {
    let repository = URL(fileURLWithPath: #filePath)
      .deletingLastPathComponent()  // DrinkTrackerTests
      .deletingLastPathComponent()  // the repository
    var found: [String] = []
    for folder in folders {
      let walk = try #require(
        FileManager.default.enumerator(atPath: repository.appendingPathComponent(folder).path),
        "no \(folder)")
      let paths: [String] = walk.compactMap { $0 as? String }.filter { $0.hasSuffix(ending) }
      found += paths.map { "\(folder)/\($0)" }
    }
    return found
  }
}
