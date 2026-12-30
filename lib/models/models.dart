/// Datamodellen: gewone klassen met handgeschreven toJson/fromJson. De
/// `vanApi`-constructors lezen de JSON van Resideo, `fromJson` de eigen cache.
library;

typedef Json = Map<String, dynamic>;

List<Json> _lijst(Object? v) =>
    [for (final e in (v as List? ?? const [])) (e as Map).cast<String, dynamic>()];

/// Tijden met een Z zijn UTC; zonder Z (zoals `since`) is het lokale tijd.
DateTime? leesTijd(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;

/// Stand van het hele systeem, met de namen die de API ervoor gebruikt.
enum HuisStand {
  normaal(['Auto', 'AutoWithReset', 'Heat']),
  eco(['AutoWithEco']),
  vakantie(['Away']),
  vrijeDag(['DayOff']),
  aangepast(['Custom']),
  uit(['HeatingOff', 'Off']),
  onbekend([]);

  final List<String> apiNamen;
  const HuisStand(this.apiNamen);

  static HuisStand vanApi(String? naam) => values
      .firstWhere((s) => s.apiNamen.contains(naam), orElse: () => onbekend);
}

/// Hoe een zone aan zijn gewenste temperatuur komt.
enum ZoneStand {
  schema('FollowSchedule'),
  tijdelijk('TemporaryOverride'),
  blijvend('PermanentOverride');

  final String api;
  const ZoneStand(this.api);

  static ZoneStand vanApi(String? naam) =>
      values.firstWhere((s) => s.api == naam, orElse: () => schema);
}

/// Vaste gegevens van een zone (veranderen zelden).
class ZoneInfo {
  final String id;
  final String naam;
  final double min;
  final double max;

  const ZoneInfo(
      {required this.id, required this.naam, this.min = 5, this.max = 35});

  factory ZoneInfo.vanApi(Json j) {
    final c = (j['setpointCapabilities'] as Map?) ?? const {};
    return ZoneInfo(
      id: '${j['zoneId']}',
      naam: j['name'] as String? ?? 'Zone',
      min: (c['minHeatSetpoint'] as num?)?.toDouble() ?? 5,
      max: (c['maxHeatSetpoint'] as num?)?.toDouble() ?? 35,
    );
  }

  Json toJson() => {'id': id, 'naam': naam, 'min': min, 'max': max};
  factory ZoneInfo.fromJson(Json j) => ZoneInfo(
      id: j['id'] as String,
      naam: j['naam'] as String,
      min: (j['min'] as num).toDouble(),
      max: (j['max'] as num).toDouble());
}

/// Indeling van het huis: één locatie met één regelaar.
class Installatie {
  final String locatieId;
  final String systeemId;
  final String naam;

  /// `allowedSystemModes`, letterlijk zoals de API ze noemt.
  final List<String> standen;
  final List<ZoneInfo> zones;

  const Installatie({
    required this.locatieId,
    required this.systeemId,
    required this.naam,
    required this.standen,
    required this.zones,
  });

  /// Pakt de eerste regelaar uit het antwoord van `installationInfo`.
  /// Geeft null als het account geen regelaar met zones heeft.
  static Installatie? vanApi(List<dynamic> locaties) {
    for (final loc in _lijst(locaties)) {
      final info = (loc['locationInfo'] as Map?) ?? const {};
      for (final gw in _lijst(loc['gateways'])) {
        for (final tcs in _lijst(gw['temperatureControlSystems'])) {
          final zones = _lijst(tcs['zones']).map(ZoneInfo.vanApi).toList();
          if (zones.isEmpty) continue;
          return Installatie(
            locatieId: '${info['locationId']}',
            systeemId: '${tcs['systemId']}',
            naam: info['name'] as String? ?? 'Thuis',
            standen: [
              for (final m in _lijst(tcs['allowedSystemModes']))
                '${m['systemMode']}'
            ],
            zones: zones,
          );
        }
      }
    }
    return null;
  }

  /// API-naam waarmee [stand] op dit systeem gezet kan worden, of null.
  String? apiNaamVoor(HuisStand stand) {
    for (final n in stand.apiNamen) {
      if (n != 'AutoWithReset' && standen.contains(n)) return n;
    }
    return null;
  }

  ZoneInfo? zone(String id) {
    for (final z in zones) {
      if (z.id == id) return z;
    }
    return null;
  }

  Json toJson() => {
        'locatieId': locatieId,
        'systeemId': systeemId,
        'naam': naam,
        'standen': standen,
        'zones': [for (final z in zones) z.toJson()],
      };
  factory Installatie.fromJson(Json j) => Installatie(
        locatieId: j['locatieId'] as String,
        systeemId: j['systeemId'] as String,
        naam: j['naam'] as String,
        standen: (j['standen'] as List).cast<String>(),
        zones: _lijst(j['zones']).map(ZoneInfo.fromJson).toList(),
      );
}

/// Eén actieve storing. [zoneId] is null bij een storing van het systeem.
class Storing {
  final String type;
  final DateTime? sinds;
  final String? zoneId;

  const Storing({required this.type, this.sinds, this.zoneId});

  factory Storing.vanApi(Json j, {String? zoneId}) => Storing(
      type: j['faultType'] as String? ?? 'Onbekend',
      sinds: leesTijd(j['since']),
      zoneId: zoneId);

  bool get isBatterij => type.endsWith('LowBattery');
  bool get isVerbinding => type.endsWith('CommunicationLost');

  /// Uniek per keer dat de storing optreedt: een nieuwe `since` is een
  /// nieuwe storing, dus daarvoor geldt een oude demping niet meer.
  String get sleutel => '${zoneId ?? ''}|$type|${sinds?.toIso8601String() ?? ''}';

  Json toJson() =>
      {'type': type, 'sinds': sinds?.toIso8601String(), 'zoneId': zoneId};
  factory Storing.fromJson(Json j) => Storing(
      type: j['type'] as String,
      sinds: leesTijd(j['sinds']),
      zoneId: j['zoneId'] as String?);
}

class ZoneStatus {
  final String id;

  /// Null als de zone niet bereikbaar is.
  final double? temperatuur;
  final double gewenst;
  final ZoneStand stand;
  final DateTime? tot;

  const ZoneStatus({
    required this.id,
    required this.temperatuur,
    required this.gewenst,
    this.stand = ZoneStand.schema,
    this.tot,
  });

  factory ZoneStatus.vanApi(Json j) {
    final t = (j['temperatureStatus'] as Map?) ?? const {};
    final s = (j['setpointStatus'] as Map?) ?? const {};
    return ZoneStatus(
      id: '${j['zoneId']}',
      temperatuur: t['isAvailable'] == false
          ? null
          : (t['temperature'] as num?)?.toDouble(),
      gewenst: (s['targetHeatTemperature'] as num?)?.toDouble() ?? 0,
      stand: ZoneStand.vanApi(s['setpointMode'] as String?),
      tot: leesTijd(s['until']),
    );
  }

  /// De API meldt niet of de ketel brandt; onder de gewenste temperatuur
  /// vraagt de zone om warmte.
  bool get vraagtWarmte => temperatuur != null && temperatuur! < gewenst;

  Json toJson() => {
        'id': id,
        'temperatuur': temperatuur,
        'gewenst': gewenst,
        'stand': stand.name,
        'tot': tot?.toIso8601String(),
      };
  factory ZoneStatus.fromJson(Json j) => ZoneStatus(
        id: j['id'] as String,
        temperatuur: (j['temperatuur'] as num?)?.toDouble(),
        gewenst: (j['gewenst'] as num).toDouble(),
        stand: ZoneStand.values.byName(j['stand'] as String),
        tot: leesTijd(j['tot']),
      );
}

/// Momentopname van het hele huis.
class HuisStatus {
  final DateTime opgehaald;
  final HuisStand stand;

  /// Eindtijd van een tijdelijke stand; null = tot je het wijzigt.
  final DateTime? tot;
  final List<ZoneStatus> zones;
  final List<Storing> storingen;

  const HuisStatus({
    required this.opgehaald,
    required this.stand,
    this.tot,
    required this.zones,
    this.storingen = const [],
  });

  /// Leest `location/{id}/status`; zoekt daarin de regelaar [systeemId].
  static HuisStatus? vanApi(Json j,
      {required String systeemId, required DateTime opgehaald}) {
    for (final gw in _lijst(j['gateways'])) {
      for (final tcs in _lijst(gw['temperatureControlSystems'])) {
        if ('${tcs['systemId']}' != systeemId) continue;
        final m = (tcs['systemModeStatus'] as Map?) ?? const {};
        final zones = _lijst(tcs['zones']);
        return HuisStatus(
          opgehaald: opgehaald,
          stand: HuisStand.vanApi(m['mode'] as String?),
          tot: m['isPermanent'] == true ? null : leesTijd(m['timeUntil']),
          zones: zones.map(ZoneStatus.vanApi).toList(),
          storingen: [
            for (final f in _lijst(gw['activeFaults'])) Storing.vanApi(f),
            for (final f in _lijst(tcs['activeFaults'])) Storing.vanApi(f),
            for (final z in zones)
              for (final f in _lijst(z['activeFaults']))
                Storing.vanApi(f, zoneId: '${z['zoneId']}'),
          ],
        );
      }
    }
    return null;
  }

  ZoneStatus? zone(String id) {
    for (final z in zones) {
      if (z.id == id) return z;
    }
    return null;
  }

  /// Zones die niet het schema volgen.
  Iterable<ZoneStatus> get afwijkend =>
      zones.where((z) => z.stand != ZoneStand.schema);

  bool get allesNormaal => stand == HuisStand.normaal && afwijkend.isEmpty;

  HuisStatus met(
          {HuisStand? stand, DateTime? tot, List<ZoneStatus>? zones}) =>
      HuisStatus(
        opgehaald: opgehaald,
        stand: stand ?? this.stand,
        tot: stand == null ? this.tot : tot,
        zones: zones ?? this.zones,
        storingen: storingen,
      );

  Json toJson() => {
        'opgehaald': opgehaald.toIso8601String(),
        'stand': stand.name,
        'tot': tot?.toIso8601String(),
        'zones': [for (final z in zones) z.toJson()],
        'storingen': [for (final s in storingen) s.toJson()],
      };
  factory HuisStatus.fromJson(Json j) => HuisStatus(
        opgehaald: leesTijd(j['opgehaald'])!,
        stand: HuisStand.values.byName(j['stand'] as String),
        tot: leesTijd(j['tot']),
        zones: _lijst(j['zones']).map(ZoneStatus.fromJson).toList(),
        storingen: _lijst(j['storingen']).map(Storing.fromJson).toList(),
      );
}

/// Eén moment in het schema: vanaf [minuut] (na middernacht) geldt [graden].
class Schakelpunt implements Comparable<Schakelpunt> {
  final int minuut;
  final double graden;
  const Schakelpunt(this.minuut, this.graden);

  String get tijd =>
      '${(minuut ~/ 60).toString().padLeft(2, '0')}:${(minuut % 60).toString().padLeft(2, '0')}';

  @override
  int compareTo(Schakelpunt o) => minuut.compareTo(o.minuut);
}

/// Weekschema van een zone. `dagen[0]` is maandag. De vorm van [toJson] is
/// precies wat de API leest en schrijft.
class Schema {
  static const apiDagen = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
  ];
  static const maxPerDag = 6;

  final List<List<Schakelpunt>> dagen;
  const Schema(this.dagen);

  factory Schema.fromJson(Json j) {
    final dagen = List.generate(7, (_) => <Schakelpunt>[]);
    for (final d in _lijst(j['dailySchedules'])) {
      final i = apiDagen.indexOf('${d['dayOfWeek']}');
      if (i < 0) continue;
      for (final p in _lijst(d['switchpoints'])) {
        final t = '${p['timeOfDay']}'.split(':');
        dagen[i].add(Schakelpunt(int.parse(t[0]) * 60 + int.parse(t[1]),
            (p['heatSetpoint'] as num).toDouble()));
      }
      dagen[i].sort();
    }
    return Schema(dagen);
  }

  Json toJson() => {
        'dailySchedules': [
          for (var i = 0; i < 7; i++)
            {
              'dayOfWeek': apiDagen[i],
              'switchpoints': [
                for (final p in dagen[i])
                  {'heatSetpoint': p.graden, 'timeOfDay': '${p.tijd}:00'}
              ],
            }
        ],
      };

  bool get isLeeg => dagen.every((d) => d.isEmpty);

  /// Eerstvolgende schakelpunt na [nu], of null bij een leeg schema.
  ({DateTime moment, double graden})? volgende(DateTime nu) {
    for (var i = 0; i <= 7; i++) {
      // DateTime(j, m, d + i) in plaats van add(): klopt ook bij zomertijd.
      final dag = DateTime(nu.year, nu.month, nu.day + i);
      for (final p in dagen[dag.weekday - 1]) {
        final m = DateTime(dag.year, dag.month, dag.day, 0, p.minuut);
        if (m.isAfter(nu)) return (moment: m, graden: p.graden);
      }
    }
    return null;
  }

  /// Temperatuur die het schema op [nu] voorschrijft.
  double? gradenOp(DateTime nu) {
    for (var i = 0; i <= 7; i++) {
      final dag = DateTime(nu.year, nu.month, nu.day - i);
      for (final p in dagen[dag.weekday - 1].reversed) {
        final m = DateTime(dag.year, dag.month, dag.day, 0, p.minuut);
        if (!m.isAfter(nu)) return p.graden;
      }
    }
    return null;
  }
}

/// Zelf ingevulde namen van een zone; leeg = de automatische naam.
class ZoneNamen {
  final String nl;
  final String en;
  const ZoneNamen({this.nl = '', this.en = ''});

  Json toJson() => {'nl': nl, 'en': en};
  factory ZoneNamen.fromJson(Json j) =>
      ZoneNamen(nl: j['nl'] as String? ?? '', en: j['en'] as String? ?? '');
}

/// Regel in het logboek van vervangen batterijen.
class Vervanging {
  /// Naam zoals die toen in Evohome stond; leeg = het systeem zelf.
  final String zone;

  /// Ontbreekt bij regels van voor versie 1.1; die blijven zoals ze zijn.
  final String? zoneId;
  final String type;
  final DateTime op;
  const Vervanging(
      {required this.zone, this.zoneId, required this.type, required this.op});

  Json toJson() => {
        'zone': zone,
        if (zoneId != null) 'zoneId': zoneId,
        'type': type,
        'op': op.toIso8601String()
      };
  factory Vervanging.fromJson(Json j) => Vervanging(
      zone: j['zone'] as String,
      zoneId: j['zoneId'] as String?,
      type: j['type'] as String,
      op: DateTime.parse(j['op'] as String));
}
