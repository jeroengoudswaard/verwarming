import 'dart:convert';
import 'dart:io';

import 'package:evohome_app/models/models.dart';
import 'package:evohome_app/services/evohome_api.dart';
import 'package:evohome_app/services/evohome_client.dart';
import 'package:evohome_app/services/opslag.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

String data(String n) => File('test/data/$n.json').readAsStringSync();
final inst = Installatie.vanApi(jsonDecode(data('installatie')) as List)!;

void main() {
  late List<http.Request> log;
  late GeheugenOpslag tokens;

  EvohomeClient maak(http.Response Function(http.Request r) f) {
    log = [];
    return EvohomeClient(tokens, taakPauze: Duration.zero,
        client: MockClient((r) async {
      log.add(r);
      return f(r);
    }));
  }

  http.Response token(String naam) => http.Response(
      jsonEncode({'access_token': naam, 'refresh_token': 'r-$naam', 'expires_in': 1799}),
      200);

  setUp(() => tokens = GeheugenOpslag({
        'access': 'a',
        'refresh': 'r',
        'verloopt':
            DateTime.now().toUtc().add(const Duration(minutes: 20)).toIso8601String(),
      }));

  test('inloggen bewaart tokens en geen wachtwoord', () async {
    tokens = GeheugenOpslag();
    final c = maak((_) => token('nieuw'));
    await c.logIn('naam@voorbeeld.nl', 'geheim');
    expect(log.single.url.toString(), 'https://tccna.resideo.com/Auth/OAuth/Token');
    expect(log.single.bodyFields['Username'], 'naam@voorbeeld.nl');
    expect(log.single.bodyFields['grant_type'], 'password');
    expect(tokens.data['refresh'], 'r-nieuw');
    expect(tokens.data.values.join(), isNot(contains('geheim')));
  });

  test('fout wachtwoord geeft duidelijke tekst', () {
    final c = maak((_) => http.Response('{"error":"invalid_grant"}', 400));
    expect(
        c.logIn('a', 'b'),
        throwsA(isA<EvohomeFout>()
            .having((e) => e.soort, 'soort', FoutSoort.inloggen)
            .having((e) => e.tekst, 'tekst', contains('wachtwoord'))));
  });

  test('geldig token wordt hergebruikt: precies één aanvraag', () async {
    final c = maak((_) => http.Response(data('status'), 200));
    expect((await c.status(inst)).zones, hasLength(3));
    expect(log, hasLength(1));
    expect(log.single.headers['Authorization'], 'bearer a');
  });

  test('401 vernieuwt het token en probeert één keer opnieuw', () async {
    final c = maak((r) => r.url.path.endsWith('Token')
        ? token('b')
        : r.headers['Authorization'] == 'bearer b'
            ? http.Response(data('status'), 200)
            : http.Response('', 401));
    await c.status(inst);
    expect(log, hasLength(3));
    expect(tokens.data['refresh'], 'r-b');
  });

  test('gelijktijdige aanvragen delen één tokenverversing', () async {
    tokens.data['verloopt'] = '2020-01-01T00:00:00Z';
    final c = maak((r) => r.url.path.endsWith('Token')
        ? token('b')
        : http.Response(data('status'), 200));
    await Future.wait([c.status(inst), c.status(inst)]);
    expect(log.where((r) => r.url.path.endsWith('Token')), hasLength(1));
  });

  test('vakantie stuurt de eindtijd in UTC en wacht op de taak', () async {
    var n = 0;
    final c = maak((r) => r.method == 'PUT'
        ? http.Response('{"id":"77"}', 201)
        : http.Response(
            '{"commtaskId":"77","state":"${++n < 2 ? 'Running' : 'Succeeded'}"}', 200));
    await c.zetStand(inst, HuisStand.vakantie, tot: DateTime.utc(2027, 1, 10, 15));
    expect(log.first.url.path, endsWith('temperatureControlSystem/300/mode'));
    expect(jsonDecode(log.first.body), {
      'systemMode': 'Away',
      'permanent': false,
      'timeUntil': '2027-01-10T15:00:00Z',
    });
    expect(log, hasLength(3));
  });

  test('mislukte taak is een fout', () {
    final c = maak((r) => http.Response(
        r.method == 'PUT' ? '{"id":"7"}' : '{"state":"Failed"}', 200));
    expect(c.volgSchema('1'), throwsA(isA<EvohomeFout>()));
  });

  test('terug naar normaal: één aanvraag met AutoWithReset', () async {
    final c = maak((_) => http.Response('', 200));
    await c.terugNaarNormaal(inst);
    expect(jsonDecode(log.single.body),
        {'systemMode': 'AutoWithReset', 'permanent': true});
  });

  test('zonder AutoWithReset: Auto en elke afwijkende zone apart', () async {
    final zonder = Installatie(
        locatieId: '100', systeemId: '300', naam: 'T',
        standen: const ['Auto'], zones: inst.zones);
    final c = maak((r) => r.method == 'PUT'
        ? http.Response('', 200)
        : http.Response(data('status'), 200));
    await c.terugNaarNormaal(zonder);
    final puts = log.where((r) => r.method == 'PUT').toList();
    expect(jsonDecode(puts[0].body)['systemMode'], 'Auto');
    expect(puts[1].url.path, endsWith('temperatureZone/1/heatSetpoint'));
    expect(jsonDecode(puts[1].body), {'setpointMode': 'FollowSchedule'});
    expect(puts, hasLength(2));
  });

  test('zone tijdelijk en blijvend', () async {
    final c = maak((_) => http.Response('', 200));
    await c.zetZone('1', 21.5, tot: DateTime.utc(2026, 12, 29, 17));
    await c.zetZone('1', 19);
    expect(jsonDecode(log[0].body), {
      'setpointMode': 'TemporaryOverride',
      'heatSetpointValue': 21.5,
      'timeUntil': '2026-12-29T17:00:00Z',
    });
    expect(jsonDecode(log[1].body),
        {'setpointMode': 'PermanentOverride', 'heatSetpointValue': 19.0});
  });

  test('te veel aanvragen', () {
    final c = maak((_) => http.Response('', 429));
    expect(c.status(inst),
        throwsA(isA<EvohomeFout>().having((e) => e.soort, 's', FoutSoort.teDruk)));
  });
}
