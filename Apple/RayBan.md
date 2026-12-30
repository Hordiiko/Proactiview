# Ray-Ban Meta na iOS — konfiguracja wydania

Integracja jest opcjonalna. Nie wymaga zmian w konfiguracji modeli AI. Wymaga iOS 17.2 i pakietu Meta Wearables DAT 1.2.0. Debug ma inny identyfikator i nie przejmuje linku wydania. Bez konfiguracji Meta aplikacja korzysta z kamery telefonu.

## Przygotowanie Release / TestFlight

1. W Meta Wearables Developer Center sprawdź **Team → Verification**, identyfikator zespołu Apple, Bundle ID `pl.proactivelive.app`, uprawnienie do strumienia kamery oraz Universal Link `https://proactiview.github.io/meta/return`. Ustaw je przed utworzeniem wersji integracji. Nie wpisuj znaczników formatowania ani cudzysłowów do pola adresu.
2. W Apple Developer włącz **Associated Domains** dla identyfikatora aplikacji, odśwież profil dystrybucyjny i sprawdź, czy podpis aplikacji zawiera `applinks:proactiview.github.io`. Plik `https://proactiview.github.io/.well-known/apple-app-site-association` powinien wskazywać podpisaną aplikację oraz `/meta/return` i `/meta/return/*`. Nie zmieniaj identyfikatora widżetu ani skrótu `proactiview://start`.
3. Wygeneruj projekt przez `xcodegen generate` w katalogu `Apple`. Przed archiwizacją utwórz plik `Apple/Supporting/Meta.local.xcconfig` z dwiema liniami: `META_APP_ID = …` i `META_CLIENT_TOKEN = …`. Użyj wartości z konfiguracji iOS poza Developer Mode. Plik jest ignorowany przez Git. Nie używaj App Secret ani kluczy użytkownika. Wartości klienta trafią do wynikowego Info.plist, więc nie są tajne dla posiadacza aplikacji.
4. W automatyzacji wydania dostarcz plik tylko w zaufanym kroku archiwizacji iOS, np. z sekretów repozytorium przekazanych jako zmienne środowiskowe o tych samych nazwach. Przykład dla powłoki Bash uruchomionej w `Apple` przed `xcodebuild archive`:

```bash
set +x
umask 077
: "${META_APP_ID:?Brak identyfikatora aplikacji Meta}"
: "${META_CLIENT_TOKEN:?Brak tokena klienta Meta}"
config=Supporting/Meta.local.xcconfig
test ! -e "$config" || exit 1
trap 'rm -f -- "$config"' EXIT
printf 'META_APP_ID = %s\nMETA_CLIENT_TOKEN = %s\n' "$META_APP_ID" "$META_CLIENT_TOKEN" > "$config"
```

Samo dodanie sekretów w GitHubie nie przekazuje ich do kroku kompilacji. Nie udostępniaj ich zadaniom PR. Na trwałym runnerze usuń plik również po anulowaniu zadania. Sprawdź obecność wartości w `MWDAT` archiwum bez wypisywania tokena do logów. Podpisz i udostępnij kompilację Release przez TestFlight.

## Próba na urządzeniu

Przypisz wersję integracji do prywatnego kanału Beta w Meta i zaproś adres konta Meta testera. Zaproszenia do TestFlight i Meta są niezależne. Tester przyjmuje oba, paruje okulary z Meta AI, wyłącza Developer Mode w Meta AI i instaluje wydanie z TestFlight. W ustawieniach aplikacji wybiera okulary, łączy się i udziela zgody na kamerę. Sprawdź powrót z Meta AI, VoiceOver, aktualizowanie obrazu, przełączenie na telefon po utracie transmisji oraz wyłączenie kamery, rozłączenie i ponowne połączenie. Nie traktuj otwarcia strony WWW jako potwierdzenia połączenia.

Dostęp publiczny wymaga osobnego zatwierdzenia i przypisania wersji do Production. Przed publikacją zweryfikuj deklaracje prywatności dotyczące obrazu, Bluetooth i SDK oraz warunki Meta.

[Integracja iOS](https://wearables.developer.meta.com/docs/develop/dat/build-integration-ios/) · [Kanały Beta](https://wearables.developer.meta.com/docs/develop/dat/set-up-release-channels/) · [Publikacja](https://wearables.developer.meta.com/docs/develop/dat/submit-and-publish/)
