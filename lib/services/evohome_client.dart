import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/models.dart';
import 'evohome_api.dart';
import 'opslag.dart';

/// Client voor de niet-officiële cloud-API van Total Connect Comfort (EMEA).
/// Alle aanroepen staan hier, zodat een wijziging bij Resideo één bestand raakt.
/// Bron van paden en velden: https://github.com/zxdavb/evohome-async
class EvohomeClient implements EvohomeApi {
  static const _host = 'https://tccna.resideo.com';
  static const _basis = '$_host/WebAPI/emea/api/v1/';
  static const _scope = 'EMEA-V1-Basic EMEA-V1-Anonymous';

  // Vaste applicatie-ID van de officiële app, voor iedereen gelijk
  // (geen persoonlijk geheim).
  static const _appId =
      '4a231089-d2b6-41bd-a5eb-16a0a422b999:1a15cdb8-42de-407b-add0-059f92c530cb';

  final http.Client _http;
  final Opslag _tokens;
  final Duration taakPauze;
  Future<String>? _tokenBezig;

  EvohomeClient(this._tokens,
      {http.Client? client, this.taakPauze = const Duration(seconds: 1)})
      : _http = client ?? http.Client();

  // ─── INLOGGEN ────────────────────────────────────────────

  /// Eenmalig met wachtwoord. Alleen de tokens worden bewaard.
  Future<void> logIn(String email, String wachtwoord) async {
    // Let op: juist deze twee sleutels hebben een hoofdletter.
    await _vraagToken({
      'grant_type': 'password',
      'scope': _scope,
      'Username': email,
      'Password': wachtwoord,
    });
  }

  Future<void> logUit() async {
    for (final k in ['access', 'verloopt', 'refresh']) {
      await _tokens.zet(k, null);
    }
  }

  Future<String> _vraagToken(Map<String, String> velden) async {
    final r = await _stuur(() => _http.post(
          Uri.parse('$_host/Auth/OAuth/Token'),
          headers: {
            'Accept': 'application/json',
            'Authorization': 'Basic ${base64Encode(utf8.encode(_appId))}',
            'Cache-Control': 'no-cache, no-store',
          },
          body: velden,
        ));
    if (r.statusCode == 400 || r.statusCode == 401) {
      if (r.body.contains('attempt_limit_exceeded')) {
        throw const EvohomeFout(FoutSoort.teDruk,
            'Te vaak geprobeerd in te loggen. Wacht een kwartier en probeer het opnieuw.');
      }
      throw EvohomeFout(
          FoutSoort.inloggen,
          velden['grant_type'] == 'password'
              ? 'E-mailadres of wachtwoord klopt niet.'
              : 'Je bent uitgelogd. Log opnieuw in.');
    }
    _controleer(r);
    final j = _json(r) as Map;
    final access = j['access_token'], refresh = j['refresh_token'];
    if (access is! String || refresh is! String) {
      throw const EvohomeFout(
          FoutSoort.server, 'Onverwacht antwoord van Resideo bij het inloggen.');
    }
    final sec = int.tryParse('${j['expires_in']}') ?? 1800;
    await _tokens.zet('refresh', refresh);
    await _tokens.zet('access', access);
    await _tokens.zet('verloopt',
        DateTime.now().toUtc().add(Duration(seconds: sec)).toIso8601String());
    return access;
  }

  /// Geldig token; gelijktijdige aanroepen delen één verversing.
  Future<String> _token({String? afgekeurd}) => _tokenBezig ??=
      _haalToken(afgekeurd).whenComplete(() => _tokenBezig = null);

  Future<String> _haalToken(String? afgekeurd) async {
    final t = await _tokens.alles();
    final access = t['access'], refresh = t['refresh'];
    final verloopt = DateTime.tryParse(t['verloopt'] ?? '');
    if (access != null &&
        access != afgekeurd &&
        verloopt != null &&
        verloopt.isAfter(DateTime.now().toUtc().add(const Duration(seconds: 30)))) {
      return access;
    }
    if (refresh == null) {
      throw const EvohomeFout(
          FoutSoort.inloggen, 'Je bent uitgelogd. Log opnieuw in.');
    }
    Map<String, String> velden(String r) =>
        {'grant_type': 'refresh_token', 'scope': _scope, 'refresh_token': r};
    try {
      return await _vraagToken(velden(refresh));
    } on EvohomeFout catch (e) {
      if (e.soort != FoutSoort.inloggen) rethrow;
      // De achtergrondcontrole kan het token net vernieuwd hebben.
      final nieuw = (await _tokens.alles())['refresh'];
      if (nieuw == null || nieuw == refresh) rethrow;
      return _vraagToken(velden(nieuw));
    }
  }

  // ─── VERZOEKEN ───────────────────────────────────────────

  Future<http.Response> _stuur(Future<http.Response> Function() f) async {
    try {
      return await f().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const EvohomeFout(FoutSoort.netwerk, 'Resideo reageert niet.');
    } on Exception {
      // SocketException, HandshakeException, ClientException.
      throw const EvohomeFout(FoutSoort.netwerk, 'Geen verbinding.');
    }
  }

  void _controleer(http.Response r) {
    if (r.statusCode < 400) return;
    if (r.statusCode == 429) {
      throw const EvohomeFout(FoutSoort.teDruk,
          'Resideo krijgt te veel aanvragen. Wacht even en probeer het opnieuw.');
    }
    throw EvohomeFout(
        FoutSoort.server, 'Resideo geeft een fout (${r.statusCode}).');
  }

  Object? _json(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } on FormatException {
      throw const EvohomeFout(
          FoutSoort.server, 'Onverwacht antwoord van Resideo.');
    }
  }

  Future<http.Response> _verzoek(String methode, String pad, [Object? body]) async {
    Future<http.Response> doe(String token) => _stuur(() {
          final uri = Uri.parse('$_basis$pad');
          final kop = {
            'Accept': 'application/json',
            'Authorization': 'bearer $token',
            if (body != null) 'Content-Type': 'application/json',
          };
          return methode == 'PUT'
              ? _http.put(uri, headers: kop, body: jsonEncode(body))
              : _http.get(uri, headers: kop);
        });
    final token = await _token();
    var r = await doe(token);
    if (r.statusCode == 401) r = await doe(await _token(afgekeurd: token));
    return r;
  }

  Future<Object?> _get(String pad) async {
    final r = await _verzoek('GET', pad);
    _controleer(r);
    return _json(r);
  }

  /// Een PUT levert een taak op; wacht tot de regelaar hem heeft uitgevoerd.
  Future<void> _put(String pad, Object body) async {
    final r = await _verzoek('PUT', pad, body);
    _controleer(r);
    if (r.body.isEmpty) return;
    Object? j = _json(r);
    if (j is List) j = j.isEmpty ? null : j.first;
    final id = j is Map ? j['id'] : null;
    if (id == null) return;
    for (var i = 0; i < 12; i++) {
      await Future<void>.delayed(taakPauze);
      final Object? t;
      try {
        t = await _get('commTasks?commTaskId=$id');
      } on EvohomeFout {
        return; // Opdracht is aangenomen; de volgende verversing toont de stand.
      }
      final staat = t is Map ? t['state'] : null;
      if (staat == 'Succeeded') return;
      if (staat == 'Failed') {
        throw const EvohomeFout(
            FoutSoort.server, 'De regelaar heeft de wijziging niet uitgevoerd.');
      }
    }
  }

  static String _utc(DateTime t) =>
      '${t.toUtc().toIso8601String().split('.').first}Z';

  // ─── EVOHOME ─────────────────────────────────────────────

  @override
  Future<Installatie> installatie() async {
    final gebruiker = await _get('userAccount') as Map;
    final j = await _get(
        'location/installationInfo?userId=${gebruiker['userId']}&includeTemperatureControlSystems=True');
    final inst = Installatie.vanApi(j as List);
    if (inst == null) {
      throw const EvohomeFout(
          FoutSoort.server, 'Geen Evohome gevonden bij dit account.');
    }
    return inst;
  }

  @override
  Future<HuisStatus> status(Installatie inst) async {
    final j = await _get(
        'location/${inst.locatieId}/status?includeTemperatureControlSystems=True');
    final s = HuisStatus.vanApi((j as Map).cast<String, dynamic>(),
        systeemId: inst.systeemId, opgehaald: DateTime.now());
    if (s == null) {
      throw const EvohomeFout(FoutSoort.server,
          'Regelaar niet gevonden. Ververs de indeling via Meer.');
    }
    return s;
  }

  Future<void> _zetModus(Installatie inst, String modus, DateTime? tot) =>
      _put('temperatureControlSystem/${inst.systeemId}/mode', {
        'systemMode': modus,
        'permanent': tot == null,
        if (tot != null) 'timeUntil': _utc(tot),
      });

  @override
  Future<void> zetStand(Installatie inst, HuisStand stand, {DateTime? tot}) {
    final naam = inst.apiNaamVoor(stand);
    if (naam == null) {
      throw const EvohomeFout(
          FoutSoort.server, 'Je Evohome kent deze stand niet.');
    }
    return _zetModus(inst, naam, tot);
  }

  @override
  Future<void> terugNaarNormaal(Installatie inst) async {
    if (inst.standen.contains('AutoWithReset')) {
      return _zetModus(inst, 'AutoWithReset', null);
    }
    await zetStand(inst, HuisStand.normaal);
    for (final z in (await status(inst)).afwijkend) {
      await volgSchema(z.id);
    }
  }

  @override
  Future<void> zetZone(String zoneId, double graden, {DateTime? tot}) =>
      _put('temperatureZone/$zoneId/heatSetpoint', {
        'setpointMode':
            (tot == null ? ZoneStand.blijvend : ZoneStand.tijdelijk).api,
        'heatSetpointValue': graden,
        if (tot != null) 'timeUntil': _utc(tot),
      });

  @override
  Future<void> volgSchema(String zoneId) => _put(
      'temperatureZone/$zoneId/heatSetpoint',
      {'setpointMode': ZoneStand.schema.api});

  @override
  Future<Schema?> schema(String zoneId) async {
    final r = await _verzoek('GET', 'temperatureZone/$zoneId/schedule');
    if (r.statusCode == 404 || r.body.contains('ScheduleNotFound')) return null;
    _controleer(r);
    final s = Schema.fromJson((_json(r) as Map).cast<String, dynamic>());
    return s.isLeeg ? null : s;
  }

  @override
  Future<void> zetSchema(String zoneId, Schema schema) =>
      _put('temperatureZone/$zoneId/schedule', schema.toJson());
}
