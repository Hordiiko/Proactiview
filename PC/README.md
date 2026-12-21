# Proactiview for Windows

Proactiview connects blind and low-vision users to Gemini 4 Live. With Proactive Video, Gemini can describe useful changes in the camera view without waiting for a question. [Gemini Live API documentation](https://aistudio.google.com/docs/live-api/capabilities#proactive-video)

[Download the latest Windows x64 release](https://github.com/paoscripts/Proactiview/releases/latest/download/Proactiview-Windows-x64.zip)

## GPT-Live-1.2

Select **GPT-Live-1.2** in **Live conversation model** on the welcome screen or in **Settings**. Enter an OpenAI Platform API key for a project that can use Live sessions, then select **Save**. Use **Voice** in Settings to hear a sample and choose from the 48 built-in voices. Sample generation uses the OpenAI API. [OpenAI Platform API keys](https://platform.openai.com/api-keys) · [GPT-Live-1.2](https://developers.openai.com/api/docs/models/gpt-live-1.2)

GPT-Live audio, camera and screen sharing use Microsoft Edge WebView2 Runtime. Each provider has its own API key, selected voice and web search setting. OpenAI web search starts off. [WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/)

The OpenAI key is encrypted for the current Windows user. Portable exports include both keys when **Include API keys** is selected. When both keys are saved, you can switch models during a call. Proactiview can also switch automatically when a provider reports that you have reached your quota.

## Get started

1. Extract the ZIP to a writable folder and run `Proactiview.exe`. The package includes .NET.
2. Paste a Gemini API key with **Ctrl+V** on the welcome screen and select **Save**. You can also import a Proactiview data file. [Get a Gemini API key](https://aistudio.google.com/apikey)
3. Select **Start conversation**. Both the microphone and the camera start on. Proactiview uses the last selected camera, or prefers a rear camera on first use.
4. Wait for the connection sound before speaking. Separate sounds indicate when the call ends and when you turn the microphone or camera on or off. To hang up by voice, say “End this call.”

If a device is unavailable, check the permissions for desktop apps in Windows privacy settings. A call stays active when the window is minimized and ends when the window is closed.

Enter a message in **Message to Gemini** during a call. Press Enter or select **Send**.

With the camera on, select **Take photo** or press **Ctrl+Shift+P**. You can also say “Take a photo and name it letter,” “Take a photo when my whole face is in frame,” or “Take a screenshot.” A sound confirms the save. Photo filenames begin with `img`, and screenshot filenames begin with `screen`. Settings lets you control automatic descriptions and date and time separately. The default folder is **Pictures/Proactiview**. Select **Open captured images** on the home screen to open it. Use Settings to choose a different folder.

Proactiview checks GitHub at startup and downloads verified updates. **Open update** opens the ZIP. Close the app before replacing the executable in the same folder as your `settings.json`.

## Use the keyboard

- **Tab** and **Shift+Tab** move between controls. **Alt+Left Arrow** returns to the previous view.
- During a call, **Ctrl+Shift+M** toggles the microphone, **Ctrl+Shift+O** the camera, **Ctrl+Shift+P** takes a photo, and **Ctrl+Shift+S** toggles screen sharing. **Ctrl+Shift+A** pauses the microphone and active video source and restores them on the next press. **Ctrl+Shift+H** ends the call.
- In history, **Enter** opens the selected conversation and **Delete** deletes it after confirmation. In Favorites, **Delete** removes it from Favorites. **Shift+F10** opens conversation actions. When selecting multiple entries, **Delete** acts on the checked entries.
- In a transcript, **Up/Down** moves by line. **Ctrl+Up/Down** moves between messages and announces the message to a screen reader. **Ctrl+Left/Right** moves by word. **Ctrl+Home/End** goes to the start or end. In a saved conversation, **Tab** goes directly from the transcript to **Continue conversation**. Expand **Live transcript** to read the current call.
- Select **Continue conversation** below a saved transcript to provide Gemini with the latest portion as context. New turns appear in the same history entry.

## Settings

- Select a voice to hear a sample. The voice list uses the selected interface language when Gemini provides a catalog for it. Proactiview caches samples locally for up to seven days.
- Edit the system instruction for the selected language. **Restore default** fills in the default instruction. **Save** applies the changes.
- Open **Keyboard shortcuts during calls** to change the key combinations or make individual shortcuts global.
- If Gemini repeatedly interrupts itself, enable **Extra echo protection** before the next call. The app pauses microphone transmission while Gemini speaks.
- Clear **Allow Google Search** and save to turn off searching in new conversations. This may reduce the time it takes to receive a reply.
- **Check credit balance in Google AI Studio** opens the billing page. [Gemini API billing](https://aistudio.google.com/docs/billing)
- Use **Create Start menu call shortcut** to launch `Proactiview.exe --call` from Start. Create the shortcut again if you move the app.

## Data file

`settings.json` next to `Proactiview.exe` stores settings, the API key, and conversation history. You can copy it to a phone and choose **Import history and settings** in Proactiview on Android. The file contains the key and transcripts in readable form. Store it securely.

Use **Export history and settings** for a portable copy. The **Include API keys** checkbox above the export button is selected by default. Clear it to export without keys. Importing that copy preserves the destination device's keys.

On upgrade, the app reads earlier settings from beside the executable or from `%LOCALAPPDATA%\Proactiview\settings.json` and copies history from `%LOCALAPPDATA%\Proactiview\History` into the combined file.

## Build

Install the .NET 10 SDK. From the `PC` folder, run `dotnet run --project Proactiview.csproj`. To publish the self-contained Windows x64 executable, run this command.

```powershell
dotnet publish Proactiview.csproj -c Release -r win-x64 --self-contained -p:PublishSingleFile=true -p:IncludeNativeLibrariesForSelfExtract=true -p:EnableCompressionInSingleFile=true -p:DebugType=None -o release
```

