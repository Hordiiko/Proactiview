## Proactiview 5.3.4 build 11

### Changes since build 10

- On iPhone, iPad and Mac, we fixed how Proactiview saves your model order and web search preferences. Your choices should persist when you reopen the app or start a conversation from a shortcut.
- If your Apple device temporarily blocks access to your history, Proactiview protects saved conversations from being overwritten and retries when access returns. You can also choose “Try again”. The buttons are now called “Import history and settings” and “Export history and settings”, just like on Android.
- On Android and Apple devices, API key fields keep their labels after you enter a key. TalkBack and VoiceOver announce the name on the field itself, including the separate key for Gemini Live Duplex 1.
- We reduced shake sensitivity at all three levels on Android, iPhone and iPad. Walking or putting your device down should be less likely to pause a conversation. Your chosen sensitivity level stays the same.
- On Android, updating from an older version no longer turns OpenAI web search back on if you turned it off. If you haven’t chosen a setting yet, search is still on by default.

### Zmiany od kompilacji 10

- Na iPhonie, iPadzie i Macu poprawiliśmy zapisywanie kolejności modeli i ustawień wyszukiwania w internecie. Po ponownym uruchomieniu aplikacji lub rozpoczęciu rozmowy ze skrótu powinny obowiązywać Twoje ostatnie wybory.
- Gdy urządzenie Apple chwilowo nie pozwala odczytać historii, aplikacja chroni zapisane rozmowy przed nadpisaniem i ponawia próbę po odzyskaniu dostępu. Możesz też wybrać „Spróbuj ponownie”. Przyciski „Zaimportuj historię i ustawienia” i „Wyeksportuj historię i ustawienia” mają teraz takie same nazwy jak na Androidzie.
- Na Androidzie i urządzeniach Apple pola kluczy API zachowują etykiety po wpisaniu klucza. TalkBack i VoiceOver podają nazwę bezpośrednio na polu, także przy osobnym kluczu Gemini Live Duplex 1.
- Na Androidzie, iPhonie i iPadzie zmniejszyliśmy czułość potrząśnięcia na wszystkich trzech poziomach. Zwykłe ruchy podczas chodzenia lub odkładania urządzenia powinny rzadziej wstrzymywać rozmowę. Twój wybrany poziom czułości pozostaje bez zmian.
- Na Androidzie aktualizacja ze starszej wersji nie włącza już ponownie wyszukiwania w OpenAI, jeśli zostało wyłączone. Gdy nie ma jeszcze zapisanego wyboru, wyszukiwanie pozostaje domyślnie włączone.

### Build 10

### Changes since build 9

- On Android, iPhone, iPad and Mac, open “More conversation controls” to show or hide the live transcript. You can also use “Show live transcript” or “Hide live transcript” directly from the VoiceOver or TalkBack actions on that control. If you already added the command, it stays in place. Otherwise, you’ll find it at the end of each list. You can move or remove it in Settings. On Apple devices, “Delete” in the command editor removes only the command.
- On Android, Gemini 4 Live now waits longer for Google results. If a search times out or you cancel it, you can ask another question right away. We also improved how Gemini Live Duplex 1 handles explicit requests to search Google on all platforms. Android diagnostic logs help identify where a search stopped without recording your question or the results.
- On Android and Apple devices, resuming a conversation after changing the voice or search settings now plays the resume sound. This includes the first shake while you’re in another tab.
- On supported phones and tablets, setup instructions disappear once you connect the app to Meta. After you grant camera access, a confirmation replaces the permission button. Once video is stable, “Ray-Ban glasses camera” replaces the phone’s camera switch. VoiceOver also announces when the glasses become available, before the video starts.

### Zmiany od kompilacji 9

- Na Androidzie, iPhonie, iPadzie i Macu transkrypcję znajdziesz teraz pod przyciskiem „Więcej opcji sterowania rozmową”. Wybierz „Pokaż transkrypcję na żywo” lub „Ukryj transkrypcję na żywo”. Bez otwierania listy możesz użyć tego samego polecenia w czynnościach VoiceOver lub działaniach TalkBacka. Jeśli polecenie było już na liście, zachowa swoją pozycję. W przeciwnym razie znajdziesz je na końcu. W ustawieniach możesz je przenieść lub usunąć. Na urządzeniach Apple opcja „Usuń” w edytorze usuwa tylko wybrane polecenie.
- Na Androidzie Gemini 4 Live ma więcej czasu na odebranie wyników z Google. Po anulowaniu wyszukiwania lub przekroczeniu czasu możesz od razu zadać kolejne pytanie. Poprawiliśmy też obsługę wyraźnych próśb o wyszukanie informacji w Gemini Live Duplex 1 na wszystkich platformach. Dziennik techniczny aplikacji na Androidzie pomaga teraz ustalić, na którym etapie zatrzymało się wyszukiwanie, bez zapisywania treści pytania i wyników.
- Na Androidzie i urządzeniach Apple po zmianie głosu lub ustawień wyszukiwania w trakcie rozmowy usłyszysz sygnał wznowienia. Dotyczy to również pierwszego potrząśnięcia poza ekranem rozmowy.
- Na obsługiwanych telefonach i tabletach po połączeniu aplikacji z Meta znika instrukcja konfiguracji. Po przyznaniu dostępu do kamery okularów w miejscu przycisku pojawia się potwierdzenie. Gdy obraz z okularów jest stabilny, w miejscu przełącznika aparatu telefonu pojawia się „Kamera okularów Ray-Ban”. VoiceOver wcześniej informuje o wykryciu okularów.

### Build 9

### Changes since build 8

- On Android, iPhone and iPad, shake to resume a conversation in another tab. Shake again to pause. Try a new voice without leaving the voice list. Resuming stops the sample and keeps your place. TalkBack and VoiceOver also offer “Resume conversation” and “Pause conversation” on the selected voice and the Home tab.
- Switching tabs still pauses the conversation. A phone call takes priority, and screen sharing stays paused until you return to Home. On Android, a single shake is less likely to trigger several times.
- Improved Google Search in Gemini 4 Live and Gemini Live Duplex 1. Gemini 4 Live can wait briefly for a delayed transcript of a spoken search request. Duplex uses the Gemini search setting when the two models share settings and its own setting otherwise.
- On Android, Duplex trims excess silence when playback falls behind. Technical logs now include playback queue duration and microphone activity during replies to help diagnose interruptions.
- Where Meta glasses are supported, open “Set up the connection to Meta glasses” in Settings to find connection status, camera permissions and setup instructions in one place.

### Zmiany od kompilacji 8

- Na Androidzie, iPhonie i iPadzie możesz potrząsnąć urządzeniem, aby wznowić rozmowę w innej zakładce. Potrząśnij ponownie, żeby ją wstrzymać. Nowy głos wypróbujesz bez wychodzenia z listy. Po wznowieniu próbka się zatrzyma, a kursor pozostanie na wybranym głosie. Na głosie i zakładce „Strona główna” znajdziesz też polecenia „Wznów rozmowę” i „Wstrzymaj rozmowę” w TalkBacku i VoiceOver.
- Zmiana zakładki nadal wstrzymuje rozmowę. Połączenie telefoniczne ma pierwszeństwo, a udostępnianie ekranu pozostaje wstrzymane do powrotu na stronę główną. Na Androidzie ograniczyliśmy wielokrotne wykrywanie jednego potrząśnięcia.
- Usprawniliśmy wyszukiwanie w Google w modelach Gemini 4 Live i Gemini Live Duplex 1. Gemini 4 Live może chwilę poczekać na brakujący fragment transkrypcji prośby. Jeśli modele współdzielą ustawienia, Duplex korzysta z przełącznika wyszukiwania Gemini. W przeciwnym razie ma własny przełącznik.
- Na Androidzie Duplex pomija nadmiar ciszy, gdy odtwarzanie się opóźnia. Aby ułatwić diagnozowanie problemów z przerywaniem odpowiedzi, w logach technicznych dodaliśmy czas oczekiwania dźwięku w kolejce i informacje o pracy mikrofonu podczas odpowiedzi.
- Na obsługiwanych urządzeniach wybierz w ustawieniach „Konfiguracja połączenia z okularami Meta”. W jednym miejscu sprawdzisz stan połączenia, uprawnienia kamery i instrukcję konfiguracji.

### Build 8

### Changes since build 7

- On Android, iPhone, iPad and Mac, turn on “Show tabs during a conversation” in Settings to use Conversation history, Help and contact or Settings during a call. Tabs are hidden by default. Switching away from Home pauses the microphone, video and assistant. Returning to Home resumes the conversation unless another pause is still active. Your mute and camera choices are preserved.
- Changing the active model’s voice, instructions or search settings opens a new model session on return. The app uses the available transcript for context and keeps the conversation’s history preference. An idle connection can still time out.
- On Android, TalkBack can briefly lower the assistant’s volume without cutting off the current reply when you shake to pause. A second shake restores the previous microphone, camera and flashlight states.
- On iPhone and iPad, Shortcuts offers “Start conversation”, “Shortcut 1” and “Shortcut 2” without asking for a number. The new “Shortcuts and widget” guide in Settings and Help and contact shows current assignments and explains the widget and Back Tap on supported iPhones. Existing shortcuts still work.
- On iPhone and iPad, the rear camera starts by default when permitted. Its startup state is visible and a request to turn it off while connecting is respected. Show live transcript comes before More conversation controls. VoiceOver retains the familiar camera announcements. Audio session changes no longer block the interface.
- Updated Android build tools and expanded automated checks for accessibility, audio interruptions, shortcuts and switching tabs. The Windows packages use the new build number and updated release notes.

### Zmiany od kompilacji 7

- Na Androidzie, iPhonie, iPadzie i Macu włącz w ustawieniach „Pokazuj zakładki podczas rozmowy”, aby skorzystać z historii, pomocy lub ustawień w trakcie połączenia. Domyślnie zakładki są ukryte. Zmiana zakładki wstrzymuje mikrofon, obraz i asystenta. Powrót na stronę główną wznawia rozmowę, o ile nie trwa inna przerwa. Aplikacja pamięta stan mikrofonu i kamery.
- Po zmianie głosu, instrukcji lub wyszukiwania używanego modelu aplikacja przy powrocie otwiera nową sesję. Korzysta z dostępnej transkrypcji i zachowuje wybór zapisywania rozmowy. Dostawca może rozłączyć długo nieużywaną sesję.
- Na Androidzie po potrząśnięciu TalkBack może chwilowo ściszyć odpowiedź, a asystent dokończy wypowiedź. Kolejne potrząśnięcie przywraca poprzedni stan mikrofonu, kamery i latarki.
- Na iPhonie i iPadzie w aplikacji Skróty czekają „Rozpocznij rozmowę”, „Skrót 1” i „Skrót 2”. Poradnik „Skróty i widżet” w ustawieniach oraz pomocy pokazuje przypisane funkcje i opisuje dodawanie widżetu. Na obsługiwanych iPhone’ach wyjaśnia też stuknięcie w tył. Wcześniejsze skróty nadal działają.
- Na iPhonie i iPadzie tylny aparat domyślnie włącza się po przyznaniu dostępu. Można go wyłączyć już podczas łączenia. Widać stan uruchamiania kamery. Przycisk transkrypcji znajduje się przed dodatkowymi opcjami. Zachowano znane komunikaty VoiceOver o kamerze i poprawiono płynność interfejsu przy zmianach stanu dźwięku.
- Zaktualizowano narzędzia Androida i rozszerzono testy dostępności, przerw w odtwarzaniu, skrótów i zakładek. Pakiety dla Windows otrzymały nowy numer kompilacji i opis zmian.

### Build 7

### Conversation controls

- Improved spoken commands in Gemini Live Duplex. Say “End conversation” or “Take a photo”. On Android and iOS, you can also say “Turn on the flashlight” or “Turn off the flashlight”.
- On Android, the live transcript button now comes before More conversation controls. In Settings, you can add microphone, camera, camera switching, live transcript and end conversation to the menu and screen reader actions. Existing choices stay in place.
- Shake to pause. The assistant finishes its current reply, then stays quiet until you shake again. The microphone, camera, screen sharing and lights pause immediately.
- Improved camera frame timing for Gemini Live Duplex on Android.

### Earlier changes in 5.3.4

### WebRTC and Ray-Ban Meta glasses

- Gemini Live Duplex on iPhone now uses WebRTC to reduce audio delay. Thanks to [Guliwer777](https://github.com/Guliwer777) for implementing [WebRTC](https://github.com/paoscripts/Proactiview/pull/48) and [Ray-Ban Meta camera support](https://github.com/paoscripts/Proactiview/pull/49) on iOS.
- The glasses camera is also available on Android 10 and later. Pair the glasses in Meta AI, then open Settings in Proactiview to connect and grant camera access. The Meta beta requires a separate invitation. The app can switch back to the phone camera in the foreground if you have granted permission.

### Conversations

- Start a conversation without saving it to history. On Android, hold Start conversation or use its TalkBack action. On iPhone and iPad, use the button’s context menu or VoiceOver action. On Mac, use the context menu. On Windows, press Shift+F10 on the button.
- The choice applies to that conversation, including reconnects, model changes and recovery from a failed switch. The conversation stays out of history and history backups. Starting a regular conversation still saves it. Model requests and local technical diagnostics continue to work.
- The first item in a call identifies the active model and updates when you change models. Screen readers can read it, and on Windows it is reachable with Tab.
- On Android, iPhone and iPad, one camera control replaces two choices. Its label names the camera you will switch to. On iPhone and iPad, the app ignores repeated switches while a change is in progress.

### Reporting problems and privacy

- In Help and contact, choose Report a problem. On all platforms, including macOS and Windows, enter a description and choose whether to include technical logs. The description field receives focus, and the mail button becomes available after you enter text. If preparation fails, you can retry without retyping the description.
- Turning off logs also omits the settings summary. The choice applies to one report. If you include logs, Android, macOS and Windows attach a text file. On iPhone and iPad, short reports go in the email body and longer ones use the share sheet. You decide whether to send the message.
- Local logs cover up to 24 hours and take up to 1 MB. Dates appear once per UTC day. Times use whole seconds, including in older entries, while timing measurements retain their precision.
- Reports show selected settings and events for models, the microphone, cameras, audio playback, voice previews and errors. They distinguish saved echo protection preferences from the active call setting and actual microphone blocking, including differences between audio paths. Logs exclude API keys, conversation content, photos and recordings.
- Updated the Android and Apple privacy information to cover OpenAI, local diagnostics and voluntary reports. Updated links to privacy and data deletion information.

### Navigation and platform fixes

- Help and contact shows the installed version, build number, contributors and their roles. Updated translations and made What’s new easier to navigate by paragraph with TalkBack.
- Android now follows the Apple tab order: Home, Conversation history, Help and contact, Settings. Favorites and captured images remain on Home.
- Apple improvements in this series include clearer VoiceOver navigation, a distinct selection indicator, better fitting tab labels and renaming conversations after using Duplex. The app clears the conversation and search context when a call ends. On macOS, reopening the app restores its window.
- Windows now detects newer builds of the same version.
