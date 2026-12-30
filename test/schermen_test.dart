import 'dart:io';

import 'package:evohome_app/app.dart';
import 'package:evohome_app/app_config.dart';
import 'package:evohome_app/services/demo_api.dart';
import 'package:evohome_app/services/evohome_client.dart';
import 'package:evohome_app/services/evohome_repository.dart';
import 'package:evohome_app/services/meldingen_service.dart';
import 'package:evohome_app/services/opslag.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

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

  Future<EvohomeRepository> start(WidgetTester t,
      {bool demo = true, double schaal = 1, Size maat = const Size(360, 740)}) async {
    t.view.physicalSize = maat;
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = schaal;
    t.platformDispatcher.localesTestValue = const [Locale('nl', 'NL')];
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final opslag = GeheugenOpslag({if (demo) 'demo': 'ja'});
    final repo = EvohomeRepository(
        opslag: opslag,
        client: EvohomeClient(GeheugenOpslag()),
        nu: () => nu,
        maakDemo: () => DemoApi(nu: () => nu, vertraging: Duration.zero));
    await repo.laad();
    await t.pumpWidget(VerwarmingApp(
        config: AppConfig(opslag),
        repo: repo,
        meldingen: MeldingenService(opslag)));
    await t.pumpAndSettle();
    return repo;
  }

  testWidgets('Thuis: meldingen, status, knoppen, zones', (t) async {
    await start(t);
    expect(find.text('3 meldingen'), findsOneWidget);
    expect(find.text('Volgt het schema, Zolder wijkt af'), findsOneWidget);
    expect(find.text('Terug naar normaal'), findsOneWidget);
    expect(find.text('tot 22:30'), findsWidgets);
    expect(find.text('20,5°'), findsOneWidget);
  });

  testWidgets('uitzetten vraagt bevestiging, terug naar normaal niet', (t) async {
    await start(t);
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    expect(find.text('Verwarming uitzetten?'), findsOneWidget);
    await t.tap(find.text('Uitzetten'));
    await t.pumpAndSettle();
    expect(find.text('Alleen antivorst, het schema staat stil'), findsOneWidget);
    await t.tap(find.text('Terug naar normaal'));
    await t.pumpAndSettle();
    expect(find.text('Alles is normaal'), findsOneWidget);
    expect(find.text('Alle zones volgen het schema'), findsOneWidget);
  });

  testWidgets('vakantie starten', (t) async {
    await start(t);
    await t.tap(find.text('Vakantie'));
    await t.pumpAndSettle();
    expect(find.textContaining('5 januari 2027 om 16:00'), findsOneWidget);
    await t.tap(find.text('Vakantie starten'));
    await t.pumpAndSettle();
    expect(find.text('Tot dinsdag 5 januari 2027, 16:00'), findsOneWidget);
    expect(find.text('Tijd wijzigen'), findsOneWidget);
  });

  testWidgets('zone aanpassen', (t) async {
    final repo = await start(t);
    await t.tap(find.text('Woonkamer').last);
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.add));
    await t.pump();
    await t.tap(find.text('Instellen op 21,5°'));
    await t.pumpAndSettle();
    expect(repo.status!.zone('1')!.gewenst, 21.5);
    expect(repo.status!.zone('1')!.tot, DateTime(2026, 12, 29, 22, 30));
    expect(find.text('aangepast tot 22:30'), findsOneWidget);
  });

  testWidgets('batterij vervangen en ongedaan maken', (t) async {
    final repo = await start(t);
    await t.tap(find.text('Status'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ik heb de batterij vervangen').first);
    await t.pumpAndSettle();
    expect(repo.storingen, hasLength(2));
    await t.tap(find.text('Ongedaan maken'));
    await t.pumpAndSettle();
    expect(repo.storingen, hasLength(3));
  });

  testWidgets('schema wijzigen en opslaan', (t) async {
    final repo = await start(t);
    await t.tap(find.text('Meer'));
    await t.pumpAndSettle();
    await t.tap(find.text("Schema's"));
    await t.pumpAndSettle();
    await t.tap(find.text('Keuken'));
    await t.pumpAndSettle();
    await t.tap(find.text('vanaf 06:30'));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.add).last);
    await t.pump();
    await t.tap(find.text('Klaar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Schema opslaan'));
    await t.pumpAndSettle();
    expect(repo.schema('2')!.gradenOp(nu), 20.0);
    expect(find.text('Schema opslaan'), findsNothing);
  });

  testWidgets('zonder account: inloggen, met demo als uitweg', (t) async {
    await start(t, demo: false);
    expect(find.text('Inloggen bij je Evohome'), findsOneWidget);
    await t.tap(find.text('Inloggen'));
    await t.pump();
    expect(find.text('Vul je e-mailadres en wachtwoord in.'), findsOneWidget);
    await t.ensureVisible(find.text('Eerst rondkijken in de demo'));
    await t.tap(find.text('Eerst rondkijken in de demo'));
    await t.pumpAndSettle();
    expect(find.text('Woonkamer'), findsOneWidget);
  });

  testWidgets('past op een smalle telefoon met grote letters', (t) async {
    // Een overloop laat de test vanzelf mislukken.
    await start(t, schaal: 2, maat: const Size(320, 640));
    for (final tab in ['Status', 'Meer', 'Thuis']) {
      await t.tap(find.text(tab).last);
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Normaal'));
    await t.pumpAndSettle();
    await t.tap(find.text('Vakantie').last);
    await t.pumpAndSettle();
    await t.tapAt(const Offset(5, 5));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('Zolder'), 150,
        scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Zolder'));
    await t.pumpAndSettle();
    expect(find.text('Hoe lang?'), findsOneWidget);
  });
}
