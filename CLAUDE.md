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
- Versie staat in `pubspec.yaml`

## Keuzes om aan te houden

- `ChangeNotifier` + `ListenableBuilder`, handgeschreven `toJson`/`fromJson`;
  geen Riverpod of code-generatie
- Cache eerst, dan verversen; wijzigingen direct tonen en terugdraaien bij fout
- Wachtwoord nooit bewaren; tokens in de Android Keystore
- Vóór de eerste schemawijziging een kopie van alle schema's
- Onbekende `faultType` letterlijk tonen
- Beeldtaal gelijk aan Gym Tracker, accent oranje

## Te bouwen: Nederlands en Engels

Nu is de app alleen Nederlands.

### Instelling

- `AppTaal { auto, engels, nederlands }` in `AppConfig`, bewaard via `Opslag`
  (sleutel `taal`), standaard `auto`
- Menu op Meer → Weergave: `Auto` / `English` / `Nederlands`, in dezelfde stijl
  als de themakeuze
- `auto` volgt de systeemtaal: `nl` = Nederlands, anders Engels. Een wijziging
  van de systeemtaal werkt direct door

### Teksten

- `lib/app.dart` zet nu vast `Locale('nl')`: laat `locale` en
  `supportedLocales` de instelling volgen (`nl` en `en`)
- `lib/teksten.dart` krijgt beide talen; verplaats ook de losse teksten uit
  `screens/`, `widgets/`, `main_nav.dart` en de foutmeldingen uit `services/`
  daarheen. Geen nieuwe pakketten nodig
- Ook datums, dag- en maandnamen en het decimaalteken (NL `20,5°`, EN `20.5°`)
- Ook telefoonmeldingen: de achtergrondtaak heeft geen `BuildContext`, dus lees
  daar de instelling uit `Opslag` en bij `auto` de taal van het platform

### Namen van ruimtes

- Woordenlijst voor gangbare namen, in beide richtingen, niet
  hoofdlettergevoelig en met behoud van volgnummer (Slaapkamer 2 = Bedroom 2):
  Woonkamer/Living room, Slaapkamer/Bedroom, Keuken/Kitchen,
  Badkamer/Bathroom, Werkkamer/Study, Hal/Hall, Zolder/Attic
- Per zone-ID een eigen NL- en EN-naam in te vullen; die gaat voor
- Onbekende namen ongewijzigd. Vertalen alleen bij weergave
  (`EvohomeRepository.zoneNaam` en de schermen die `ZoneInfo.naam` gebruiken)
- Nooit namen terugschrijven naar Evohome, geen online vertaaldienst
- Het logboek bewaart de zonenaam als tekst; bewaar daar voortaan ook het
  zone-ID bij, en laat oude regels staan zoals ze zijn

### Klaar als

- Tests dekken `auto` (nl en andere taal), de ruimtevertaling en de Engelse
  storingsteksten; bestaande tests blijven slagen
- De FAQ "Is the app available in English?" op de site is bijgewerkt
