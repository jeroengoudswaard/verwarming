# Verwarming (evohome_app)

Snelle Android-app voor Honeywell/Resideo Evohome, rechtstreeks op Total
Connect Comfort (niet officieel), zonder eigen server. Lees eerst `README.md`
(opbouw, vakantie, schema's, tokens) en `Plan snelle Evohome-app.md` (ontwerp).
Waar plan en code verschillen, geldt de code.

## Werkwijze

- Controle: `flutter analyze` en `flutter test` moeten schoon zijn
- Release-build: `flutter build apk --release`
- Publicatie: pagina en APK staan in `jeroengoudswaard.github.io`
  (map `verwarming/`, release `verwarming`)
- Versie staat in `pubspec.yaml`; uitbrengen gaat met een tag `vX.Y.Z` die
  daarbij past (`.github/workflows/release.yml`, zie `README.md`)
- Ondertekensleutel in `prive/` (niet in Git) en in de GitHub-secrets

## Keuzes om aan te houden

- `ChangeNotifier` + `ListenableBuilder`, handgeschreven `toJson`/`fromJson`;
  geen Riverpod of code-generatie
- Cache eerst, dan verversen; wijzigingen direct tonen en terugdraaien bij fout
- Wachtwoord nooit bewaren; tokens in de Android Keystore
- Vóór de eerste schemawijziging een kopie van alle schema's
- Onbekende `faultType` letterlijk tonen
- Beeldtaal gelijk aan Gym Tracker, accent oranje

## Nederlands en Engels (gebouwd in 1.1.0)

- **App-naam:** volgt de taal van Android, niet de keuze in de app. Standaard
  "Heating" (`res/values/strings.xml`), Nederlands "Verwarming" (`values-nl`)
- **Instelling:** `AppTaal { auto, engels, nederlands }` in `AppConfig` (sleutel
  `taal`), op Meer → Weergave. `auto`: eerste systeemtaal `nl` = Nederlands,
  anders Engels; een wijziging werkt direct door
- **Teksten:** alles in `AppStrings` (`lib/teksten.dart`) als `_t(nl, en)`; geen
  losse teksten in schermen. In een scherm `AppStrings.of(context)`, op de
  achtergrond `AppConfig.teksten` (instelling, anders taal van het platform,
  anders de laatst bekende: `taalToestel`)
- **Fouten:** services gooien een `EvohomeFout` met een `Fout`-code; de tekst
  staat in `AppStrings.fout`
- **Engels is `en_GB`:** datums als "10 January" en een week die op maandag begint
- **Ruimtenamen:** woordenlijst in beide richtingen met behoud van volgnummer
  (`AppStrings.ruimte`); een eigen naam per zone-ID gaat voor (Meer → Namen van
  zones, sleutel `zoneNamen`). Toon namen altijd via
  `EvohomeRepository.zoneNaam`. Nooit terugschrijven naar Evohome
- **Logboek:** bewaart naam en zone-ID; oude regels zonder ID blijven letterlijk
- `test/taal_test.dart` loopt alle schermen in het Engels na op Nederlandse
  woorden; voeg nieuwe schermen daar toe
