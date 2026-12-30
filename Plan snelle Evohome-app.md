# Plan: snelle Evohome-app

Dec 28, 2026 · @Jeroen

## Doel en scope

Een eigen Android-app die alles kan wat je dagelijks in de Evohome-app doet, direct opent en laat zien welke batterij je moet vervangen. Web volgt eventueel later.

| Functie | Versie |
| --- | --- |
| Temperatuur en gewenste temperatuur per zone | 1 |
| Batterij- en verbindingsmeldingen per zone | 1 |
| Direct openen met de laatst bekende stand | 1 |
| Zone tijdelijk of blijvend aanpassen, terug naar schema | 2 |
| Vakantie met datum en tijd waarop alles weer normaal wordt | 2 |
| Verwarming aan/uit (uit = antivorst, voor de zomer) | 2 |
| Terug naar normaal: alle zones volgen weer het schema | 2 |
| Overige systeemstanden (Eco, Vrije dag, Aangepast) | 2 |
| Melding op je telefoon bij een lege batterij | 3 |
| Schema’s bekijken en wijzigen | 4 |

Buiten scope: warm water (dat regelt deze Evohome niet) en een tabletindeling.

## API en batterijmeldingen

De app gebruikt de niet-officiële cloud-API van Total Connect Comfort, en die meldt een lege batterij per zone. De statusaanvraag geeft per zone een lijst `activeFaults` met een type en een begintijd (`since`).

| faultType | Betekenis | In de app |
| --- | --- | --- |
| `TempZoneActuatorLowBattery` | Batterij van een radiatorknop of aandrijving bijna leeg | Vervang batterij (knop) |
| `TempZoneSensorLowBattery` | Batterij van een kamersensor bijna leeg | Vervang batterij (sensor) |
| `TempZoneActuatorCommunicationLost` | Knop niet bereikbaar, mogelijk batterij helemaal leeg | Controleer knop en batterij |

- **Geen percentage.** De API geeft geen batterijniveau, alleen een waarschuwing.
- **Per zone, niet per knop.** Bij meerdere radiatorknoppen in één kamer moet je zelf zien welke het is.
- **Onbekende types tonen.** Laat een onbekend `faultType` letterlijk zien, want de lijst is niet compleet.

**Aanroepen** (host `https://tccna.resideo.com`, pad `/WebAPI/emea/api/v1/`):

| Doel | Aanroep |
| --- | --- |
| Token | `POST /Auth/OAuth/Token` (wachtwoord of refresh token) |
| Gebruiker | `GET userAccount` |
| Indeling van het huis | `GET location/installationInfo?userId={id}&includeTemperatureControlSystems=True` |
| Status en storingen | `GET location/{id}/status?includeTemperatureControlSystems=True` |
| Zone instellen | `PUT temperatureZone/{id}/heatSetpoint` |
| Systeemstand | `PUT temperatureControlSystem/{id}/mode` |
| Schema | `GET` en `PUT {type}/{id}/schedule` |

De tokenaanvraag gebruikt scope `EMEA-V1-Basic EMEA-V1-Anonymous` en een vaste applicatie-ID in de `Basic`-header. Neem die ID en de velden van elke `PUT` over uit [evohome-async](https://github.com/zxdavb/evohome-async).

**Systeemstanden achter de knoppen op Thuis:**

| In de app | `systemMode` | Bijzonderheden |
| --- | --- | --- |
| Normaal | `Auto` | Volgt het schema |
| Terug naar normaal, verwarming aan | `AutoWithReset` | Zet ook alle zones terug op het schema. Ontbreekt deze stand, gebruik dan `Auto` en zet elke zone apart op `FollowSchedule` |
| Vakantie | `Away` met `timeUntil` | Volgens evohome-async per hele dag, maximaal 99 dagen. De app stuurt een precieze tijd mee en bewaakt die ook zelf |
| Verwarming uit | `HeatingOff` (op sommige systemen `Off`) | Antivorst: zones gaan naar hun minimum, meestal rond 5 °C. Kent geen eindtijd |

- **Eerst opvragen wat kan.** Niet elk systeem kent alle standen; `allowedSystemModes` in de indeling van het huis geeft de lijst.
- **Temperaturen per halve graad.** De API rondt de gemeten temperatuur waarschijnlijk af op 0,5 °C.

## Snel opstarten

De app wacht bij het openen nooit op de server: je ziet meteen de laatst bekende stand, en die wordt daarna ververst.

![Diagram: Eerst de cache tonen, dan verversen (opstartvolgorde in 4 stappen)](images/chart-63ffdb73d0bb9da7.png)

+ 1\. Scherm uit de lokale cache (highlighted) · direct zichtbaar, met tijdstip van de stand
+ 2\. Bewaard token hergebruiken · alleen vernieuwen als het verlopen is
+ 3\. Eén statusaanvraag · indeling van het huis komt uit de cache
+ 4\. Scherm en cache bijwerken · mislukt het, dan blijft de oude stand staan
+ 1\. Scherm uit de lokale cache → 2. Bewaard token hergebruiken
+ 2\. Bewaard token hergebruiken → 3. Eén statusaanvraag
+ 3\. Eén statusaanvraag → 4. Scherm en cache bijwerken

- **Streefwaarde:** scherm binnen 1 seconde, verse gegevens zodra de server antwoordt. De server zelf kun je niet versnellen.
- **Indeling van het huis** (zones en namen) één keer ophalen en alleen verversen via Meer, of als een zone onbekend is.
- **Oude gegevens herkenbaar:** toon “Stand van 08:12” en een dunne voortgangsbalk, geen laadscherm.
- **Bedienen** mag direct: toon de nieuwe waarde meteen en draai hem terug als de aanvraag mislukt.
- **Spaarzaam aanvragen:** hooguit elke 5 minuten automatisch, plus omlaag trekken om te verversen.

## Schermen en beeldtaal (oranje)

De beeldtaal komt één op één uit de gym tracker, die al warm oranje op leisteengrijs gebruikt. Er zijn drie tabs in een onderbalk. De app is alleen voor de telefoon. Zie de [schermopzetjes](https://claude.ai/artifact/TaqATmfxj75VwBpwRVk88Y).

| Scherm | Beantwoordt | Inhoud |
| --- | --- | --- |
| Thuis | Is alles in orde, en hoe staat de verwarming? | Foutmeldingen, huidige status met aan/uit, Vakantie, Terug naar normaal, daaronder de lijst met zones |
| Vakantie (sheet) | Wanneer terug naar normaal? | Datum en tijd, met de keuze herhaald in een hele zin |
| Verwarming uit (sheet) | Weet je het zeker? | Uitleg over antivorst, Uitzetten, Annuleren |
| Systeemstand (sheet) | Welke stand? | Normaal, Eco, Vakantie, Vrije dag, Aangepast, Uit |
| Zonedetail (sheet) | Wat wil ik veranderen? | Grote −/+ knoppen, duur (tot volgend schemapunt, tot tijdstip, blijvend), terug naar schema |
| Status | Wat moet ik doen? | Te vervangen batterijen bovenaan met “sinds”, daarna verbindingsstoringen; leeg is “Alles in orde” |
| Meer | Instellingen | Schema’s, vervangen batterijen, indeling verversen, thema, meldingen, account, demo-modus |

Thuis is het startscherm en toont van boven naar beneden:

1. **Foutmeldingen:** één kaart met per zone wat er is, bijvoorbeeld “Slaapkamer: vervang batterij”. Zonder storingen staat er “Geen meldingen”.
2. **Huidige status:** Normaal, Vakantie (met eindtijd) of Uit, en welke zones van het schema afwijken. In dezelfde kaart zit de schakelaar Verwarming aan/uit.
3. **Vakantie:** opent de keuze van datum en tijd. Loopt de vakantie al, dan heet de knop “Tijd wijzigen”.
4. **Terug naar normaal:** stopt vakantie, uit en losse aanpassingen. De knop is oranje bij Vakantie en Uit, en uitgeschakeld als alles al normaal is.
5. **Zones:** een lijst met per zone de temperatuur, de gewenste temperatuur en een batterij-icoon.

Uitzetten vraagt om bevestiging, aanzetten niet. Aanzetten doet hetzelfde als Terug naar normaal.

| Kleur | Donker | Licht | Gebruik |
| --- | --- | --- | --- |
| Accent | `#FF8A3D` | `#EA6A14` | De ene hoofdactie, actieve tab, verwarmen aan |
| Achtergrond | `#0F1216` | `#F3F4F6` | Pagina |
| Kaart | `#1B2129` | `#FFFFFF` | Zonekaarten |
| Gevaar | `#FF6B6B` | `#DC2626` | Lege batterij, storing |
| Succes | `#4ADE80` | `#16A34A` | Alles in orde |

- Kopieer `theme/app_theme.dart` en `widgets/common/` (`CardContainer`, `SectieKop`, `LegeStaat`, `Tikbaar`, knoppen).
- Zelfde Roboto-lettertype, kaartradius 16, tekstschaal begrensd op 1,3.
- Waarschuwingen zijn rood met een icoon, niet oranje, zodat ze niet op een knop lijken.

## Architectuur

De opzet volgt de gym tracker: Flutter, `ChangeNotifier` met `ListenableBuilder`, handgeschreven `toJson`/`fromJson`, zonder Riverpod of code-generatie. De app praat rechtstreeks met Resideo, dus zonder eigen server of Firebase.

| Onderdeel | Taak |
| --- | --- |
| `services/evohome_client.dart` | Inloggen, token vernieuwen, aanroepen, foutafhandeling |
| `services/evohome_repository.dart` | Cache eerst, dan verversen; één bron voor alle schermen |
| `services/meldingen_service.dart` | Achtergrondcontrole en telefoonmelding |
| `models/models.dart` | Locatie, zone, storing, schema |
| `screens/` | Thuis, zonedetail, status, meer |

**Pakketten:** `http`, `shared_preferences` (cache en instellingen), `flutter_secure_storage` (tokens), `workmanager` en `flutter_local_notifications` (meldingen).

**Inloggen:** je vult je wachtwoord één keer in de app in. Bewaar daarna alleen het refresh token in de beveiligde opslag, en zet nooit inloggegevens in de repo.

**Meldingen:** controleer op de achtergrond ongeveer twee keer per dag. Android garandeert het tijdstip niet, en voor batterijen is dat geen probleem. Meld elke storing één keer.

## Bouwfasen

**Stand 30 december 2026:** fase 1 tot en met 4 zijn gebouwd en fase 0 is klaar: getest met een echt account en een echte Evohome, en alles werkt, ook de batterijmelding en het snelle openen. Ook de automatische release werkt, met een vaste ondertekensleutel. Versie 1.1.1 (Nederlands en Engels) staat op [de site](https://jeroengoudswaard.github.io/verwarming/).

Begin met een proef tegen de API, want daarvan hangt de rest af. Elke fase eindigt met schone `flutter analyze` en `flutter test`.

- [x] **Fase 0, proef:** inloggen in de app met je eigen account. Klaar als je je zones, `activeFaults` en `allowedSystemModes` ziet, en deze standen hebt getest:
  - [x] `Away` met een `timeUntil` midden op de dag: schakelt de regelaar op dat tijdstip terug, of pas om middernacht?
  - [x] `AutoWithReset`: staan daarna alle zones weer op het schema?
  - [x] `HeatingOff`: naar welke temperatuur gaan de zones?
- [x] **Fase 1, lezen:** project `evohome_app`, thema, client, cache, Thuis en Status, demo-modus. Klaar als de app binnen 1 seconde de stand toont.
- [x] **Fase 2, bedienen:** zonedetail, vakantie, verwarming aan/uit, terug naar normaal, overige systeemstanden. Klaar als een wijziging ook op de regelaar zichtbaar is.
- [x] **Fase 3, meldingen:** achtergrondcontrole, telefoonmelding, logboek van vervangen batterijen. Klaar als een testmelding binnenkomt.
- [x] **Fase 4, schema’s:** bekijken, dag kopiëren, wijzigen. Bewaar vóór de eerste wijziging een kopie van alle schema’s.
- [x] **Release:** `release.yml` van de gym tracker overgenomen. Een versie-tag pushen test, bouwt en publiceert de app op je eigen site, met een vaste ondertekensleutel.

Voor de tests: bewaar de JSON uit fase 0, zonder persoonlijke gegevens, als testbestand. Voeg daarin zelf een `LowBattery`-storing toe.

## Risico’s en open punten

Het grootste risico is dat de app afhangt van een dienst waar je geen afspraken mee hebt.

| Risico | Maatregel |
| --- | --- |
| Resideo wijzigt de API | Alle aanroepen in één client; `evohome-async` volgen |
| Storing of blokkade door te veel aanvragen | Cache tonen, rustig opnieuw proberen, steeds langer wachten |
| Melding blijft in de API staan na vervangen ([gemeld door een gebruiker](https://community.openhab.org/t/evohome-communication-error/126990)) | Knop “vervangen” die de melding dempt tot een nieuwe `since` |
| Vakantie stopt niet op het precieze tijdstip | De app onthoudt de tijd ook zelf en zet het systeem daarna terug als de regelaar dat niet doet (kan wat later gebeuren, en niet zonder internet) |
| Web loopt vast op CORS (verwachting) | Eerst Android; web pas na een test |

Open punten:

- [x] Regelt je Evohome ook warm water? Nee.
- [ ] Stopt de regelaar zelf op de precieze eindtijd van een vakantie, of doet de app dat? Vakantie werkt, maar dit is niet vastgelegd.
- [ ] Wil je later een webversie?

**Bronnen** (geraadpleegd 28 en 29 december 2026): [evohome-async, constanten](https://raw.githubusercontent.com/zxdavb/evohome-async/master/src/evohomeasync2/const.py), [evohome-async, inloggen](https://raw.githubusercontent.com/zxdavb/evohome-async/master/src/evohomeasync2/auth.py), [voorbeeld van `activeFaults`](https://github.com/home-assistant/core/issues/67822), [Home Assistant-integratie](https://www.home-assistant.io/integrations/evohome/) en de repo `gym_tracker_app`.
