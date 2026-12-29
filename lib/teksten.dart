import 'models/models.dart';

/// Nederlandse weergave van tijden, temperaturen, standen en storingen.

const _dagen = [
  'maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag', 'zondag',
];
const _maanden = [
  'januari', 'februari', 'maart', 'april', 'mei', 'juni', 'juli', 'augustus',
  'september', 'oktober', 'november', 'december',
];

String dagNaam(int index) => _dagen[index];
String hoofdletter(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

String tijdTekst(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// "zondag 10 januari", met jaartal als dat niet [nu] is.
String datumTekst(DateTime t, DateTime nu) =>
    '${_dagen[t.weekday - 1]} ${t.day} ${_maanden[t.month - 1]}'
    '${t.year == nu.year ? '' : ' ${t.year}'}';

int _dagenVerschil(DateTime a, DateTime b) =>
    DateTime.utc(a.year, a.month, a.day)
        .difference(DateTime.utc(b.year, b.month, b.day))
        .inDays;

/// "22:30", "morgen 07:00", "gisteren 22:47" of "zondag 10 januari, 16:00".
String momentTekst(DateTime t, DateTime nu) => switch (_dagenVerschil(t, nu)) {
      0 => tijdTekst(t),
      1 => 'morgen ${tijdTekst(t)}',
      -1 => 'gisteren ${tijdTekst(t)}',
      _ => '${datumTekst(t, nu)}, ${tijdTekst(t)}',
    };

String graden(double g) => '${g.toStringAsFixed(1).replaceAll('.', ',')}°';

String standNaam(HuisStand s) => switch (s) {
      HuisStand.normaal => 'Normaal',
      HuisStand.eco => 'Eco',
      HuisStand.vakantie => 'Vakantie',
      HuisStand.vrijeDag => 'Vrije dag',
      HuisStand.aangepast => 'Aangepast',
      HuisStand.uit => 'Uit',
      HuisStand.onbekend => 'Onbekende stand',
    };

String standUitleg(HuisStand s) => switch (s) {
      HuisStand.normaal => 'Volgt het schema',
      HuisStand.eco => 'Alle zones iets lager',
      HuisStand.vakantie => 'Lage temperatuur tot een datum en tijd',
      HuisStand.vrijeDag => 'Volgt het schema van een vrije dag',
      HuisStand.aangepast => 'Je eigen afwijkende schema',
      HuisStand.uit => 'Alleen antivorst, handig in de zomer',
      HuisStand.onbekend => 'Kijk op de regelaar',
    };

/// Tweede regel van de statuskaart op Thuis.
String statusRegel(HuisStatus s, String Function(String id) naam, DateTime nu,
    {DateTime? einde}) {
  switch (s.stand) {
    case HuisStand.normaal:
      final af = [for (final z in s.afwijkend) naam(z.id)];
      return switch (af.length) {
        0 => 'Alle zones volgen het schema',
        1 => 'Volgt het schema, ${af[0]} wijkt af',
        2 => 'Volgt het schema, ${af[0]} en ${af[1]} wijken af',
        final n => 'Volgt het schema, $n zones wijken af',
      };
    case HuisStand.uit:
      return 'Alleen antivorst, het schema staat stil';
    default:
      final tot = einde ?? s.tot;
      return tot == null
          ? 'Tot je het zelf wijzigt'
          : 'Tot ${momentTekst(tot, nu)}';
  }
}

/// Regel onder de zonenaam.
String zoneRegel(ZoneStatus z, HuisStand stand, Schema? schema, DateTime nu) {
  if (stand == HuisStand.uit) return 'antivorst';
  if (stand == HuisStand.vakantie) return 'vakantie';
  switch (z.stand) {
    case ZoneStand.tijdelijk:
      return z.tot == null
          ? 'tijdelijk aangepast'
          : 'aangepast tot ${momentTekst(z.tot!, nu)}';
    case ZoneStand.blijvend:
      return 'blijvend aangepast';
    case ZoneStand.schema:
      final v = stand == HuisStand.normaal ? schema?.volgende(nu) : null;
      return v == null ? 'volgt het schema' : 'tot ${momentTekst(v.moment, nu)}';
  }
}

/// Korte tekst op Thuis en in de telefoonmelding.
String storingKort(Storing s) => s.isBatterij
    ? 'vervang batterij'
    : s.isVerbinding
        ? 'geen verbinding'
        : 'storing';

/// Volledige tekst op Status. Een type dat we niet kennen staat er letterlijk.
String storingLang(Storing s) => switch (s.type) {
      'TempZoneActuatorLowBattery' => 'Radiatorknop: batterij bijna leeg',
      'TempZoneSensorLowBattery' => 'Kamersensor: batterij bijna leeg',
      'TempZoneActuatorCommunicationLost' =>
        'Radiatorknop niet bereikbaar. Controleer de knop en de batterij.',
      'TempZoneSensorCommunicationLost' =>
        'Kamersensor niet bereikbaar. Controleer de sensor en de batterij.',
      'GatewayCommunicationLost' => 'De regelaar heeft geen verbinding met internet.',
      'BoilerCommunicationLost' => 'Geen verbinding met de ketelmodule.',
      'BoilerServiceRequired' => 'De ketel vraagt om onderhoud.',
      'BoilerInternalFault' => 'De ketel meldt een storing.',
      'ChValveCommunicationLost' => 'Geen verbinding met de cv-klep.',
      _ => s.type,
    };
