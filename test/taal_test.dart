import 'dart:convert';
import 'dart:io';

import 'package:evohome_app/app.dart';
import 'package:evohome_app/app_config.dart';
import 'package:evohome_app/models/models.dart';
import 'package:evohome_app/services/demo_api.dart';
import 'package:evohome_app/services/evohome_api.dart';
import 'package:evohome_app/services/evohome_client.dart';
import 'package:evohome_app/services/evohome_repository.dart';
import 'package:evohome_app/services/meldingen_service.dart';
import 'package:evohome_app/services/opslag.dart';
import 'package:evohome_app/teksten.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const nl = AppStrings(nl: true), en = AppStrings(nl: false);

/// Woorden die in een Engelse tekst niet horen voor te komen.
final _nederlands = RegExp(
    r"\b(de|het|een|en|van|naar|tot|niet|nog|geen|je|uit|aan|dag|zet|kies|"
    r"verwarming|vakantie|batterij|batterijen|schema|schema's|terug|normaal|"
    r"meldingen|instellen|annuleren|opslaan|wijzigen|toevoegen|klaar|meer|thuis|"
    r"weergave|systeem|woonkamer|slaapkamer|keuken|badkamer|werkkamer|"
    r"maandag|dinsdag|woensdag|donderdag|vrijdag|zaterdag|zondag|januari|december\s+om)\b",
    caseSensitive: false);

void main() {
  final nu = DateTime(2026, 12, 29, 12);

  setUpAll(() async {
    final l = FontLoader('Roboto');
    for (final n in ['Regular', 'Medium', 'Bold', 'ExtraBold']) {
      l.addFont(Future.value(ByteData.sublistView(
          File('assets/fonts/Roboto-$n.ttf').readAsBytesSync())));
    }
    await l.load();
  });

  Future<(EvohomeRepository, GeheugenOpslag)> start(WidgetTester t,
      {List<Locale> toestel = const [Locale('en', 'US')],
      Map<String, String> begin = const {'demo': 'ja'},
      double schaal = 1,
      Size maat = const Size(360, 740)}) async {
    t.view.physicalSize = maat;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher
      ..localesTestValue = toestel
      ..textScaleFactorTestValue = schaal;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final opslag = GeheugenOpslag(begin);
    final config = AppConfig(opslag);
    final repo = EvohomeRepository(
        opslag: opslag,
        client: EvohomeClient(GeheugenOpslag()),
        nu: () => nu,
        maakDemo: () => DemoApi(nu: () => nu, vertraging: Duration.zero));
    await config.laad();
    await repo.laad();
    await t.pumpWidget(VerwarmingApp(
        config: config, repo: repo, meldingen: MeldingenService(opslag)));
    await t.pumpAndSettle();
    return (repo, opslag);
  }

  Future<void> tik(WidgetTester t, String tekst) async {
    final f = find.text(tekst).last;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  group('auto', () {
    test('nl en nl-BE geven Nederlands, al het andere Engels', () {
      bool isNl(List<Locale>? l) => AppStrings.kiesLocale(l).languageCode == 'nl';
      expect(isNl(const [Locale('nl', 'NL')]), isTrue);
      expect(isNl(const [Locale('nl', 'BE')]), isTrue);
      expect(isNl(const [Locale('en', 'US')]), isFalse);
      expect(isNl(const [Locale('de'), Locale('nl')]), isFalse);
      expect(isNl(const []), isFalse);
      expect(isNl(null), isFalse);
    });

    test('achtergrond: instelling, dan telefoon, dan laatst bekende', () {
      bool isNl(String? taal, List<Locale> l, [String? laatst]) =>
          AppConfig.teksten(taal, l, laatst).nl;
      expect(isNl('nederlands', const [Locale('en')]), isTrue);
      expect(isNl('engels', const [Locale('nl')]), isFalse);
      expect(isNl('auto', const [Locale('nl')]), isTrue);
      expect(isNl(null, const [Locale('fr')], 'nl'), isFalse);
      expect(isNl(null, const [], 'nl'), isTrue);
      expect(isNl(null, const []), isFalse);
    });

    testWidgets('volgt een wijziging van de systeemtaal direct', (t) async {
      await start(t, toestel: const [Locale('nl', 'NL')]);
      expect(find.text('Terug naar normaal'), findsOneWidget);
      t.platformDispatcher.localesTestValue = const [Locale('fr')];
      await t.pumpAndSettle();
      expect(find.text('Back to normal'), findsOneWidget);
      expect(find.text('Living room'), findsOneWidget);
    });

    testWidgets('keuze in Meer gaat voor en wordt bewaard', (t) async {
      final (_, opslag) = await start(t);
      await tik(t, 'More');
      await tik(t, 'Nederlands');
      expect(find.text('Meer'), findsWidgets);
      expect(opslag.data['taal'], 'nederlands');
      await tik(t, 'Auto');
      expect(find.text('More'), findsWidgets);
    });
  });

  group('ruimtes', () {
    test('beide richtingen, hoofdletters en volgnummer', () {
      for (final (a, b) in [
        ('Woonkamer', 'Living room'), ('Slaapkamer', 'Bedroom'),
        ('Keuken', 'Kitchen'), ('Badkamer', 'Bathroom'),
        ('Werkkamer', 'Study'), ('Hal', 'Hall'), ('Zolder', 'Attic'),
      ]) {
        expect(en.ruimte(a), b);
        expect(nl.ruimte(b), a);
        expect(nl.ruimte(a), a);
        expect(en.ruimte(b), b);
      }
      expect(en.ruimte('slaapkamer 2'), 'Bedroom 2');
      expect(nl.ruimte('LIVING ROOM'), 'Woonkamer');
      expect(nl.ruimte('Bedroom2'), 'Slaapkamer2');
    });

    test('onbekende namen blijven gelijk', () {
      for (final n in ['Kamer Tim', 'Slaapkamer Tim', 'Halfweg', '12', '']) {
        expect(en.ruimte(n), n);
        expect(nl.ruimte(n), n);
      }
    });

    test('eigen naam gaat voor, leeg is automatisch', () {
      const e = ZoneNamen(en: 'Lounge');
      expect(en.zone('Woonkamer', eigen: e), 'Lounge');
      expect(nl.zone('Woonkamer', eigen: e), 'Woonkamer');
      expect(en.zone(null), 'System');
    });

    test('eigen namen overleven een herstart', () async {
      final opslag = GeheugenOpslag({
        'installatie': jsonEncode(DemoApi.huis.toJson()),
      });
      EvohomeRepository maak() => EvohomeRepository(
          opslag: opslag, client: EvohomeClient(GeheugenOpslag()));
      final r = maak();
      await r.laad();
      await r.zetNamen('1', const ZoneNamen(nl: 'Zitkamer', en: 'Lounge'));
      final r2 = maak();
      await r2.laad();
      expect(r2.zoneNaam(nl, '1'), 'Zitkamer');
      expect(r2.zoneNaam(en, '1'), 'Lounge');
      expect(r2.zoneNaam(en, '2'), 'Kitchen');
      expect(r2.installatie!.zone('1')!.naam, 'Woonkamer');
    });

    test('logboek: oude regel ongewijzigd, nieuwe vertaald', () async {
      final r = EvohomeRepository(
          opslag: GeheugenOpslag({
            'logboek': '[{"zone":"Keuken","type":"X","op":"2026-12-01T10:00:00.000"}]'
          }),
          client: EvohomeClient(GeheugenOpslag()));
      await r.laad();
      expect(r.logboekNaam(en, r.logboek.single), 'Keuken');
      expect(r.logboek.single.toJson().containsKey('zoneId'), isFalse);
      final v = Vervanging(zone: 'Keuken', zoneId: '2', type: 'X', op: nu);
      expect(r.logboekNaam(en, Vervanging.fromJson(v.toJson())), 'Kitchen');
    });
  });

  test('Engelse storingen, fouten, datums en getallen', () {
    Storing s(String type) => Storing(type: type, zoneId: '1', sinds: nu);
    expect(en.storingLang(s('TempZoneActuatorLowBattery')),
        'Radiator valve: battery almost empty');
    expect(en.storingKort(s('TempZoneSensorLowBattery')), 'replace battery');
    expect(en.storingKort(s('TempZoneActuatorCommunicationLost')), 'no connection');
    for (final type in [
      'TempZoneActuatorLowBattery', 'TempZoneSensorLowBattery',
      'TempZoneActuatorCommunicationLost', 'TempZoneSensorCommunicationLost',
      'GatewayCommunicationLost', 'BoilerCommunicationLost',
      'BoilerServiceRequired', 'BoilerInternalFault', 'ChValveCommunicationLost',
    ]) {
      expect(en.storingLang(s(type)), isNot(type));
      expect(en.storingLang(s(type)), isNot(contains(_nederlands)));
    }
    expect(en.storingLang(s('IetsNieuws')), 'IetsNieuws');
    for (final f in Fout.values) {
      final e = EvohomeFout(f, status: 500);
      expect(en.fout(e), isNot(contains(_nederlands)));
      expect(en.fout(e), isNot(nl.fout(e)));
    }
    expect(en.graden(20.5), '20.5°');
    expect(en.momentTekst(DateTime(2027, 1, 10, 16), nu),
        'Sunday 10 January 2027, 16:00');
    expect(en.momentTekst(DateTime(2026, 12, 30, 7), nu), 'tomorrow 07:00');
  });

  testWidgets('geen Nederlands over op de Engelse schermen', (t) async {
    final (repo, _) = await start(t);
    void controleer(String waar) {
      for (final w in t.widgetList<RichText>(find.byType(RichText))) {
        final s = w.text.toPlainText();
        if (s == 'Nederlands' || s.startsWith('In Evohome: ')) continue;
        expect(s, isNot(contains(_nederlands)), reason: waar);
      }
    }

    Future<void> sluit() async {
      await t.tapAt(const Offset(5, 5));
      await t.pumpAndSettle();
    }

    Future<void> terug() async {
      await t.pageBack();
      await t.pumpAndSettle();
    }

    controleer('Thuis');
    await tik(t, 'Normal');
    controleer('systeemstand');
    await sluit();
    await tik(t, 'Holiday');
    controleer('vakantie');
    await tik(t, 'Date');
    controleer('datumkiezer');
    await tik(t, 'Cancel');
    await sluit();
    await t.drag(find.text('Bedroom'), const Offset(0, 600));
    await t.pumpAndSettle();
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    controleer('uitzetten');
    await tik(t, 'Turn off');
    controleer('uit');
    await tik(t, 'Back to normal');
    await tik(t, 'Living room');
    controleer('zone');
    await sluit();
    await tik(t, 'Status');
    controleer('Status');
    await tik(t, 'I replaced the battery');
    controleer('vervangen');
    expect(repo.logboek, hasLength(1));
    await tik(t, 'More');
    controleer('Meer');
    await tik(t, 'Replaced batteries');
    controleer('logboek');
    await terug();
    await tik(t, 'Zone names');
    controleer('namen');
    await terug();
    await tik(t, 'Schedules');
    controleer("schema's");
    await tik(t, 'Kitchen');
    controleer('schema');
    await tik(t, 'from 06:30');
    controleer('moment');
  });

  testWidgets('eigen naam invullen', (t) async {
    final (repo, _) = await start(t);
    await tik(t, 'More');
    await tik(t, 'Zone names');
    await tik(t, 'Living room');
    await t.enterText(find.byType(TextFormField).last, ' Lounge ');
    await tik(t, 'Save');
    expect(find.text('Lounge'), findsOneWidget);
    expect(repo.zoneNaam(nl, '1'), 'Woonkamer');
  });

  testWidgets('Engels inlogscherm', (t) async {
    await start(t, begin: const {});
    expect(find.text('Log in to your Evohome'), findsOneWidget);
    await tik(t, 'Log in');
    expect(find.text('Enter your email address and password.'), findsOneWidget);
  });

  testWidgets('Engels past op een smalle telefoon met grote letters', (t) async {
    await start(t, schaal: 2, maat: const Size(320, 640));
    for (final tab in ['Status', 'More', 'Home']) {
      await tik(t, tab);
    }
    await tik(t, 'More');
    await tik(t, 'Zone names');
    await tik(t, 'Living room');
    expect(find.text('Save'), findsOneWidget);
  });
}
