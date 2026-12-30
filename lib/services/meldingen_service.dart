import 'dart:io';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:workmanager/workmanager.dart';

import '../app_config.dart';
import '../teksten.dart';
import '../models/models.dart';
import 'evohome_api.dart';
import 'evohome_client.dart';
import 'evohome_repository.dart';
import 'opslag.dart';

const _taakControle = 'controle';
const _taakVakantie = 'vakantie-einde';

/// Startpunt van de achtergrondtaken; Android roept dit aan buiten de app om.
@pragma('vm:entry-point')
void achtergrond() {
  Workmanager().executeTask((taak, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    final opslag = PrefsOpslag();
    final repo = EvohomeRepository(
        opslag: opslag, client: EvohomeClient(VeiligeOpslag()));
    return MeldingenService(opslag).controleer(repo);
  });
}

/// Achtergrondcontrole (ongeveer twee keer per dag) en telefoonmeldingen.
class MeldingenService {
  final Opslag opslag;
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _klaar = false;

  MeldingenService(this.opslag);

  static bool get ondersteund => Platform.isAndroid;

  /// Teksten voor meldingen: de keuze in Meer, anders de taal van de telefoon.
  /// Op de achtergrond is er geen scherm om die van over te nemen.
  Future<AppStrings> _teksten() async {
    final d = await opslag.alles();
    return AppConfig.teksten(
        d['taal'], PlatformDispatcher.instance.locales, d['taalToestel']);
  }

  Future<void> _init() async {
    if (_klaar) return;
    await _plugin.initialize(
        settings: const InitializationSettings(
            android: AndroidInitializationSettings('ic_melding')));
    _klaar = true;
  }

  /// Bij het starten van de app. Android bepaalt het precieze tijdstip.
  Future<void> plan() async {
    if (!ondersteund) return;
    try {
      await Workmanager().initialize(achtergrond);
      await Workmanager().registerPeriodicTask(
        _taakControle,
        _taakControle,
        frequency: const Duration(hours: 12),
        initialDelay: const Duration(hours: 1),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('Achtergrondcontrole plannen: $e');
    }
  }

  /// Extra controle vlak na het einde van de vakantie (zie
  /// [EvohomeRepository.vakantieIsVoorbij]).
  Future<void> planVakantieEinde(DateTime? einde) async {
    if (!ondersteund) return;
    try {
      if (einde == null) {
        await Workmanager().cancelByUniqueName(_taakVakantie);
        return;
      }
      final wacht = einde.difference(DateTime.now()) + const Duration(minutes: 2);
      await Workmanager().registerOneOffTask(
        _taakVakantie,
        _taakVakantie,
        initialDelay: wacht.isNegative ? Duration.zero : wacht,
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.replace,
        backoffPolicy: BackoffPolicy.linear,
        backoffPolicyDelay: const Duration(minutes: 10),
      );
    } catch (e) {
      debugPrint('Einde vakantie plannen: $e');
    }
  }

  Future<bool> vraagToestemming() async {
    if (!ondersteund) return false;
    try {
      await _init();
      return await _plugin
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.requestNotificationsPermission() ??
          true;
    } catch (e) {
      debugPrint('Toestemming meldingen: $e');
      return false;
    }
  }

  Future<void> toon(int id, String titel, String tekst) async {
    await _init();
    final tx = await _teksten();
    await _plugin.show(
      id: id,
      title: titel,
      body: tekst,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'storingen',
          tx.batterijenEnStoringen,
          channelDescription: tx.kanaalUitleg,
          importance: Importance.high,
          priority: Priority.high,
          color: const Color(0xFFFF8A3D),
        ),
      ),
    );
  }

  /// Geeft false als Android het later opnieuw moet proberen.
  Future<bool> controleer(EvohomeRepository repo) async {
    await repo.laad();
    if (!repo.ingelogd || repo.demo) return true;
    await repo.ververs(handmatig: true); // beëindigt zo nodig ook de vakantie
    final instellingen = await opslag.alles();
    final tx = await _teksten();
    final aan = instellingen['meldingen'] != 'nee';
    final fout = repo.fout;
    if (fout != null) {
      if (fout.soort != FoutSoort.inloggen) return false;
      // Anders zouden de batterijmeldingen ongemerkt stoppen.
      if (aan && instellingen['uitgelogdGemeld'] != 'ja') {
        await opslag.zet('uitgelogdGemeld', 'ja');
        await toon(1, tx.logOpnieuwIn, tx.uitgelogdMelding);
      }
      return true;
    }
    await opslag.zet('uitgelogdGemeld', null);
    if (!aan) return true;
    for (final Storing s in await repo.nieuwOmTeMelden()) {
      await toon(
          s.sleutel.hashCode & 0x7fffffff,
          '${repo.zoneNaam(tx, s.zoneId)}: ${tx.storingKort(s)}',
          tx.storingLang(s));
    }
    return true;
  }
}
