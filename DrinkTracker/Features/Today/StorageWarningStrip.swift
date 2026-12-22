import SwiftUI

/// The one state where nothing is being saved, said on Today: the store could
/// not be opened and the app is running on memory (ADR-0004's 2026-12-21
/// amendment).
///
/// Settings said so already, and Today drew an ordinary empty day over it, with
/// a ＋ whose drinks end with the process. It is the watch's strip, for the
/// watch's reason and in the same words: a warning belongs where the logging
/// happens. A symbol plus words, both in primary ink, so colour carries nothing
/// alone.
///
/// Nothing is taken away beneath it. The app asks for the store again each time
/// it comes to the front, and what was logged meanwhile goes into it
/// (`StoreSession`), so ＋ is still worth tapping.
struct StorageWarningStrip: View {
  var body: some View {
    HStack(spacing: GlassTokens.Spacing.tight) {
      Image(systemName: "exclamationmark.triangle")
        .font(.subheadline.weight(.semibold))
      Text("Not saving — storage unavailable")
        .font(.subheadline)
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
    .foregroundStyle(.primary)
    .padding(.horizontal, GlassTokens.Spacing.cardPadding)
    .padding(.vertical, GlassTokens.Spacing.regular)
    .frame(maxWidth: .infinity)
    .background(
      Color.primary.opacity(0.10),
      in: .rect(cornerRadius: GlassTokens.Radius.control, style: .continuous)
    )
    .accessibilityElement(children: .combine)
  }
}
