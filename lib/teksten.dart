import 'package:flutter/widgets.dart';

import 'models/models.dart';
import 'services/evohome_api.dart';

/// Keuze in Meer. [auto] volgt de telefoon.
enum AppTaal { auto, engels, nederlands }

/// Alle teksten van de app, NL en EN. `_t(nl, en)` houdt beide talen naast
/// elkaar, zodat een ontbrekende vertaling niet kan.
class AppStrings {
  final bool nl;
  const AppStrings({required this.nl});

  static const locales = [Locale('en', 'GB'), Locale('nl')];

  /// Nederlands (ook nl-BE) geeft Nederlands, al het andere Engels. Alleen de
  /// eerste voorkeurstaal van de telefoon telt.
  static Locale kiesLocale(List<Locale>? voorkeur) =>
      voorkeur != null &&
              voorkeur.isNotEmpty &&
              voorkeur.first.languageCode == 'nl'
          ? locales[1]
          : locales[0];

  /// Teksten in de taal van het scherm; het scherm bouwt opnieuw als die wijzigt.
  static AppStrings of(BuildContext context) =>
      AppStrings(nl: Localizations.localeOf(context).languageCode == 'nl');

  String _t(String nl, String en) => this.nl ? nl : en;

  // ─── TIJD EN TEMPERATUUR ─────────────────────────────────

  static const _dagenNl = [
    'maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag', 'zondag',
  ];
  static const _dagenEn = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];
  static const _maandenNl = [
    'januari', 'februari', 'maart', 'april', 'mei', 'juni', 'juli', 'augustus',
    'september', 'oktober', 'november', 'december',
  ];
  static const _maandenEn = [
    'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August',
    'September', 'October', 'November', 'December',
  ];

  /// [index] 0 = maandag.
  String dagNaam(int index) => (nl ? _dagenNl : _dagenEn)[index];
  String dagKort(int index) => dagNaam(index).substring(0, 2);

  /// "zondag 10 januari", met jaartal als dat niet [nu] is.
  String datumTekst(DateTime t, DateTime nu) =>
      '${dagNaam(t.weekday - 1)} ${t.day} ${(nl ? _maandenNl : _maandenEn)[t.month - 1]}'
      '${t.year == nu.year ? '' : ' ${t.year}'}';

  static int _dagenVerschil(DateTime a, DateTime b) =>
      DateTime.utc(a.year, a.month, a.day)
          .difference(DateTime.utc(b.year, b.month, b.day))
          .inDays;

  /// "22:30", "morgen 07:00", "gisteren 22:47" of "zondag 10 januari, 16:00".
  String momentTekst(DateTime t, DateTime nu) => switch (_dagenVerschil(t, nu)) {
        0 => tijdTekst(t),
        1 => '${_t('morgen', 'tomorrow')} ${tijdTekst(t)}',
        -1 => '${_t('gisteren', 'yesterday')} ${tijdTekst(t)}',
        _ => '${datumTekst(t, nu)}, ${tijdTekst(t)}',
      };

  String graden(double g) {
    final s = g.toStringAsFixed(1);
    return '${nl ? s.replaceAll('.', ',') : s}°';
  }

  // ─── ALGEMEEN ────────────────────────────────────────────

  String get annuleren => _t('Annuleren', 'Cancel');
  String get opnieuw => _t('Opnieuw', 'Try again');
  String get tabThuis => _t('Thuis', 'Home');
  String get tabStatus => 'Status';
  String get tabMeer => _t('Meer', 'More');
  String get nietGelukt => _t('Niet gelukt.', 'That did not work.');
  String standVan(String moment) => _t('stand van $moment', 'updated $moment');
  String get gegevensOphalen => _t('gegevens ophalen', 'loading');
  String get wordtVerverst => _t('wordt ververst', 'refreshing');
  String get lager => _t('Halve graad lager', 'Half a degree lower');
  String get hoger => _t('Halve graad hoger', 'Half a degree higher');

  // ─── ZONES ───────────────────────────────────────────────

  static const _ruimtes = [
    ('Woonkamer', 'Living room'),
    ('Slaapkamer', 'Bedroom'),
    ('Keuken', 'Kitchen'),
    ('Badkamer', 'Bathroom'),
    ('Werkkamer', 'Study'),
    ('Hal', 'Hall'),
    ('Zolder', 'Attic'),
  ];

  /// Vertaalt een gangbare ruimte, met behoud van het volgnummer
  /// ("Slaapkamer 2" = "Bedroom 2"). Andere namen blijven zoals ze zijn.
  String ruimte(String naam) {
    final m = RegExp(r'^(.*?)(\s*\d+)?$').firstMatch(naam.trim());
    final basis = m?[1]!.toLowerCase();
    for (final (a, b) in _ruimtes) {
      if (basis == (nl ? b : a).toLowerCase()) return '${nl ? a : b}${m![2] ?? ''}';
    }
    return naam;
  }

  /// Zonenaam om te tonen: eerst de [eigen] naam in deze taal, anders de naam
  /// uit Evohome, zo mogelijk vertaald. Zonder [naam] gaat het om het systeem.
  String zone(String? naam, {ZoneNamen? eigen}) {
    final e = nl ? eigen?.nl : eigen?.en;
    if (e != null && e.isNotEmpty) return e;
    return naam == null || naam.isEmpty ? _t('Systeem', 'System') : ruimte(naam);
  }

  /// Regel onder de zonenaam.
  String zoneRegel(ZoneStatus z, HuisStand stand, Schema? schema, DateTime nu) {
    if (stand == HuisStand.uit) return _t('antivorst', 'frost protection');
    if (stand == HuisStand.vakantie) return _t('vakantie', 'holiday');
    switch (z.stand) {
      case ZoneStand.tijdelijk:
        if (z.tot == null) return _t('tijdelijk aangepast', 'changed temporarily');
        final tot = momentTekst(z.tot!, nu);
        return _t('aangepast tot $tot', 'changed until $tot');
      case ZoneStand.blijvend:
        return _t('blijvend aangepast', 'changed permanently');
      case ZoneStand.schema:
        final v = stand == HuisStand.normaal ? schema?.volgende(nu) : null;
        if (v == null) return _t('volgt het schema', 'follows the schedule');
        final tot = momentTekst(v.moment, nu);
        return _t('tot $tot', 'until $tot');
    }
  }

  // ─── STANDEN ─────────────────────────────────────────────

  String standNaam(HuisStand s) => switch (s) {
        HuisStand.normaal => _t('Normaal', 'Normal'),
        HuisStand.eco => 'Eco',
        HuisStand.vakantie => vakantie,
        HuisStand.vrijeDag => _t('Vrije dag', 'Day off'),
        HuisStand.aangepast => _t('Aangepast', 'Custom'),
        HuisStand.uit => uit,
        HuisStand.onbekend => _t('Onbekende stand', 'Unknown mode'),
      };

  String standUitleg(HuisStand s) => switch (s) {
        HuisStand.normaal => _t('Volgt het schema', 'Follows the schedule'),
        HuisStand.eco => _t('Alle zones iets lager', 'All zones slightly lower'),
        HuisStand.vakantie => _t('Lage temperatuur tot een datum en tijd',
            'Low temperature until a date and time'),
        HuisStand.vrijeDag => _t(
            'Volgt het schema van een vrije dag', 'Follows the schedule of a day off'),
        HuisStand.aangepast =>
          _t('Je eigen afwijkende schema', 'Your own alternative schedule'),
        HuisStand.uit => _t('Alleen antivorst, handig in de zomer',
            'Frost protection only, useful in summer'),
        HuisStand.onbekend => _t('Kijk op de regelaar', 'Check the controller'),
      };

  /// Tweede regel van de statuskaart op Thuis.
  String statusRegel(HuisStatus s, String Function(String id) naam, DateTime nu,
      {DateTime? einde}) {
    switch (s.stand) {
      case HuisStand.normaal:
        final af = [for (final z in s.afwijkend) naam(z.id)];
        return switch (af.length) {
          0 => _t('Alle zones volgen het schema', 'All zones follow the schedule'),
          1 => _t('Volgt het schema, ${af[0]} wijkt af',
              'Follows the schedule, except ${af[0]}'),
          2 => _t('Volgt het schema, ${af[0]} en ${af[1]} wijken af',
              'Follows the schedule, except ${af[0]} and ${af[1]}'),
          final n => _t('Volgt het schema, $n zones wijken af',
              'Follows the schedule, except $n zones'),
        };
      case HuisStand.uit:
        return _t('Alleen antivorst, het schema staat stil',
            'Frost protection only, the schedule is paused');
      default:
        final tot = einde ?? s.tot;
        if (tot == null) {
          return _t('Tot je het zelf wijzigt', 'Until you change it');
        }
        final m = momentTekst(tot, nu);
        return _t('Tot $m', 'Until $m');
    }
  }

  // ─── STORINGEN ───────────────────────────────────────────

  /// Korte tekst op Thuis en in de telefoonmelding.
  String storingKort(Storing s) => s.isBatterij
      ? _t('vervang batterij', 'replace battery')
      : s.isVerbinding
          ? _t('geen verbinding', 'no connection')
          : _t('storing', 'fault');

  /// Label bij een zone.
  String storingPil(Storing s) => s.isBatterij
      ? _t('Batterij', 'Battery')
      : s.isVerbinding
          ? geenVerbinding
          : _t('Storing', 'Fault');

  /// Volledige tekst op Status. Een type dat we niet kennen staat er letterlijk.
  String storingLang(Storing s) => switch (s.type) {
        'TempZoneActuatorLowBattery' => _t('Radiatorknop: batterij bijna leeg',
            'Radiator valve: battery almost empty'),
        'TempZoneSensorLowBattery' => _t('Kamersensor: batterij bijna leeg',
            'Room sensor: battery almost empty'),
        'TempZoneActuatorCommunicationLost' => _t(
            'Radiatorknop niet bereikbaar. Controleer de knop en de batterij.',
            'Radiator valve unreachable. Check the valve and its battery.'),
        'TempZoneSensorCommunicationLost' => _t(
            'Kamersensor niet bereikbaar. Controleer de sensor en de batterij.',
            'Room sensor unreachable. Check the sensor and its battery.'),
        'GatewayCommunicationLost' => _t(
            'De regelaar heeft geen verbinding met internet.',
            'The controller is not connected to the internet.'),
        'BoilerCommunicationLost' => _t('Geen verbinding met de ketelmodule.',
            'No connection to the boiler module.'),
        'BoilerServiceRequired' =>
          _t('De ketel vraagt om onderhoud.', 'The boiler needs servicing.'),
        'BoilerInternalFault' =>
          _t('De ketel meldt een storing.', 'The boiler reports a fault.'),
        'ChValveCommunicationLost' => _t('Geen verbinding met de cv-klep.',
            'No connection to the heating valve.'),
        _ => s.type,
      };

  // ─── FOUTEN ──────────────────────────────────────────────

  String fout(EvohomeFout e) => switch (e.fout) {
        Fout.teVaakInloggen => _t(
            'Te vaak geprobeerd in te loggen. Wacht een kwartier en probeer het opnieuw.',
            'Too many login attempts. Wait fifteen minutes and try again.'),
        Fout.onjuisteInlog => _t('E-mailadres of wachtwoord klopt niet.',
            'Email address or password is incorrect.'),
        Fout.uitgelogd => _t('Je bent uitgelogd. Log opnieuw in.',
            'You are logged out. Log in again.'),
        Fout.geenReactie =>
          _t('Resideo reageert niet.', 'Resideo is not responding.'),
        Fout.geenVerbinding => _t('Geen verbinding.', 'No connection.'),
        Fout.teDruk => _t(
            'Resideo krijgt te veel aanvragen. Wacht even en probeer het opnieuw.',
            'Resideo is getting too many requests. Wait a moment and try again.'),
        Fout.serverfout => _t('Resideo geeft een fout (${e.status}).',
            'Resideo returned an error (${e.status}).'),
        Fout.onverwacht => _t('Onverwacht antwoord van Resideo.',
            'Unexpected response from Resideo.'),
        Fout.nietUitgevoerd => _t('De regelaar heeft de wijziging niet uitgevoerd.',
            'The controller did not apply the change.'),
        Fout.geenEvohome => _t('Geen Evohome gevonden bij dit account.',
            'No Evohome found for this account.'),
        Fout.regelaarWeg => _t(
            'Regelaar niet gevonden. Ververs de indeling via Meer.',
            'Controller not found. Refresh the layout under More.'),
        Fout.standOnbekend => _t('Je Evohome kent deze stand niet.',
            'Your Evohome does not support this mode.'),
      };

  // ─── INLOGGEN ────────────────────────────────────────────

  String get inloggen => _t('Inloggen', 'Log in');
  String get inlogTitel => _t('Inloggen bij je Evohome', 'Log in to your Evohome');
  String get inlogUitleg => _t(
      'Gebruik je account van Total Connect Comfort, hetzelfde als in de Evohome-app.',
      'Use your Total Connect Comfort account, the same one as in the Evohome app.');
  String get email => _t('E-mailadres', 'Email address');
  String get wachtwoord => _t('Wachtwoord', 'Password');
  String get wachtwoordTonen => _t('Wachtwoord tonen', 'Show password');
  String get wachtwoordVerbergen => _t('Wachtwoord verbergen', 'Hide password');
  String get inlogLeeg => _t('Vul je e-mailadres en wachtwoord in.',
      'Enter your email address and password.');
  String get inlogMislukt => _t('Inloggen lukt niet. Probeer het opnieuw.',
      'Logging in did not work. Try again.');
  String get inlogBezig => _t('Bezig met inloggen', 'Logging in');
  String get eerstDemo =>
      _t('Eerst rondkijken in de demo', 'Look around in the demo first');
  String get wachtwoordUitleg => _t(
      'Je wachtwoord wordt niet bewaard. De app bewaart alleen een versleutelde toegangssleutel op je telefoon.',
      'Your password is not stored. The app only keeps an encrypted access key on your phone.');

  // ─── THUIS ───────────────────────────────────────────────

  String get eersteKeer => _t('Je huis wordt voor het eerst opgehaald.',
      'Loading your home for the first time.');
  String get zones => 'Zones';
  String get logOpnieuwIn => _t('Log opnieuw in', 'Log in again');
  String get sleutelVerlopen => _t(
      'Resideo accepteert de bewaarde sleutel niet meer.',
      'Resideo no longer accepts the stored key.');
  String get verversenMislukt => _t('Verversen mislukt', 'Refresh failed');
  String get geenMeldingen => _t('Geen meldingen', 'No alerts');
  String get geenMeldingenUitleg => _t('Alle batterijen en verbindingen in orde',
      'All batteries and connections are fine');
  String aantalMeldingen(int n) => n == 1
      ? _t('1 melding', '1 alert')
      : _t('$n meldingen', '$n alerts');
  String get verwarming => _t('Verwarming', 'Heating');
  String get aan => _t('Aan', 'On');
  String get uit => _t('Uit', 'Off');
  String get vakantie => _t('Vakantie', 'Holiday');
  String get tijdWijzigen => _t('Tijd wijzigen', 'Change time');
  String get allesNormaal => _t('Alles is normaal', 'All is normal');
  String get terugNaarNormaal => _t('Terug naar normaal', 'Back to normal');
  String get temperatuurOnbekend =>
      _t('Temperatuur onbekend', 'Temperature unknown');
  String get vraagtWarmte => _t('vraagt warmte,', 'needs heat,');
  String naar(double g) => _t('naar ${graden(g)}', 'to ${graden(g)}');

  // ─── SHEETS ──────────────────────────────────────────────

  String get systeemstand => _t('Systeemstand', 'System mode');
  String get uitzettenTitel =>
      _t('Verwarming uitzetten?', 'Turn the heating off?');
  String get uitzettenUitleg1 => _t(
      'Alle kamers gaan naar antivorst. De verwarming springt dan alleen aan als het in een kamer bijna vriest.',
      'All rooms go to frost protection. The heating then only comes on when a room is close to freezing.');
  String get uitzettenUitleg2 => _t(
      'Je schema blijft bewaard. Het blijft uit tot je zelf teruggaat naar normaal.',
      'Your schedule is kept. It stays off until you go back to normal yourself.');
  String get uitzetten => _t('Uitzetten', 'Turn off');
  String get vakantieSub => _t('Alle zones gaan nu naar een lage temperatuur.',
      'All zones now go to a low temperature.');
  String get wanneerTerug =>
      _t('Wanneer terug naar normaal?', 'When back to normal?');
  String get datum => _t('Datum', 'Date');
  String get tijd => _t('Tijd', 'Time');
  String vakantieZin(DateTime t, DateTime nu) => _t(
      'Vanaf ${datumTekst(t, nu)} om ${tijdTekst(t)} volgt alles weer het schema.',
      'From ${datumTekst(t, nu)} at ${tijdTekst(t)} everything follows the schedule again.');
  String get kiesToekomst => _t(
      'Kies een moment in de toekomst.', 'Choose a moment in the future.');
  String get vakantieTip => _t(
      'Zet de tijd een paar uur voor je thuiskomst, dan is het huis warm.',
      'Set the time a few hours before you get home, so the house is warm.');
  String get vakantieStarten => _t('Vakantie starten', 'Start holiday');
  String nu(double g) => _t('Nu ${graden(g)}', 'Now ${graden(g)}');
  String get zoneUit => _t(
      'De verwarming staat uit. Ga eerst terug naar normaal om deze zone aan te passen.',
      'The heating is off. Go back to normal first to change this zone.');
  String get zoneVakantie => _t(
      'Het huis staat op vakantie. Ga eerst terug naar normaal om deze zone aan te passen.',
      'The house is in holiday mode. Go back to normal first to change this zone.');
  String get schemaBekijken => _t('Schema bekijken', 'View schedule');
  String get hoeLang => _t('Hoe lang?', 'How long?');
  String get totSchemapunt =>
      _t('Tot volgend schemapunt', 'Until next schedule point');
  String get totTijdstip => _t('Tot tijdstip', 'Until a time');
  String get blijvend => _t('Blijvend', 'Permanently');
  String instellenOp(double g) =>
      _t('Instellen op ${graden(g)}', 'Set to ${graden(g)}');
  String get terugNaarSchema => _t('Terug naar schema', 'Back to schedule');

  // ─── STATUS ──────────────────────────────────────────────

  String get nogGeenGegevens => _t('Nog geen gegevens', 'No data yet');
  String get trekOmlaag =>
      _t('Trek omlaag om te verversen.', 'Pull down to refresh.');
  String get batterijVervangen => _t('Batterij vervangen', 'Replace battery');
  String get geenVerbinding => _t('Geen verbinding', 'No connection');
  String get overig => _t('Overig', 'Other');
  String get meerKnoppen => _t(
      'Heeft een kamer meer radiatorknoppen? Kijk dan op de knoppen zelf welke batterij leeg is.',
      'Does a room have more than one radiator valve? Check the valves themselves to see which battery is empty.');
  String get allesInOrde => _t('Alles in orde', 'All is well');
  String get allesInOrdeUitleg => _t(
      'Geen lege batterijen en alle zones zijn bereikbaar.',
      'No empty batteries, and all zones are reachable.');
  String sinds(DateTime t, DateTime nu) => _t(
      'Sinds ${datumTekst(t, nu)}, ${tijdTekst(t)}',
      'Since ${datumTekst(t, nu)}, ${tijdTekst(t)}');
  String get ikHebVervangen =>
      _t('Ik heb de batterij vervangen', 'I replaced the battery');
  String inLogboek(String zone) =>
      _t('$zone staat in het logboek.', '$zone was added to the log.');
  String get ongedaan => _t('Ongedaan maken', 'Undo');

  // ─── MEER ────────────────────────────────────────────────

  String get schemas => _t("Schema's", 'Schedules');
  String get schemasUitleg =>
      _t('Per zone bekijken en wijzigen', 'View and change per zone');
  String get vervangenBatterijen =>
      _t('Vervangen batterijen', 'Replaced batteries');
  String get nogGeen => _t('Nog geen', 'None yet');
  String laatste(String zone, String datum) =>
      _t('Laatste: $zone, $datum', 'Latest: $zone, $datum');
  String get zoneNamen => _t('Namen van zones', 'Zone names');
  String get zoneNamenUitleg => _t('Eigen naam in het Nederlands en Engels',
      'Your own name in Dutch and English');
  String get zoneNamenSub => _t(
      'Alleen in deze app. Laat leeg voor de automatische naam.',
      'Only in this app. Leave empty for the automatic name.');
  String inEvohome(String naam) =>
      _t('In Evohome: $naam', 'In Evohome: $naam');
  String get opslaan => _t('Opslaan', 'Save');
  String get indelingVerversen => _t('Indeling verversen', 'Refresh layout');
  String get indelingUitleg => _t('Na het toevoegen of hernoemen van een zone',
      'After adding or renaming a zone');
  String get indelingVerverst => _t('Indeling ververst.', 'Layout refreshed.');
  String get weergave => _t('Weergave', 'Display');
  String get thema => _t('Thema', 'Theme');
  String get systeem => _t('Systeem', 'System');
  String get licht => _t('Licht', 'Light');
  String get donker => _t('Donker', 'Dark');
  String get taal => _t('Taal', 'Language');
  String taalNaam(AppTaal t) => switch (t) {
        AppTaal.auto => 'Auto',
        // Bewust in de eigen taal: zo vind je hem altijd terug.
        AppTaal.nederlands => 'Nederlands',
        AppTaal.engels => 'English',
      };
  String get meldingen => _t('Meldingen', 'Notifications');
  String get batterijenEnStoringen =>
      _t('Batterijen en storingen', 'Batteries and faults');
  String get meldingenUitleg => _t(
      'Controleert ongeveer 2 keer per dag', 'Checks about twice a day');
  String get testmelding => _t('Testmelding sturen', 'Send test notification');
  String get testTitel =>
      _t('Slaapkamer: vervang batterij', 'Bedroom: replace battery');
  String get testTekst => _t('Dit is een test. Zo ziet een melding eruit.',
      'This is a test. A notification looks like this.');
  String get geenToestemming => _t(
      'Sta meldingen toe in de Android-instellingen van deze app.',
      'Allow notifications in the Android settings of this app.');
  String get account => 'Account';
  String get resideoAccount => _t('Resideo-account', 'Resideo account');
  String get uitloggen => _t('Uitloggen', 'Log out');
  String get uitloggenVraag => _t('Uitloggen?', 'Log out?');
  String get uitloggenUitleg => _t(
      'Je krijgt dan ook geen batterijmeldingen meer.',
      'You will no longer get battery notifications either.');
  String get demoModus => _t('Demo-modus', 'Demo mode');
  String get demoUitleg => _t('Voorbeeldhuis, verandert niets aan je verwarming',
      'Example house, does not change your heating');
  String get logboekLeeg =>
      _t('Nog geen vervangen batterijen', 'No replaced batteries yet');
  String get logboekLeegUitleg => _t(
      'Tik bij een melding op "Ik heb de batterij vervangen", dan komt hij hier te staan.',
      'Tap "I replaced the battery" on an alert and it will show up here.');
  String onderdeel(String type) => type.contains('Sensor')
      ? _t('Kamersensor', 'Room sensor')
      : _t('Radiatorknop', 'Radiator valve');

  // ─── SCHEMA ──────────────────────────────────────────────

  String get schemaNietOpgehaald =>
      _t('Schema nog niet opgehaald', 'Schedule not loaded yet');
  String hierna(double g, String moment) =>
      _t('Hierna ${graden(g)} om $moment', 'Next ${graden(g)} at $moment');
  String get schemaOpgeslagen => _t('Schema opgeslagen.', 'Schedule saved.');
  String get momentToevoegen => _t('Moment toevoegen', 'Add a time');
  String get momentWijzigen => _t('Moment wijzigen', 'Change time');
  String get vanafLabel => _t('Vanaf', 'From');
  String vanaf(String tijd) => _t('vanaf $tijd', 'from $tijd');
  String get tijdBezet => _t('Er is al een moment op deze tijd.',
      'There is already an entry at this time.');
  String get toevoegen => _t('Toevoegen', 'Add');
  String get klaar => _t('Klaar', 'Done');
  String get verwijderen => _t('Verwijderen', 'Delete');
  String kopieerNaar(int dag) => _t(
      '${hoofdletter(dagNaam(dag))} kopiëren naar', 'Copy ${dagNaam(dag)} to');
  String get kopieren => _t('Kopiëren', 'Copy');
  String get kopieerDag =>
      _t('Dag kopiëren naar andere dagen', 'Copy day to other days');
  String get herstelSchema => _t(
      'Oorspronkelijk schema terugzetten', 'Restore original schedule');
  String get herstelVraag => _t(
      'Oorspronkelijk schema terugzetten?', 'Restore original schedule?');
  String herstelUitleg(String zone, String datum) => _t(
      'Dit is het schema van $zone van $datum, vóór je eerste wijziging in deze app.',
      'This is the schedule for $zone from $datum, before your first change in this app.');
  String get terugzetten => _t('Terugzetten', 'Restore');
  String get weggooienVraag => _t('Wijzigingen weggooien?', 'Discard changes?');
  String get weggooienUitleg => _t('Je hebt het schema nog niet opgeslagen.',
      'You have not saved the schedule yet.');
  String get weggooien => _t('Weggooien', 'Discard');
  String get opslaanBezig => _t('Bezig met opslaan', 'Saving');
  String get schemaOpslaan => _t('Schema opslaan', 'Save schedule');
  String get geenSchema => _t('Geen schema', 'No schedule');
  String get geenSchemaUitleg => _t('Deze zone heeft geen schema in Evohome.',
      'This zone has no schedule in Evohome.');
  String get schemaMislukt =>
      _t('Schema ophalen mislukt', 'Loading the schedule failed');
  String get bewaardSchema => _t(
      'Dit is het bewaarde schema. Wijzigen kan pas als er verbinding is.',
      'This is the stored schedule. You can change it once there is a connection.');
  String maxMomenten(int n) =>
      _t('Maximaal $n momenten per dag', 'At most $n times per day');

  // ─── TELEFOONMELDINGEN ───────────────────────────────────

  String get kanaalUitleg => _t('Lege batterijen en verbroken verbindingen',
      'Empty batteries and lost connections');
  String get uitgelogdMelding => _t('De app kan je batterijen niet meer controleren.',
      'The app can no longer check your batteries.');
}

String hoofdletter(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String tijdTekst(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
