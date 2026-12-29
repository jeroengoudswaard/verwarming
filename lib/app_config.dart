import 'package:flutter/material.dart';

import 'services/opslag.dart';

/// Instellingen van de app. Elke setter bewaart direct.
class AppConfig extends ChangeNotifier {
  final Opslag _opslag;
  ThemeMode _thema = ThemeMode.system;
  bool _meldingen = true;

  AppConfig(this._opslag);

  ThemeMode get thema => _thema;
  bool get meldingen => _meldingen;

  Future<void> laad() async {
    final d = await _opslag.alles();
    _thema = ThemeMode.values
        .firstWhere((t) => t.name == d['thema'], orElse: () => ThemeMode.system);
    _meldingen = d['meldingen'] != 'nee';
  }

  Future<void> zetThema(ThemeMode t) async {
    _thema = t;
    notifyListeners();
    await _opslag.zet('thema', t.name);
  }

  Future<void> zetMeldingen(bool aan) async {
    _meldingen = aan;
    notifyListeners();
    await _opslag.zet('meldingen', aan ? 'ja' : 'nee');
  }
}
