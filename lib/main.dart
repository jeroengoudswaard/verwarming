import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'app_config.dart';
import 'services/evohome_client.dart';
import 'services/evohome_repository.dart';
import 'services/meldingen_service.dart';
import 'services/opslag.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final opslag = PrefsOpslag();
  final config = AppConfig(opslag);
  final repo =
      EvohomeRepository(opslag: opslag, client: EvohomeClient(VeiligeOpslag()));
  final meldingen = MeldingenService(opslag);
  repo.bijVakantieEinde = meldingen.planVakantieEinde;

  // Alleen lokale opslag lezen: het eerste beeld toont meteen de laatst
  // bekende stand. Het netwerk komt pas daarna.
  try {
    await Future.wait([config.laad(), repo.laad()]);
  } catch (e) {
    debugPrint('Opslag lezen: $e');
  }
  runApp(VerwarmingApp(config: config, repo: repo, meldingen: meldingen));
  unawaited(meldingen.plan());
  unawaited(config.onthoudToestelTaal(
      WidgetsBinding.instance.platformDispatcher.locales));
}
