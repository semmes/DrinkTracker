# 0074 — A picture is saved to Photos by iOS's own Save Image, and Tallyist can only add

**Status:** accepted; ships in 1.9 · **Date:** 2027-01-01 ·
**Relates to:** ADR-0027 (the calendar's pictures, and the share sheet as their one way out), ADR-0029
(the year in review), ADR-0064 (the Share control), ADR-0024 (the policy's copies)

## Context

The owner asked on 2027-01-01, about the two pictures of a year that has ended: *"The one thing I'd want
to do is save either option as images to my Photos app. I see that I can save it to Files but not seeing
an option to save it to Photos."*

Nothing was wrong with the pictures. iOS has an action for this, Save Image, and leaves it out of the
share sheet when the app doesn't say why it adds to Photos. Tallyist didn't say. On iOS 26.5 and 27.2
the sheet had no Save Image for any of the calendar's pictures. With the text added it had one for all
of them.

The other way was a button of our own, "Save to Photos", beside Share. It would be in sight without
opening a sheet. It could say that the picture was saved, and after a no it could say where to change
that. It would also be a second control for what Share does, under a card that has just the one
(ADR-0064), with Photos code to keep and words of our own for each way a save can fail.

## Decision

**The app says why it adds to Photos, and iOS does the rest.** The text is in the app's two build
configurations (`NSPhotoLibraryAddUsageDescription`): "Tallyist adds a picture of your month or year
when you choose to save one. It can't see any of your photos." Nothing that draws or shares a picture
changed for it.

**Tallyist can add to the library and never look at it.** It doesn't ask to read, has no photo picker,
and calls nothing in Photos. The privacy policy says what the access is, and `PhotosAccessTests` fails
if any of this stops being true.

## Consequences

- Every picture the calendar shares can be saved: a month, a year as a calendar, a year in review. The
  log export can't, because it isn't a picture.
- iOS asks once, at the first Save Image. Nobody who doesn't use it is asked.
- **After "Don't Allow", the sheet has no Save Image, and nothing there says why.** It comes back once
  Add Photos Only is chosen in the Settings app, under Apps → Tallyist → Photos or under Privacy &
  Security → Photos → Tallyist. The support page gives the first way and the privacy policy the second,
  which the app's own copy has under Settings → Privacy Policy. Nothing in the app points there from the
  sheet.
- Nothing says "Saved". The sheet closes.
- Photos holds the picture as Tallyist made it: a PNG 1,080 pixels wide, with nothing in it that names
  the device or the reader. Photos keeps a note of its own that Tallyist added it.
- A saved picture outlives the app. Deleting Tallyist leaves it in Photos, and the policy and the support
  page say so where they list what deleting the app doesn't reach.
- It is one more permission for the policy, the support page and the notes to App Review to explain.
  App Privacy stays Data Not Collected, since the developer receives nothing.

## How to reopen

If readers write in because they can't find Save Image, or because they said no and lost it, the button
of our own is next, with the same access. Anything that would look at the library is a different
decision, and the policy changes first.
