# Proactiview for Apple platforms

This directory contains the SwiftUI implementation of Proactiview for iPhone, iPad, and Mac. It supports live voice and camera conversations with Gemini 4 Live and GPT-Live-1.2.

## Install the Apple beta

Proactiview uses TestFlight for iPhone, iPad, and Mac betas. Install TestFlight on a device with iOS or iPadOS 17 or later or macOS 14 or later, then open your Proactiview invitation and select **Install**. Existing testers can open Proactiview in TestFlight and select **Update** when a new build is available. [Apple’s TestFlight instructions](https://testflight.apple.com/)

A version tag triggers the TestFlight workflow for the shared iPhone and iPad build and the separate Mac build. Both use the same release version. Apple reviews builds for external testing before they become available to external testers. [GitHub Releases](https://github.com/paoscripts/Proactiview/releases/latest) · [TestFlight publishing workflow](../.github/workflows/apple-testflight.yml) · [Release guide](../.github/RELEASING.md)

## Highlights

- Live conversations with Gemini 4 Live and GPT-Live-1.2.
- Camera streaming, camera switching, flashlight control, and photo capture on iPhone and iPad.
- Primary-screen sharing, photo capture, and configurable call shortcuts on Mac.
- **Open captured images** on the home screen shows Proactiview captures from the Photos library on iPhone and iPad and opens their folder in Finder on Mac.
- Background audio conversations on iPhone and iPad, subject to iOS camera suspension rules.
- Local conversation history, favorites, portable archives, and conversation continuation.
- Voice selection and previews for both providers.
- 96 interface languages with separate system instructions and search settings for Gemini and OpenAI.
- VoiceOver labels, values, custom actions, predictable focus order, and reduced navigation cost.
- API keys stored separately for each provider in Apple Keychain.

## Choose a model

On the welcome screen or under **Settings → Models and API key configuration**, choose a default model and enter its API key. Save both keys to use **Switch model** under **More conversation controls**. Proactiview can try the other provider if the current one reports a quota limit. The new session receives recent messages from the active conversation as context. [Gemini API keys](https://aistudio.google.com/apikey) · [OpenAI Platform API keys](https://platform.openai.com/api-keys)

On iPhone and iPad, open **Proactiview** in the Shortcuts app and run **Start conversation** to open the app and start a call with the configured model. During a call, **More conversation controls** opens a menu with a **Back** button.

GPT-Live requires an OpenAI Platform project with access to `gpt-live-1.2`. Its audio and video use WebRTC through WebKit. Choose a voice and play a preview in Settings. The preview uses the OpenAI API. [GPT-Live-1.2 documentation](https://developers.openai.com/api/docs/models/gpt-live-1.2)

## Requirements

- macOS 14 or later for development.
- Xcode 16 or later with the iOS 17 and macOS 14 SDKs.
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) 2.38 or later.
- An Apple Development team for device builds.
- An API key for the model you want to use.

The deployed applications support iOS and iPadOS 17 or later and macOS 14 or later.

## Generate and open the project

```bash
cd Apple
xcodegen generate
open Proactiview.xcodeproj
```

Select your development team in Xcode before running on a physical device. The production bundle identifier is `pl.proactivelive.app`. The iOS Debug configuration uses `pl.proactivelive.app.debug` so a development build can coexist with TestFlight.

For a compile-only validation that does not require signing:

```bash
xcodebuild \
  -project Proactiview.xcodeproj \
  -scheme Proactiview-iOS \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO \
  build

xcodebuild \
  -project Proactiview.xcodeproj \
  -scheme Proactiview-macOS \
  -configuration Debug \
  -destination 'generic/platform=macOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Run the `Proactiview-iOS` test plan from Xcode to execute the portable archive tests and the VoiceOver-oriented UI checks.

## Project layout

- `Sources/App` contains the SwiftUI application, navigation, and screen composition.
- `Sources/Core` contains settings, localization, conversation models, persistence, and portable archives.
- `Sources/Services` contains the Gemini and OpenAI transports, audio, camera, screen capture, shortcuts, Keychain storage, and accessibility announcements.
- [`LiveMedia`](../LiveMedia/) contains the shared WebRTC media bridge for GPT-Live.
- `Resources` contains localized strings, the privacy manifest, app icons, and call sounds.
- `Tests` and `UITests` contain portable archive and accessibility checks.
- `Supporting` contains sandbox entitlements and App Store export settings.
- `project.yml` is the canonical XcodeGen project definition. Generated Xcode project files are intentionally ignored.

## Privacy and security

The application connects directly to the selected provider. It sends microphone audio, frames from the active video source, and recent transcript text when resuming or switching models. API keys are stored in Apple Keychain. Conversation history stores text transcripts locally. Exports can contain readable API keys if you select **Include API keys**.

The privacy manifest is in `Resources/PrivacyInfo.xcprivacy`. The repository includes the [Apple privacy policy](docs/privacy-policy.html).

Never commit API keys, signing certificates, provisioning profiles, exported archives, App Store credentials, or device logs.

## Accessibility

Accessibility is a release requirement, not a follow-up task. Changes to interactive views should be tested with VoiceOver on a physical iPhone and with VoiceOver on Mac. Preserve concise labels, meaningful values, custom actions for secondary commands, and direct navigation between conversation entries. Additional implementation notes are available in `docs/DOSTEPNOSC.md`.
