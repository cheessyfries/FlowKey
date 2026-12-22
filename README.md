# FlowKey

FlowKey is a standalone native iOS app with a custom QWERTY keyboard extension. It uses only Apple frameworks: SwiftUI, UIKit, SwiftData, Speech, AVFoundation, Translation, and Foundation. There are no third-party packages.

## Targets

| Target | Bundle ID | Product |
| --- | --- | --- |
| `FlowKey` | `com.flowkey.app` | Main companion app |
| `FlowKeyExtension` | `com.flowkey.app.extension` | Custom keyboard extension (`UIInputViewController`) |

Both targets use the App Group `group.com.flowkey.shared` for the SwiftData store and `UserDefaults`. Minimum deployment target: iOS 18.0.

## Features

### Keyboard (`FlowKeyExtension`)

- **Smart QWERTY engine**: the grid layout and hit testing live in `Shared/KeyboardLayout.swift`. A UIKit touch layer sends exact `(x, y)` coordinates to `KeyboardViewModel`, and `KeyboardLanguageModel` uses embedded English letter-bigram and word-prefix tables to expand the hit radius of likely next letters.
- **Live predictions and autocorrect**: `UITextChecker` supplies three suggestions in the bar above the number row. Space or punctuation autocorrects a misspelled word, and the next Backspace reverts that correction.
- **Number row and keys**: permanent 1–0 row, a 123/ABC symbols layer, long-press accents and punctuation, globe / next-keyboard key, shift, backspace, return, and space.
- **Gestures**: swipe left on Backspace to delete whole words; drag horizontally on the spacebar to move the cursor with `adjustTextPosition(byCharacterOffset:)`.
- **Haptics and Liquid Glass styling**: subtle `UIImpactFeedbackGenerator` taps (controlled by the shared Settings toggle) and translucent material keycaps with gradient strokes.
- **Utility strip**: four toggleable panels above the predictive bar:
  1. **Clipboard Vault** — reads `UIPasteboard.general.string` when the keyboard opens, ignores duplicates, saves to shared SwiftData, and shows pinned/recent items in a scrollable two-column grid. Tap a card to insert.
  2. **Smart Voice** — the Mic button opens `flowkey://dictate` in the companion app. The Voice panel shows the newest cleaned draft from the shared App Group inbox and inserts it with one tap.
  3. **Instant Translator** — type in the scratchpad with the keyboard below (or paste), pick Spanish, French, Japanese, or German, translate with Apple's Translation framework (`TranslationSession`), and tap Insert.
  4. **Calculator & Macros** — evaluate expressions such as `45*1.2` with a one-tap insert result button, and tap quick-reply snippet pills to insert saved macros.

### Companion app (`FlowKey`)

- **Clipboard tab**: search, filter by type or category, pin, copy, edit, delete, and add clips or prompts.
- **Voice Studio tab**: opened automatically by `flowkey://dictate`. Requests microphone and speech permission, records live speech with `SFSpeechRecognizer` and `AVAudioEngine`, removes filler words and adds punctuation, optionally runs an OpenAI/Groq cleanup through native `URLSession`, saves the transcript to the vault and shared inbox, and offers Copy / Send to Keyboard actions.
- **Settings tab**: setup guide for the keyboard and Allow Full Access, an App Group status row, haptics toggle, text-expander snippets, and the optional AI cleanup provider/API key.

## Build locally

Requirements: Xcode 16 or newer, iOS 18 SDK, and a Mac.

```bash
xcodebuild \
  -project FlowKey.xcodeproj \
  -scheme FlowKey \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" \
  build
```

For a signed development build, open `FlowKey.xcodeproj` in Xcode, choose a team for both targets, and make sure the App Group `group.com.flowkey.shared` exists in that team and is enabled in both entitlements files. Translation generally needs a physical device and may ask to download a language pack.

## Unsigned IPA in GitHub Actions

`.github/workflows/build.yml` runs on `macos-latest`. It builds both targets unsigned, verifies that `FlowKey.app/PlugIns/FlowKeyExtension.appex` exists with the keyboard extension point and a child bundle ID, wraps `Payload/FlowKey.app` into `FlowKey.ipa`, prints the SHA-256, and uploads the `FlowKey-unsigned-ipa` artifact with 14-day retention. The unsigned IPA must be signed by your sideload tool or provisioning service before a device will install it.

## Enable the keyboard

1. Open FlowKey once, then go to Settings → General → Keyboard → Keyboards → Add New Keyboard → FlowKey.
2. Tap FlowKey and enable **Allow Full Access**. Shared storage, the clipboard vault, and opening `flowkey://dictate` depend on open access.
3. In any app, tap a text field and tap the globe key until FlowKey appears.

## Notes and limits

- iOS has no public API for a keyboard extension (or an app) to switch back to the previous app. Voice Studio sends the transcript to the shared inbox immediately; switch back manually and tap **Insert latest** in the Voice panel.
- Reading the pasteboard can show the system paste banner. Duplicate captures are ignored.
- Translation uses `TranslationSession` (iOS 18+). The Translation framework does not translate in the iOS Simulator.
- The AI API key is stored in shared App Group `UserDefaults`; it is sent only to the provider selected in Settings. Use a restricted key if you share a device.
