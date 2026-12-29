import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Eenvoudige tekstopslag. Bewust zonder geheugencache (SharedPreferencesAsync):
/// de achtergrondcontrole draait los van de app en schrijft dezelfde sleutels.
abstract interface class Opslag {
  Future<Map<String, String>> alles();

  /// [waarde] null verwijdert de sleutel.
  Future<void> zet(String sleutel, String? waarde);
}

class PrefsOpslag implements Opslag {
  final _p = SharedPreferencesAsync();

  @override
  Future<Map<String, String>> alles() async => {
        for (final e in (await _p.getAll()).entries)
          if (e.value is String) e.key: e.value as String
      };

  @override
  Future<void> zet(String sleutel, String? waarde) =>
      waarde == null ? _p.remove(sleutel) : _p.setString(sleutel, waarde);
}

/// Versleutelde opslag (Android Keystore) voor de toegangstokens.
class VeiligeOpslag implements Opslag {
  static const _s = FlutterSecureStorage();

  @override
  Future<Map<String, String>> alles() => _s.readAll();

  @override
  Future<void> zet(String sleutel, String? waarde) => waarde == null
      ? _s.delete(key: sleutel)
      : _s.write(key: sleutel, value: waarde);
}

/// Voor tests.
class GeheugenOpslag implements Opslag {
  final Map<String, String> data;
  GeheugenOpslag([Map<String, String>? begin]) : data = {...?begin};

  @override
  Future<Map<String, String>> alles() async => {...data};

  @override
  Future<void> zet(String sleutel, String? waarde) async {
    if (waarde == null) {
      data.remove(sleutel);
    } else {
      data[sleutel] = waarde;
    }
  }
}
