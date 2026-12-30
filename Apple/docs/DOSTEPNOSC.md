# Kontrakt dostępności Proactiview dla Apple

## Zasady

1. Każdy ekran ma jeden zwięzły tytuł nawigacyjny. Nagłówki służą wyłącznie do rzeczywistych sekcji.
2. Pola mają jawne etykiety dostępności. Placeholder nie jest nazwą pola.
3. Elementy interaktywne mają co najmniej 44×44 pkt i działają z VoiceOver, Voice Control oraz klawiaturą.
4. Wartość i stan kontrolki są oddzielone od jej nazwy, na przykład „Kamera, włączona”.
5. Zmiany połączenia są ogłaszane raz. Częściowe fragmenty transkrypcji nie przejmują fokusu i nie zalewają kolejki mowy.
6. Kompletna wiadomość transkryptu jest jednym elementem dostępności z nadawcą jako nazwą i treścią jako wartością.
7. Po zamknięciu arkusza fokus wraca do kontrolki, która go otworzyła. Po błędzie trafia do komunikatu błędu lub pierwszego pola wymagającego poprawy.
8. Kolor, dźwięk i animacja nigdy nie są jedynym nośnikiem informacji. Aplikacja respektuje Dynamic Type, większy kontrast i ograniczenie ruchu.
9. Kamera, mikrofon, latarka i udostępnianie ekranu mają niezależne, jednoznaczne stany oraz natychmiastowe potwierdzenie zmiany.
10. Destrukcyjne czynności mają nazwany cel i potwierdzenie, na przykład „Usuń rozmowę Próba”.

## Rozmowa i pomoc w wersji 5.3.4

- Na iPhonie i iPadzie otwórz „Skróty i widżet” z „Ustawień” i z „Pomocy i kontaktu”. Przejdź po wierszach pojedynczymi gestami VoiceOver. Oczekuj nazw skrótów 1 i 2 oraz przypisanych funkcji, domyślnie „Zrób zdjęcie” i „Zakończ rozmowę”. Po zmianie przypisania sprawdź nową wartość. Treść przygotowanej wiadomości nie powinna pojawić się w instrukcji.
- Wybierz „Otwórz Skróty”. W systemowych Skrótach na stronie Proactiview są „Rozpocznij rozmowę”, „Skrót 1” i „Skrót 2”. Aby dodać jeden do własnej listy, stuknij dwukrotnie i przytrzymaj po drugim stuknięciu. Wybierz „Nowy skrót”. Sprawdź, czy czynność już jest w edytorze. Wróć i sprawdź zapisaną nazwę. Jeśli tej opcji nie ma, utwórz skrót ręcznie z poziomu „Wszystkie skróty”, wyszukując Proactiview.
- Na iPhonie w ustawieniach systemowych otwórz „Dostępność”, „Dotyk” i „Stuknięcie w tył”. Wybierz dwukrotne albo trzykrotne stuknięcie, wskaż zapisany skrót i wróć. Po próbie przywróć poprzednie przypisanie. iPad pomija instrukcję tego gestu. Widżet Proactiview rozpoczyna rozmowę bez tworzenia własnego skrótu.
- Sprawdź, czy „Pokaż transkrypcję na żywo” poprzedza „Więcej opcji sterowania rozmową”. W obu osobnych edytorach wybierz „Dodaj polecenie”. Przy ustawieniach domyślnych można dodać mikrofon, kamerę, zmianę aparatu, transkrypcję i zakończenie rozmowy. Podstawowe kontrolki pozostają na ekranie rozmowy.
- Podczas dłuższej odpowiedzi potrząśnij iPhonem. Mikrofon i obraz mają się wyłączyć, a włączona latarka zgasnąć. Po dokończeniu odpowiedzi odczekaj pięć sekund. Potrząśnij ponownie, sprawdź powrót poprzedniego stanu i zadaj kolejne pytanie. Powtórz z wyłączoną latarką.

- Domyślnie po rozpoczęciu rozmowy dolny pasek znika. Po zakończeniu rozmowy sprawdź w „Ustawieniach” sekcję „Sterowanie rozmową”. Włącz przełącznik „Pokazuj zakładki podczas rozmowy”. VoiceOver powinien odczytać nazwę i stan przełącznika jeden raz.
- Podczas rozmowy wyłącz tę opcję w ustawieniach. Na ekranie ustawień nadal powinna być dostępna zakładka „Strona główna”. Po jej wybraniu powinna wrócić ta sama rozmowa bez paska. Po rozłączeniu włącz opcję na czas kolejnych prób.
- Zmień głos, dostęp do wyszukiwania lub instrukcję aktywnego modelu. Po powrocie aplikacja ponownie łączy się z tym samym modelem i przekazuje mu dostępną część transkrypcji. Sprawdź również tryb bez zapisu. Sama zmiana kolejności modeli, ustawień niezależnego dostawcy albo cofnięcie zmiany przed powrotem nie powinny powodować ponownego łączenia. Przy wspólnych ustawieniach Duplex korzysta z konfiguracji Gemini.
- Jeżeli trwa rozmowa kontynuowana z historii, sprawdź, czy nadal można ją czytać, ale nie można usunąć jej ani osobno, ani w grupie.
- Na ekranie głównym ustaw fokus VoiceOver na „Rozpocznij rozmowę”. Wybierz czynność „Rozpocznij rozmowę bez zapisywania”. Bez VoiceOver tę samą opcję znajdziesz po przytrzymaniu przycisku lub w menu kontekstowym na Macu. Zwykła aktywacja nadal uruchamia rozmowę z historią.
- Po zestawieniu połączenia pierwsza informacja brzmi „Rozmawiasz z X.”. Przy zmianie modelu sprawdź nazwę po ponownym połączeniu. Tryb bez zapisu obowiązuje do końca rozmowy. Jej treść ma zniknąć po rozłączeniu, również po zmianie modelu. Następna zwykła rozmowa ma pojawić się w historii.
- W czasie rozmowy rozwiń „Więcej opcji sterowania rozmową” i włącz transkrypcję. Wybierz na dole „Ustawienia”, zmień „Dodatkową ochronę przed echem” i otwórz „Konfigurację modeli i kluczy API”. Z tego poziomu przejdź prosto do „Historii rozmów”. VoiceOver powinien odczytać wybraną zakładkę i jej ekran, bez kontrolek rozmowy.
- Otwórz poprzednią rozmowę i odczytaj jej treść. Dopóki trwa połączenie, „Kontynuuj rozmowę” nie powinno być dostępne ani pod transkrypcją, ani w czynnościach wiersza. Przejdź do „Pomoc i kontakt”, a potem wybierz „Strona główna”. Sprawdź, czy widać tę samą rozmowę, rozwinięte opcje, transkrypcję i zmieniony stan ochrony przed echem. Przywróć ustawienie. Nie powinno być kolejnego sygnału połączenia.
- Po wyjściu ze strony głównej ma zabrzmieć jeden sygnał pauzy. Aplikacja przerywa odtwarzanie odpowiedzi, wstrzymuje wysyłanie dźwięku i obrazu oraz wyłącza latarkę. Przejście między historią, pomocą i ustawieniami nie powinno wznowić rozmowy. Po powrocie na „Stronę główną” oczekuj jednego sygnału wznowienia. Wyciszony mikrofon i wyłączona kamera mają pozostać wyłączone. Sprawdź również powrót przy włączonej kamerze, latarce i osobno przy udostępnianiu ekranu. System może ponownie poprosić o zgodę na nagrywanie ekranu.
- Na iPhonie lub iPadzie włącz gest potrząśnięcia. Przejdź do wyboru głosu aktywnego modelu. Wybierz inny głos i potrząśnij urządzeniem podczas odtwarzania próbki. Próbka powinna się zatrzymać, rozmowa wznowić z nowym głosem, a fokus pozostać na wybranym wierszu. Potrząśnij ponownie, wybierz kolejny głos i powtórz próbę.
- Sprawdź czynności VoiceOver na wierszu głosu i zakładce „Strona główna” podczas przeglądania historii, pomocy i ustawień. Dostępna powinna być jedna czynność zależna od stanu rozmowy, „Wznów rozmowę” albo „Wstrzymaj rozmowę”. Wykonanie jej nie powinno zmieniać ekranu. Gdy wcześniej udostępniano ekran, obraz innych zakładek pozostaje ukryty aż do powrotu na stronę główną.
- Wstrzymaj rozmowę ręcznie przed przejściem do historii. Sam powrót na stronę główną ma zachować pauzę. Powtórz próbę, tym razem wznawiając rozmowę gestem bez wychodzenia z historii. Przychodzące połączenie telefoniczne lub przerwa systemowa ma zablokować wznowienie. Po zakończeniu telefonu sprawdź, czy nie została cofnięta wcześniejsza ręczna pauza.
- Na Gemini 4 Live i Gemini Live Duplex 1 poproś po polsku o sprawdzenie w Google aktualnych godzin otwarcia muzeum. Zmień ustawienie wyszukiwania, wznów rozmowę i powtórz próbę. Sprawdź ustawienia wspólne i osobne. Przy wyłączonym wyszukiwaniu model nie powinien otrzymać narzędzia. Podczas dłuższej odpowiedzi Duplexa przerwij mu nowym pytaniem. Sprawdź osobno głośnik i słuchawki.
- W wersji skonfigurowanej do obsługi okularów w ustawieniach powinien być jeden przycisk „Konfiguracja połączenia z okularami Meta”. Sprawdź instrukcję, stan, połączenie, uprawnienia i podpowiedź. Po wyjściu sprawdź powrót fokusu na przycisk konfiguracji.
- Na Macu sprawdź skróty rozmowy. Podczas automatycznej pauzy skrót mikrofonu lub kamery nie może uruchomić przekazywania danych. Nadal można zakończyć rozmowę. Po rozłączeniu „Kontynuuj rozmowę” powinno znów działać. Uruchom je i sprawdź, czy wybrana jest „Strona główna”.
- W czasie pauzy zakładka „Strona główna” ma ikonę pauzy i wartość „Rozmowa wstrzymana”. Sprawdź, czy VoiceOver odczytuje tę wartość wraz z nazwą zakładki i pojedynczą rolą przycisku. Po wznowieniu wartość powinna zniknąć.
- W dzienniku technicznym zwykłej zmiany zakładki szukaj pary `tabPause` i `tabResume`. Połączenie z dostawcą pozostaje otwarte. Pauza ogranicza przekazywanie danych i nie gwarantuje zerowego kosztu ani zachowania sesji po przekroczeniu limitu czasu dostawcy.
- Test `testZakladkiPodczasRozmowy` sprawdza nawigację na symulatorze w konfiguracji Debug. Używa przykładowego wpisu historii i symuluje połączenie lokalnie. Jakość dźwięku, ciągłość połączenia z modelem i odsłuch VoiceOver wymagają osobnej próby.
- Na iPhonie i iPadzie włącz kamerę. Jeden przełącznik wskazuje następny aparat. Po użyciu etykieta „Przełącz na aparat przedni” powinna zmienić się na „Przełącz na aparat tylny”. Rola ma wynikać z systemowego przełącznika.
- W zakładce „Pomoc i kontakt” znajdź jeden przycisk „Zgłoś problem”. Na iPhonie i iPadzie fokus powinien trafić do pustego pola „Opis problemu”. Przy pustym opisie i po wpisaniu samych spacji przejście do poczty powinno być niedostępne. Wpisz dwa wiersze. Wskazówka „Opisz, co się stało i kiedy” nie powinna stać się częścią wiadomości.
- Po polu opisu sprawdź kolejno „Dołącz logi techniczne”, „Przejdź do poczty” i „Anuluj”. Przełącznik ma wystąpić raz, z rolą i stanem nadanymi przez system. W nowym formularzu jest włączony. Wyłącz go. Sprawdź, czy wskazówka przy przejściu do poczty nie zapowiada dołączenia logów, a w treści jest sam opis i nie ma załącznika, także przy długim opisie.
- Z włączoną opcją „Dołącz logi techniczne” wybierz „Przejdź do poczty”. Sprawdź adresata, temat i opis nad wpisami technicznymi w domyślnej aplikacji pocztowej. Przy obszernym raporcie wybierz pocztę w arkuszu udostępniania i sprawdź załącznik TXT. Gdy klient nie uzupełni odbiorcy, adres jest dostępny w zakładce „Pomoc i kontakt” przy danych opiekuna wersji Apple. Na Macu przycisk od razu otwiera okno wiadomości z załącznikiem TXT.
- W raporcie z logami sprawdź podsumowanie ustawień, w tym stan dodatkowej ochrony przed echem. Data pojawia się raz na każdą dobę UTC. Przy każdym zdarzeniu sprawdź godzinę w formacie HH:mm:ss. Zdarzenia z tej samej sekundy powinny zachować kolejność. Po wyłączeniu logów na iPhonie lub iPadzie wiadomość powinna zawierać tylko wpisany opis, bez podsumowania ustawień.
- Jeżeli system nie otworzy programu pocztowego, zamknij komunikat błędu i sprawdź, czy wybór logów i opis zostały zachowane. Dopisz tekst w tym samym polu. „Anuluj” zamyka formularz i usuwa jego treść. Po powrocie fokus powinien trafić na „Zgłoś problem”. O wysłaniu wiadomości decydujesz w programie pocztowym.

## Wzorce zaczerpnięte z projektów użytkownika

- ListenSDR: jawne etykiety pól, cele 44 pkt, wartości kontrolek i ręczny przebieg VoiceOver po zmianie struktury.
- NaviLive: semantyczne łączenie statusów, nazwane czynności dostępności i kontrolowane ogłoszenia.
- AccessibleGram: stabilizacja fokusu, kolejka ogłoszeń oraz unikanie konfliktu własnej mowy aplikacji z VoiceOver.

## Minimalna macierz odbioru

- iPhone: VoiceOver, Dynamic Type 200%, orientacja pionowa i pozioma, słuchawki Bluetooth, przerwanie rozmowy telefonicznej;
- iPad: Split View i klawiatura sprzętowa;
- Mac: VoiceOver, pełny dostęp z klawiatury, zmiana źródła audio, odmowa TCC dla mikrofonu, kamery i nagrywania ekranu;
- obie platformy: brak sieci, utrata WebSocketu, limit API, przerwanie odpowiedzi wybranego modelu i wznowienie sesji.
