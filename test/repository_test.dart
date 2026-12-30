import 'dart:async';
import 'dart:convert';

import 'package:evohome_app/models/models.dart';
import 'package:evohome_app/services/demo_api.dart';
import 'package:evohome_app/services/evohome_api.dart';
import 'package:evohome_app/services/evohome_client.dart';
import 'package:evohome_app/services/evohome_repository.dart';
import 'package:evohome_app/services/opslag.dart';
import 'package:flutter_test/flutter_test.dart';

/// Echte account-stroom (met cache), maar met het demohuis als server.
class NepClient extends EvohomeClient {
  final DemoApi huis;
  EvohomeFout? fout;
  Completer<void>? blokkeer;
  int aanvragen = 0;
  int normaal = 0;
  HuisStatus? vast;
  final geschreven = <String>[];

  NepClient(this.huis) : super(GeheugenOpslag());

  @override
  Future<Installatie> installatie() => huis.installatie();
  @override
  Future<HuisStatus> status(Installatie i) async {
    aanvragen++;
    final s = vast ?? await huis.status(i);
    if (blokkeer != null) await blokkeer!.future;
    if (fout != null) throw fout!;
    return s;
  }

  @override
  Future<void> zetStand(Installatie i, HuisStand s, {DateTime? tot}) async {
    if (fout != null) throw fout!;
    await huis.zetStand(i, s, tot: tot);
  }

  @override
  Future<void> terugNaarNormaal(Installatie i) async {
    normaal++;
    if (fout != null) throw fout!;
    vast = null;
    await huis.terugNaarNormaal(i);
  }

  @override
  Future<void> zetZone(String id, double g, {DateTime? tot}) async {
    if (fout != null) throw fout!;
    await huis.zetZone(id, g, tot: tot);
  }

  @override
  Future<void> volgSchema(String id) => huis.volgSchema(id);
  @override
  Future<Schema?> schema(String id) => huis.schema(id);
  @override
  Future<void> zetSchema(String id, Schema s) async {
    geschreven.add(id);
    await huis.zetSchema(id, s);
  }
}

void main() {
  var nu = DateTime(2026, 12, 29, 12);
  late GeheugenOpslag opslag;
  late NepClient client;
  const netfout = EvohomeFout(Fout.geenVerbinding);

  Future<EvohomeRepository> maak() async {
    final r = EvohomeRepository(opslag: opslag, client: client, nu: () => nu);
    await r.laad();
    return r;
  }

  Future<void> rust() => pumpEventQueue();

  setUp(() {
    nu = DateTime(2026, 12, 29, 12);
    opslag = GeheugenOpslag({
      'ingelogd': 'ja',
      'installatie': jsonEncode(DemoApi.huis.toJson()),
    });
    client = NepClient(DemoApi(nu: () => nu, vertraging: Duration.zero));
  });

  test('toont de cache zonder netwerk', () async {
    final a = await maak();
    await a.ververs();
    client.aanvragen = 0;
    client.fout = netfout;
    final b = await maak();
    expect(b.status!.zones, hasLength(6));
    expect(client.aanvragen, 0);
    await b.ververs();
    expect(b.fout, netfout);
    expect(b.status!.zones, hasLength(6), reason: 'oude stand blijft staan');
  });

  test('automatisch hooguit elke 5 minuten, na fouten langer', () async {
    final r = await maak();
    await r.ververs();
    await r.ververs();
    expect(client.aanvragen, 1);
    nu = nu.add(const Duration(minutes: 5));
    client.fout = netfout;
    await r.ververs();
    expect(client.aanvragen, 2);
    nu = nu.add(const Duration(minutes: 5));
    await r.ververs();
    expect(client.aanvragen, 2);
    nu = nu.add(const Duration(minutes: 5));
    await r.ververs();
    expect(client.aanvragen, 3);
  });

  test('wijziging is direct zichtbaar en gaat terug bij een fout', () async {
    final r = await maak();
    await r.ververs();
    client.fout = netfout;
    final f = r.zetZone('1', 23);
    expect(r.status!.zone('1')!.gewenst, 23);
    await expectLater(f, throwsA(netfout));
    expect(r.status!.zone('1')!.gewenst, 21);
  });

  test('een oud antwoord overschrijft een nieuwe wijziging niet', () async {
    final r = await maak();
    await r.ververs();
    client.blokkeer = Completer();
    final v = r.ververs(handmatig: true);
    await rust();
    final blok = client.blokkeer!;
    client.blokkeer = null;
    await r.zetZone('1', 23);
    blok.complete();
    await v;
    await rust();
    expect(r.status!.zone('1')!.gewenst, 23);
    expect(r.isVerversen, isFalse);
  });

  test('uitzetten en terug naar normaal', () async {
    final r = await maak();
    await r.ververs();
    await rust();
    await r.zetStand(HuisStand.uit);
    await rust();
    expect(r.status!.stand, HuisStand.uit);
    expect(r.status!.zones.every((z) => z.gewenst == 5), isTrue);
    await r.terugNaarNormaal();
    await rust();
    expect(r.status!.allesNormaal, isTrue);
  });

  group('vakantie', () {
    final einde = DateTime(2027, 1, 10, 16);

    test('regelaar houdt middernacht aan: app zet hem op tijd terug', () async {
      final r = await maak();
      final gepland = <DateTime?>[];
      r.bijVakantieEinde = (t) async => gepland.add(t);
      await r.ververs();
      await r.startVakantie(einde);
      await rust();
      expect(gepland, [einde]);
      client.vast = HuisStatus(
          opgehaald: nu,
          stand: HuisStand.vakantie,
          tot: DateTime(2027, 1, 11),
          zones: r.status!.zones);

      nu = DateTime(2027, 1, 10, 15, 50);
      await r.ververs(handmatig: true);
      expect(client.normaal, 0);

      nu = DateTime(2027, 1, 10, 16, 2);
      final achtergrond = await maak(); // los proces, zelfde opslag
      await achtergrond.ververs(handmatig: true);
      await rust();
      expect(client.normaal, 1);
      expect(achtergrond.status!.stand, HuisStand.normaal);
      expect(opslag.data['vakantieEinde'], isNull);
    });

    test('op de regelaar verlengd of beëindigd: afblijven', () {
      HuisStatus s(HuisStand st, DateTime? tot) =>
          HuisStatus(opgehaald: nu, stand: st, tot: tot, zones: const []);
      final later = einde.add(const Duration(hours: 1));
      bool voorbij(HuisStatus x) =>
          EvohomeRepository.vakantieIsVoorbij(x, einde, later);
      expect(voorbij(s(HuisStand.vakantie, DateTime(2027, 1, 11))), isTrue);
      expect(voorbij(s(HuisStand.vakantie, DateTime(2027, 1, 17))), isFalse);
      expect(voorbij(s(HuisStand.vakantie, null)), isFalse);
      expect(voorbij(s(HuisStand.normaal, null)), isFalse);
    });

    test('mislukt starten laat geen eindtijd achter', () async {
      final r = await maak();
      await r.ververs();
      client.fout = netfout;
      await expectLater(r.startVakantie(einde), throwsA(netfout));
      expect(r.vakantieEinde, isNull);
      expect(r.status!.stand, HuisStand.normaal);
    });
  });

  test('vervangen batterij is gedempt tot een nieuwe since', () async {
    final r = await maak();
    await r.ververs();
    expect(r.storingen, hasLength(3));
    final s = r.storingen.first;
    await r.batterijVervangen(s);
    expect((await maak()).storingen, hasLength(2));
    expect(r.logboek.single.zone, 'Slaapkamer');
    expect(r.logboek.single.zoneId, '3');

    client.vast = HuisStatus(
        opgehaald: nu,
        stand: HuisStand.normaal,
        zones: r.status!.zones,
        storingen: [Storing(type: s.type, zoneId: s.zoneId, sinds: nu)]);
    await r.ververs(handmatig: true);
    expect(r.storingen, hasLength(1));

    await r.batterijVervangen(r.storingen.single);
    await r.vervangenOngedaan(r.status!.storingen.single);
    expect(r.storingen, hasLength(1));
    expect(r.logboek, hasLength(1));
  });

  test('elke storing wordt één keer gemeld', () async {
    final r = await maak();
    await r.ververs();
    expect(await r.nieuwOmTeMelden(), hasLength(3));
    expect(await r.nieuwOmTeMelden(), isEmpty);
  });

  test("eerste schemawijziging bewaart eerst alle schema's", () async {
    final r = await maak();
    await r.ververs();
    await rust();
    final oud = r.schema('1')!;
    final nieuw = Schema([for (var i = 0; i < 7; i++) [const Schakelpunt(0, 10)]]);
    await r.zetSchema('1', nieuw);
    expect(client.geschreven, ['1']);
    expect(r.schema('1')!.gradenOp(nu), 10);
    final weer = await maak();
    expect(jsonEncode(weer.schemaUitKopie('1')!.toJson()), jsonEncode(oud.toJson()));
    expect(weer.schemaUitKopie('6'), isNotNull);
    await rust();
  });

  test('demo raakt de echte gegevens niet', () async {
    final r = await maak();
    await r.ververs();
    await rust();
    final voor = {...opslag.data};
    await r.zetDemo(true);
    await r.terugNaarNormaal();
    await r.batterijVervangen(r.storingen.first);
    await r.zetDemo(false);
    expect(client.normaal, 0);
    expect(opslag.data..remove('status'), voor..remove('status'));
    expect(r.storingen, hasLength(3));
  });
}
