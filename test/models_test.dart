import 'dart:convert';
import 'dart:io';

import 'package:evohome_app/models/models.dart';
import 'package:evohome_app/teksten.dart';
import 'package:flutter_test/flutter_test.dart';

dynamic lees(String naam) =>
    jsonDecode(File('test/data/$naam.json').readAsStringSync());

void main() {
  const tx = AppStrings(nl: true);
  final inst = Installatie.vanApi(lees('installatie') as List)!;
  final status = HuisStatus.vanApi((lees('status') as Map).cast(),
      systeemId: '300', opgehaald: DateTime(2026, 12, 29, 8, 12))!;

  test('leest indeling', () {
    expect(inst.locatieId, '100');
    expect(inst.zones.map((z) => z.naam), ['Woonkamer', 'Slaapkamer', 'Badkamer']);
    expect(inst.zones[1].max, 25);
    expect(inst.apiNaamVoor(HuisStand.normaal), 'Auto');
    expect(inst.apiNaamVoor(HuisStand.uit), 'HeatingOff');
    expect(inst.apiNaamVoor(HuisStand.vrijeDag), isNull);
  });

  test('leest status en storingen', () {
    expect(status.stand, HuisStand.vakantie);
    expect(status.tot, DateTime.utc(2027, 1, 10, 15).toLocal());
    expect(status.zone('1')!.stand, ZoneStand.tijdelijk);
    expect(status.zone('3')!.temperatuur, isNull);
    expect(status.storingen.map((s) => s.zoneId), [null, '2', '3']);
    expect(status.storingen[1].isBatterij, isTrue);
    // `since` is lokale tijd zonder zone.
    expect(status.storingen[1].sinds, DateTime(2026, 12, 26, 8, 15));
    // Onbekend type letterlijk tonen.
    expect(tx.storingLang(status.storingen[0]), 'IetsNieuws');
  });

  test('cache heen en terug', () {
    final s = HuisStatus.fromJson(jsonDecode(jsonEncode(status.toJson())) as Json);
    expect(jsonEncode(s.toJson()), jsonEncode(status.toJson()));
    expect(s.storingen[1].sleutel, status.storingen[1].sleutel);
    final i = Installatie.fromJson(jsonDecode(jsonEncode(inst.toJson())) as Json);
    expect(jsonEncode(i.toJson()), jsonEncode(inst.toJson()));
  });

  group('schema', () {
    final schema = Schema(List.generate(
        7, (_) => const [Schakelpunt(420, 21), Schakelpunt(1350, 16)]));

    test('huidig en volgend moment, ook over middernacht', () {
      expect(schema.gradenOp(DateTime(2026, 12, 29, 6)), 16);
      expect(schema.gradenOp(DateTime(2026, 12, 29, 7)), 21);
      final v = schema.volgende(DateTime(2026, 12, 29, 23))!;
      expect(v.moment, DateTime(2026, 12, 30, 7));
      expect(v.graden, 21);
    });

    test('dag zonder momenten telt de dag ervoor', () {
      final s = Schema([
        [const Schakelpunt(420, 21)],
        for (var i = 0; i < 6; i++) <Schakelpunt>[],
      ]);
      expect(s.gradenOp(DateTime(2026, 12, 29, 12)), 21); // dinsdag
      expect(s.volgende(DateTime(2026, 12, 28, 12))!.moment,
          DateTime(2027, 1, 4, 7));
    });

    test('zelfde vorm als de API', () {
      final j = schema.toJson();
      final dag = (j['dailySchedules'] as List).first as Map;
      expect(dag['dayOfWeek'], 'Monday');
      expect((dag['switchpoints'] as List).first,
          {'heatSetpoint': 21.0, 'timeOfDay': '07:00:00'});
      expect(jsonEncode(Schema.fromJson(jsonDecode(jsonEncode(j)) as Json).toJson()),
          jsonEncode(j));
    });
  });

  test('teksten', () {
    final nu = DateTime(2026, 12, 29, 8);
    expect(tx.momentTekst(DateTime(2026, 12, 28, 22, 47), nu), 'gisteren 22:47');
    expect(tx.momentTekst(DateTime(2027, 1, 10, 16), nu),
        'zondag 10 januari 2027, 16:00');
    expect(tx.graden(20.5), '20,5°');
  });
}
