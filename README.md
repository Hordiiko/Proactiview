# Proactiview

Proactiview is an Android, Windows, iPhone, iPad, and Mac app for live voice conversations with Gemini 4 Live and GPT-Live-1.2. It is designed for blind and low-vision users. With Proactive Video, Gemini can speak when it notices a useful change in the camera view. It can describe where something is and suggest how to reposition the camera when it needs a clearer view. [Gemini Live API documentation](https://aistudio.google.com/docs/live-api/capabilities#proactive-video) · [GPT-Live-1.2](https://developers.openai.com/api/docs/models/gpt-live-1.2)

## Download

- [Latest Android version (APK)](https://github.com/paoscripts/Proactiview/releases/latest/download/Proactiview-Android.apk)
- [Latest Windows x64 version (ZIP)](https://github.com/paoscripts/Proactiview/releases/latest/download/Proactiview-Windows-x64.zip)
- iPhone, iPad, and Mac beta builds are distributed through TestFlight. Install TestFlight and open your Proactiview invitation on the device you want to use. Existing testers can update from the Proactiview entry in TestFlight. Proactiview supports iOS and iPadOS 17 or later and macOS 14 or later. [Apple’s TestFlight instructions](https://testflight.apple.com/) · [Proactiview for Apple platforms](Apple/README.md#install-the-apple-beta)

Install the APK on Android 8.0 or later. The GitHub and Google Play downloads use the same Android application ID. When switching between APKs with different signing certificates, export your Proactiview history and settings before reinstalling. On Windows, extract the ZIP to a writable folder and run `Proactiview.exe`. The Windows package includes .NET.

The Windows GitHub build checks for updates at startup. It downloads a newer release in the background and verifies the file against the SHA-256 digest published by GitHub. Open the downloaded update from the app, close Proactiview, and extract the ZIP into the existing app folder to keep your `settings.json` there.

## Start a conversation

1. Choose a default model and enter its API key. You can keep keys for both providers or import a Proactiview data file. [Gemini API keys](https://aistudio.google.com/apikey) · [OpenAI API keys](https://platform.openai.com/api-keys)
2. Select **Start conversation** and allow access to the microphone and camera. Both are on at the start of a call. Proactiview selects a rear camera when one is available and no other camera has been selected.
3. Wait for the connection sound. You can mute the microphone, turn the camera off, or switch cameras during the call. Open the live transcript to read the conversation as it happens. To hang up by voice, say “End this call.”

Open a saved conversation and select **Continue conversation** to give the selected model the latest portion of its transcript. New turns are added to the same entry.

## Use GPT-Live-1.2

GPT-Live-1.2 is available on Android, Windows, iPhone, iPad, and Mac. It takes live audio and video input, including the camera and the shared screen on platforms that offer screen sharing. Choose **GPT-Live-1.2** on the welcome screen or in **Settings** and enter an OpenAI Platform project API key with access to GPT-Live. On Windows, GPT-Live uses Microsoft Edge WebView2 Runtime. [OpenAI Platform API keys](https://platform.openai.com/api-keys) · [GPT-Live-1.2 documentation](https://developers.openai.com/api/docs/models/gpt-live-1.2) · [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)

With both keys saved, choose **Switch model** during a call. On Android, iPhone, iPad, and Mac, this is in **More conversation controls**. On Windows, it is a button on the call screen. If the current provider reports a quota limit, Proactiview tries the other model. The new session receives recent messages from the same conversation as context.

Open the voice picker in **Settings** to choose a GPT-Live voice and play a preview. The app uses your OpenAI API key to generate previews. On Windows, it can also play OpenAI’s published recordings for Vesper, Ripple, Willow, Brise, Nira, and Harema. The app remembers a voice and a web search setting for each provider. OpenAI web search starts off.

## Conversation controls

On Android and Windows, **Share conversation** sends the saved transcript as plain text to the system share sheet. Both apps show **What’s new** after you install an update. **Help** on the home screen lists voice commands. On Android it also includes tips for TalkBack and the shake gesture.

To type during a call, choose **Write a message** under **More conversation controls** on Android, iPhone, iPad, or Mac. Android also offers a screen reader action for this command and pauses camera or screen video while the message editor is open. On Windows, use the message field on the call screen and press Enter or select **Send**.

During an Android or Windows call, say “Search the web for where I can buy something like this.” Gemini can use a description of the item in the camera view to search for it. Help shows an example in your interface language. Clear **Allow Google Search** in Settings to turn off searching in new conversations. On Windows, select **Save** to apply the change. This may reduce the time it takes to receive a reply.

To get a notification when something changes in the live view, say “Tell me when the screen lights up.” The system instruction asks Gemini to watch silently and speak once it sees the change.

In Settings, the Gemini voice list uses the selected interface language when a matching catalog is available. You can preview a voice and edit the system instruction for the selected language. A filled API key field shows a link to its provider’s billing page. Android saves Settings changes automatically. On Windows, select **Save** to apply them. Extra echo protection pauses microphone transmission while the assistant speaks. You can change it during a call in **More conversation controls** or in the Windows call controls.

The app interface covers all 96 language entries in the Gemini 4 Live language table, with a shared English translation for regional English variants. [Gemini 4 Live language support](https://aistudio.google.com/docs/live-api/capabilities#supported-languages)

- Afrikaans, Akan, Albanian, Amharic, Arabic, Armenian, Assamese, Azerbaijani, Basque, Belarusian, Bengali, Bosnian
- Brazilian Portuguese, Bulgarian, Burmese, Catalan, Cebuano, Croatian, Czech, Danish, Dutch, English, Estonian, European Portuguese
- Faroese, Filipino, Finnish, French, Galician, Georgian, German, Greek, Gujarati, Hausa, Hebrew, Hindi
- Hungarian, Icelandic, Indonesian, Irish, Italian, Japanese, Kannada, Kazakh, Khmer, Kinyarwanda, Korean, Kurdish
- Latvian, Lithuanian, Macedonian, Malay, Malayalam, Maltese, Marathi, Mongolian, Māori, Nepali, Norwegian (Bokmål), Odia
- Oromo, Pashto, Persian, Polish, Punjabi, Quechua, Romanian, Romansh, Russian, Serbian, Simplified Chinese, Sindhi
- Sinhala, Slovak, Slovenian, Somali, Southern Sotho, Spanish, Swahili, Swedish, Tajik, Tamil, Telugu, Thai
- Traditional Chinese, Tswana, Turkish, Turkmen, Ukrainian, Urdu, Uzbek, Vietnamese, Welsh, Western Frisian, Wolof, Yoruba

During a call, select **Share screen** under **More conversation controls** on Android. On Mac, use **Share primary screen** in that same group. On Windows, select **Share primary screen** on the call screen. The shared screen replaces camera video. Android asks which screen or app to share. Select **Stop sharing screen** or **Turn on camera** to change the source again.

On Android and iPhone, Proactiview can turn on the flashlight when the rear-camera view becomes very dark during a call. Turning it off manually stops automatic lighting until the next call. The TalkBack actions on **More conversation controls** include **Toggle flashlight**. You can use those actions directly from the button.

You can switch to another app during a call. On Android, the Proactiview notification lets you reopen or end the call. On iPhone and iPad, the audio conversation continues in the background while iOS may pause camera capture. On Android, shake the phone during the call to pause the microphone, camera and screen sharing, and turn off the lights. Shake again to restore the previous state. You can disable the gesture or open **Shake sensitivity** in Settings.

With the camera on, select **Take photo** during a call. On Android it is under **More conversation controls** and in the TalkBack actions for that button. The app’s menu keeps the selected control in place after a toggle. With the microphone on, try “Take a photo and name it letter,” “Take a photo when my whole face is in frame,” or “Take a screenshot.” Android asks for permission if the screen is not already shared. A name you say is kept when automatic naming is off.

A sound confirms that the image was saved. On Android and Windows, photo filenames begin with `img`, and screenshot filenames begin with `screen`. Settings has separate switches for automatic descriptions and the date and time in names. Both are on by default. Select **Open captured images** on the home screen to open the folder. You can choose a different folder in Settings on Android and Windows. The default is **Pictures/Proactiview**. On Android, Settings displays the shared storage path, typically `/storage/emulated/0/Pictures/Proactiview`. On Android 8 and 9, allow storage access to save to the default folder. Photos use the camera feed, which is around 640 × 480 on Android and has a longest side of up to 640 pixels on Windows. Screenshots are saved as JPEGs with a longest side of up to 1280 pixels. On iPhone and iPad, **Open captured images** shows Proactiview captures from the Photos library when access is allowed. On Mac, it opens **Pictures/Proactiview** in Finder.

## Shortcuts and keyboard controls

- On Android, open the launcher shortcut **Start conversation** from the app icon. You can also pin the shortcut from Settings. Open TalkBack's actions menu on a conversation to open, continue, rename, share, favorite, delete, or select it. You can also open these actions by long-pressing the conversation.
- On the Android call screen, hold Volume Up to capture the camera view or the shared screen. Hold Volume Down to end the call. A short press adjusts volume. In Settings, you can assign either hold to changing the model, flashlight, microphone, or camera, ending the call, capturing an image, or sending a preset message.
- On iPhone and iPad, choose two call shortcuts in Settings. By default, the first takes a photo and the second ends the call. Run either from **More conversation controls**, its VoiceOver actions, or the **Run a conversation shortcut** action in Apple Shortcuts. On supported iPhones you can assign a shortcut to the Action button.
- On Windows, create a Start menu conversation shortcut from Settings.
- During a Windows call, **Ctrl+Shift+M** toggles the microphone, **Ctrl+Shift+O** toggles the camera, **Ctrl+Shift+P** takes a photo, **Ctrl+Shift+S** toggles screen sharing, and **Ctrl+Shift+H** ends the call. Press **Ctrl+Shift+A** to pause the microphone and active video source, then press it again to restore them. Use **Settings > Keyboard shortcuts during calls** to change the combinations or let them work while another app is active.
- Mac uses the same call shortcuts as Windows, including **Control+Shift+P** for a photo. Each shortcut can be enabled globally in Settings.
- In Windows conversation history, **Delete** deletes the selected conversation after confirmation. In Favorites, **Delete** removes it from Favorites. Press **Shift+F10** for more actions. In a transcript, **Up/Down** moves by line. **Ctrl+Up/Down** moves between messages and announces the message to a screen reader. **Ctrl+Left/Right** moves by word. **Ctrl+Home/End** goes to the start or end.

## Move data between devices

Use **Export history and settings** and **Import history and settings** in Settings. Select **Include API keys** to put both keys in the export. Clear it to create a copy without keys. Importing that copy preserves the keys saved on the destination device. Import replaces the settings included in the file and adds conversations that are missing on the device. Conversations with matching IDs keep their local content.

During a call, the app sends microphone audio and frames from the active video source to the selected provider. The app keeps conversation transcripts locally. Exports contain readable transcripts and can include readable API keys.

The data file is UTF-8 JSON, up to 32 MiB. Its top-level fields are `format` (`"Proactiview"`), `version` (`1`), `settings`, and `conversations`.

- `settings` contains preferences such as `liveProvider`, `voice` for Gemini, `openAiVoice` for GPT-Live, and `language`. The `prompts` object maps language tags to system instructions. An export with credentials can contain `apiKey` for Gemini and `openAiApiKey` for OpenAI.
- Mobile exports can also contain `callShortcutsMobile`. It stores both shortcut assignments and preset messages. Windows and Mac preserve it when importing and exporting the file.
- Each conversation contains `id` (UUID), `updatedAt` (Unix milliseconds), `name`, `favorite`, and `transcript`. Each transcript entry has `gemini` and `text`. Entries are stored in conversation order.

## Build from source

### Android

Install JDK 17 and Android SDK 35. From the repository root, run `gradlew.bat :app:assembleDebug :app:lintDebug` on Windows or `./gradlew :app:assembleDebug :app:lintDebug` on macOS and Linux. The APK is written to `app/build/outputs/apk/debug/app-debug.apk`.

### Windows

Install the .NET 10 SDK. Run `dotnet run --project PC/Proactiview.csproj` from the repository root.

To publish a self-contained executable, run this command.

```powershell
dotnet publish PC/Proactiview.csproj -c Release -r win-x64 --self-contained -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -p:DebugType=None -o PC/release
```

### iPhone, iPad, and Mac

The native SwiftUI implementation is maintained in [`Apple/`](Apple/). Install Xcode 16 or later and XcodeGen 2.38 or later, then follow the [Apple build and architecture guide](Apple/README.md).

