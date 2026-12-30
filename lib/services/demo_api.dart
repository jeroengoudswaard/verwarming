import '../models/models.dart';
import 'evohome_api.dart';

/// Voorbeeldhuis dat net als het echte systeem reageert, zonder internet.
class DemoApi implements EvohomeApi {
  final DateTime Function() nu;
  final Duration vertraging;
  late HuisStatus _status;
  late final Map<String, Schema> _schemas;

  static const _zones = [
    ('1', 'Woonkamer', 20.5, 21.0),
    ('2', 'Keuken', 20.0, 19.5),
    ('3', 'Slaapkamer', 17.0, 16.0),
    ('4', 'Badkamer', null, 21.0),
    ('5', 'Werkkamer', 18.0, 20.0),
    ('6', 'Zolder', 15.0, 15.0),
  ];

  static final huis = Installatie(
    locatieId: 'demo',
    systeemId: 'demo',
    naam: 'Voorbeeldhuis',
    standen: const [
      'Auto', 'AutoWithReset', 'AutoWithEco', 'Away', 'DayOff', 'Custom', 'HeatingOff',
    ],
    zones: [for (final z in _zones) ZoneInfo(id: z.$1, naam: z.$2)],
  );

  DemoApi({DateTime Function()? nu, this.vertraging = const Duration(milliseconds: 600)})
      : nu = nu ?? DateTime.now {
    _schemas = {
      for (final z in _zones)
        z.$1: Schema(List.generate(
            7,
            (d) => [
                  Schakelpunt(d < 5 ? 390 : 480, z.$4),
                  Schakelpunt(1350, z.$4 > 17 ? 16 : 15),
                ]))
    };
    final t = this.nu();
    DateTime dagen(int n, [int uur = 9]) =>
        DateTime(t.year, t.month, t.day - n, uur, 40);
    _status = HuisStatus(
      opgehaald: t,
      stand: HuisStand.normaal,
      zones: [
        for (final z in _zones)
          ZoneStatus(
              id: z.$1,
              temperatuur: z.$3,
              gewenst: z.$4,
              stand: z.$1 == '6' ? ZoneStand.blijvend : ZoneStand.schema)
      ],
      storingen: [
        Storing(type: 'TempZoneActuatorLowBattery', sinds: dagen(3), zoneId: '3'),
        Storing(type: 'TempZoneSensorLowBattery', sinds: dagen(10), zoneId: '5'),
        Storing(
            type: 'TempZoneActuatorCommunicationLost',
            sinds: dagen(1, 23),
            zoneId: '4'),
      ],
    );
  }

  Future<void> _wacht() => Future<void>.delayed(vertraging);

  void _zones2(ZoneStatus Function(ZoneStatus z) f) =>
      _status = _status.met(zones: _status.zones.map(f).toList());

  ZoneStatus _volgens(ZoneStatus z, double graden,
          [ZoneStand s = ZoneStand.schema, DateTime? tot]) =>
      ZoneStatus(
          id: z.id, temperatuur: z.temperatuur, gewenst: graden, stand: s, tot: tot);

  double _schema(String id) => _schemas[id]!.gradenOp(nu())!;

  @override
  Future<Installatie> installatie() async => huis;

  @override
  Future<HuisStatus> status(Installatie inst) async {
    await _wacht();
    return HuisStatus(
        opgehaald: nu(),
        stand: _status.stand,
        tot: _status.tot,
        zones: _status.zones,
        storingen: _status.storingen);
  }

  @override
  Future<void> zetStand(Installatie inst, HuisStand stand, {DateTime? tot}) async {
    await _wacht();
    _status = _status.met(stand: stand, tot: tot);
    _zones2((z) => _volgens(
        z,
        switch (stand) {
          HuisStand.uit => 5,
          HuisStand.vakantie => 15,
          HuisStand.eco => _schema(z.id) - 3,
          _ => _schema(z.id),
        }));
  }

  @override
  Future<void> terugNaarNormaal(Installatie inst) =>
      zetStand(inst, HuisStand.normaal);

  @override
  Future<void> zetZone(String zoneId, double graden, {DateTime? tot}) async {
    await _wacht();
    _zones2((z) => z.id != zoneId
        ? z
        : _volgens(z, graden,
            tot == null ? ZoneStand.blijvend : ZoneStand.tijdelijk, tot));
  }

  @override
  Future<void> volgSchema(String zoneId) async {
    await _wacht();
    _zones2((z) => z.id != zoneId ? z : _volgens(z, _schema(zoneId)));
  }

  @override
  Future<Schema?> schema(String zoneId) async => _schemas[zoneId];

  @override
  Future<void> zetSchema(String zoneId, Schema schema) async {
    await _wacht();
    _schemas[zoneId] = schema;
  }
}
