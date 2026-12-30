import 'package:flutter/material.dart';

import 'teksten.dart';
import 'services/opslag.dart';

/// Instellingen van de app. Elke setter bewaart direct.
class AppConfig extends ChangeNotifier {
  final Opslag _opslag;
  ThemeMode _thema = ThemeMode.system;
  AppTaal _taal = AppTaal.auto;
  bool _meldingen = true;

  AppConfig(this._opslag);

  ThemeMode get thema => _thema;
  AppTaal get taal => _taal;
  bool get meldingen => _meldingen;

  /// Null = de taal van de telefoon volgen.
  Locale? get locale => switch (_taal) {
        AppTaal.auto => null,
        AppTaal.nederlands => const Locale('nl'),
        AppTaal.engels => const Locale('en', 'GB'),
      };

  /// Teksten buiten een scherm om, uit de opgeslagen [taal]. Meldt Android op
  /// de achtergrond geen taal, dan geldt de laatst bekende ([laatst]).
  static AppStrings teksten(String? taal, List<Locale> toestel, String? laatst) {
    if (taal == AppTaal.nederlands.name) return const AppStrings(nl: true);
    if (taal == AppTaal.engels.name) return const AppStrings(nl: false);
    if (toestel.isEmpty) return AppStrings(nl: laatst == 'nl');
    return AppStrings(nl: AppStrings.kiesLocale(toestel).languageCode == 'nl');
  }

  Future<void> laad() async {
    final d = await _opslag.alles();
    _thema = ThemeMode.values
        .firstWhere((t) => t.name == d['thema'], orElse: () => ThemeMode.system);
    _taal = AppTaal.values
        .firstWhere((t) => t.name == d['taal'], orElse: () => AppTaal.auto);
    _meldingen = d['meldingen'] != 'nee';
  }

  Future<void> zetThema(ThemeMode t) async {
    _thema = t;
    notifyListeners();
    await _opslag.zet('thema', t.name);
  }

  Future<void> zetTaal(AppTaal t) async {
    _taal = t;
    notifyListeners();
    await _opslag.zet('taal', t.name);
  }

  /// Voor [teksten] op de achtergrond.
  Future<void> onthoudToestelTaal(List<Locale> toestel) => _opslag.zet(
      'taalToestel', AppStrings.kiesLocale(toestel).languageCode);

  Future<void> zetMeldingen(bool aan) async {
    _meldingen = aan;
    notifyListeners();
    await _opslag.zet('meldingen', aan ? 'ja' : 'nee');
  }
}
