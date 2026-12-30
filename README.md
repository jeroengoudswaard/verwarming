# Verwarming (evohome_app)

Snelle Android-app voor Honeywell/Resideo Evohome: opent met de laatst bekende
stand, toont lege batterijen per zone en bedient vakantie, aan/uit, zones en
schema's. Praat rechtstreeks met Total Connect Comfort, zonder eigen server.
Het ontwerp staat in [Plan snelle Evohome-app.md](Plan%20snelle%20Evohome-app.md).

## Bouwen en testen

    flutter analyze
    flutter test
    flutter build apk --release   # build/app/outputs/flutter-apk/app-release.apk

Met `android/key.properties` tekent de build met de vaste sleutel, anders met
de debug-sleutel van de computer. Sleutel en wachtwoord staan in `prive/`, dat
niet in Git zit. Raak de sleutel niet kwijt: zonder kan de app niet meer worden
bijgewerkt.

## Uitbrengen

Verhoog `version:` in `pubspec.yaml` (ook het getal na de `+`), commit en push
een tag met hetzelfde nummer, bijvoorbeeld `v1.1.1`. De workflow
`.github/workflows/release.yml` test, bouwt en zet de APK op de site. Handmatig
starten op het tabblad Actions is een proef zonder publicatie.

## Opbouw

| Bestand | Taak |
| --- | --- |
| `lib/services/evohome_client.dart` | Inloggen, tokens en alle aanroepen naar Resideo |
| `lib/services/evohome_repository.dart` | Cache eerst, dan verversen; wijzigingen direct tonen en terugdraaien bij een fout |
| `lib/services/meldingen_service.dart` | Achtergrondcontrole en telefoonmeldingen |
| `lib/services/demo_api.dart` | Voorbeeldhuis voor de demo-modus en de tests |
| `lib/teksten.dart` | Alle teksten, Nederlands en Engels |
| `lib/screens/` | Thuis, Status, Meer, inloggen, sheets en schema's |

## Goed om te weten

- **Einde vakantie.** De regelaar rekent bij `Away` waarschijnlijk in hele
  dagen. De app stuurt de precieze tijd mee en onthoudt die ook zelf. Staat het
  systeem daarna nog op vakantie, dan zet de app het terug: bij openen, of met
  een achtergrondtaak vlak na de gekozen tijd (telefoon aan en internet nodig).
- **Vlammetje.** De API meldt niet of de ketel brandt. Een vlam betekent dat
  een zone kouder is dan gewenst.
- **Schema's.** Vóór de eerste wijziging bewaart de app een kopie van alle
  schema's. Terugzetten kan per zone via het menu in het schemascherm.
- **Tokens** staan versleuteld in de Android Keystore; het wachtwoord wordt
  nergens bewaard.
