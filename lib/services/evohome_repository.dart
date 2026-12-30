import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../models/models.dart';
import '../teksten.dart';
import 'demo_api.dart';
import 'evohome_api.dart';
import 'evohome_client.dart';
import 'opslag.dart';

/// Eén bron voor alle schermen: eerst de cache, daarna verversen.
/// Wijzigingen zijn meteen zichtbaar en gaan terug als ze mislukken.
class EvohomeRepository extends ChangeNotifier {
  static const verversElke = Duration(minutes: 5);

  final Opslag opslag;
  final EvohomeClient client;
  final DateTime Function() nu;
  final EvohomeApi Function() _maakDemo;
  EvohomeApi? _demoApi;

  /// Laat de app een achtergrondtaak plannen (of afzeggen bij null).
  Future<void> Function(DateTime? einde)? bijVakantieEinde;

  EvohomeRepository({
    required this.opslag,
    required this.client,
    this.nu = DateTime.now,
    EvohomeApi Function()? maakDemo,
  }) : _maakDemo = maakDemo ?? DemoApi.new;

  bool _ingelogd = false;
  bool _demo = false;
  String _email = '';
  Installatie? _inst;
  HuisStatus? _status;
  Map<String, Schema> _schemas = {};
  Set<String> _gedempt = {};
  List<Vervanging> _logboek = [];
  Map<String, ZoneNamen> _zoneNamen = {};
  DateTime? _vakantieEinde;
  String? _schemaKopie;
  DateTime? _schemaKopieOp;

  bool _verversen = false;
  EvohomeFout? _fout;
  int _mislukt = 0;
  DateTime? _laatstePoging;
  int _lopend = 0; // wijzigingen die nog onderweg zijn
  int _versie = 0; // telt op bij elke wijziging
  Future<void>? _schemasBezig;

  bool get ingelogd => _ingelogd || _demo;
  bool get demo => _demo;
  String get email => _email;
  Installatie? get installatie => _inst;
  HuisStatus? get status => _status;
  bool get isVerversen => _verversen;
  EvohomeFout? get fout => _fout;
  List<Vervanging> get logboek => _logboek;
  DateTime? get vakantieEinde => _vakantieEinde;
  DateTime? get schemaKopieOp => _schemaKopieOp;
  Schema? schema(String zoneId) => _schemas[zoneId];
  EvohomeApi get _api => _demo ? (_demoApi ??= _maakDemo()) : client;

  /// Storingen die de gebruiker nog niet heeft afgehandeld.
  List<Storing> get storingen => [
        for (final s in _status?.storingen ?? const <Storing>[])
          if (!_gedempt.contains(s.sleutel)) s
      ];

  /// Naam zoals in Evohome, null voor het systeem zelf.
  String? _evohomeNaam(String? id) => id == null ? null : _inst?.zone(id)?.naam;

  ZoneNamen? eigenNamen(String? id) => _zoneNamen[id];

  /// Naam om te tonen, in de taal van [tx].
  String zoneNaam(AppStrings tx, String? id) =>
      tx.zone(_evohomeNaam(id), eigen: eigenNamen(id));

  String logboekNaam(AppStrings tx, Vervanging v) =>
      v.zoneId == null && v.zone.isNotEmpty
          ? v.zone
          : tx.zone(v.zone, eigen: eigenNamen(v.zoneId));

  /// Alleen in deze app; gaat nooit naar Evohome.
  Future<void> zetNamen(String id, ZoneNamen n) async {
    _zoneNamen = {..._zoneNamen, id: n};
    notifyListeners();
    await _bewaar('zoneNamen',
        jsonEncode({for (final e in _zoneNamen.entries) e.key: e.value.toJson()}));
  }

  // ─── OPSTARTEN ───────────────────────────────────────────

  /// Leest de laatst bekende stand. Doet niets op het netwerk.
  Future<void> laad() async {
    final d = await opslag.alles();
    T? lees<T>(String k, T Function(Object? j) f) {
      final v = d[k];
      if (v == null) return null;
      try {
        return f(jsonDecode(v));
      } catch (e) {
        debugPrint('Cache $k onleesbaar: $e');
        return null;
      }
    }

    Json obj(Object? j) => (j as Map).cast<String, dynamic>();
    _ingelogd = d['ingelogd'] == 'ja';
    _demo = d['demo'] == 'ja';
    _email = d['email'] ?? '';
    if (_demo) return;
    _inst = lees('installatie', (j) => Installatie.fromJson(obj(j)));
    _status = lees('status', (j) => HuisStatus.fromJson(obj(j)));
    _schemas = lees('schemas', _leesSchemas) ?? {};
    _gedempt = lees('gedempt', (j) => (j as List).cast<String>().toSet()) ?? {};
    _logboek = lees('logboek',
            (j) => [for (final v in j as List) Vervanging.fromJson(obj(v))]) ??
        [];
    _zoneNamen = lees(
            'zoneNamen',
            (j) => {
                  for (final e in obj(j).entries)
                    e.key: ZoneNamen.fromJson(obj(e.value))
                }) ??
        {};
    _vakantieEinde = leesTijd(d['vakantieEinde']);
    _schemaKopie = d['schemaKopie'];
    _schemaKopieOp = leesTijd(d['schemaKopieOp']);
  }

  static Map<String, Schema> _leesSchemas(Object? j) => {
        for (final e in (j as Map).entries)
          e.key as String:
              Schema.fromJson((e.value as Map).cast<String, dynamic>())
      };

  static String _schrijfSchemas(Map<String, Schema> s) =>
      jsonEncode({for (final e in s.entries) e.key: e.value.toJson()});

  Future<void> _bewaar(String sleutel, String? waarde) async {
    if (_demo) return;
    try {
      await opslag.zet(sleutel, waarde);
    } catch (e) {
      debugPrint('Bewaren $sleutel: $e');
    }
  }

  // ─── ACCOUNT ─────────────────────────────────────────────

  Future<void> logIn(String email, String wachtwoord) async {
    await client.logIn(email, wachtwoord);
    final inst = await client.installatie();
    if (_demo) await zetDemo(false);
    _inst = inst;
    _ingelogd = true;
    _email = email;
    _fout = null;
    _mislukt = 0;
    await _bewaar('installatie', jsonEncode(inst.toJson()));
    await _bewaar('email', email);
    await _bewaar('ingelogd', 'ja');
    notifyListeners();
    await ververs(handmatig: true);
  }

  Future<void> logUit() async {
    await client.logUit();
    for (final k in [
      'ingelogd', 'email', 'installatie', 'status', 'schemas', 'gedempt',
      'gemeld', 'vakantieEinde',
    ]) {
      await _bewaar(k, null);
    }
    _ingelogd = false;
    _email = '';
    _wisGeheugen();
    notifyListeners();
  }

  void _wisGeheugen() {
    _versie++;
    _inst = null;
    _status = null;
    _schemas = {};
    _gedempt = {};
    _vakantieEinde = null;
    _fout = null;
    _mislukt = 0;
    _laatstePoging = null;
  }

  Future<void> zetDemo(bool aan) async {
    if (_demo == aan) return;
    await opslag.zet('demo', aan ? 'ja' : null);
    _wisGeheugen();
    _demo = aan;
    _demoApi = null;
    _logboek = [];
    _zoneNamen = {};
    if (!aan) await laad();
    notifyListeners();
    if (ingelogd) await ververs(handmatig: true);
  }

  // ─── VERVERSEN ───────────────────────────────────────────

  /// Automatisch hooguit elke 5 minuten, en na fouten steeds langer wachten.
  bool get _magAutomatisch {
    final l = _laatstePoging;
    if (l == null) return true;
    final wacht = verversElke * (1 << _mislukt.clamp(0, 4));
    // 5 s speling: de timer van 5 minuten tikt anders net te vroeg.
    return nu().difference(l) >= wacht - const Duration(seconds: 5);
  }

  Future<void> ververs({bool handmatig = false}) async {
    if (!ingelogd || _verversen || (!handmatig && !_magAutomatisch)) return;
    _verversen = true;
    _laatstePoging = nu();
    final versie = _versie;
    notifyListeners();
    try {
      final api = _api;
      var inst = _inst ?? await api.installatie();
      var s = await api.status(inst);
      // Een zone die we niet kennen: de indeling is veranderd.
      if (s.zones.any((z) => inst.zone(z.id) == null)) {
        inst = await api.installatie();
        s = await api.status(inst);
      }
      if (versie != _versie || _lopend > 0) return;
      _inst = inst;
      _status = s;
      _fout = null;
      _mislukt = 0;
      await _bewaar('installatie', jsonEncode(inst.toJson()));
      await _bewaar('status', jsonEncode(s.toJson()));
      await _ruimDempingOp();
    } on EvohomeFout catch (e) {
      if (versie == _versie) {
        _fout = e;
        _mislukt++;
      }
    } catch (e) {
      debugPrint('Verversen: $e');
      if (versie == _versie) {
        _fout = const EvohomeFout(Fout.onverwacht);
        _mislukt++;
      }
    } finally {
      _verversen = false;
      notifyListeners();
    }
    // Tijdens het ophalen is er iets gewijzigd: dit antwoord is verouderd.
    if (versie != _versie) {
      if (_lopend == 0) await ververs(handmatig: true);
      return;
    }
    if (_fout != null) return;
    if (_schemas.isEmpty) unawaited(laadSchemas());
    await _bewaakVakantie();
  }

  /// Indeling (zones, namen, standen) en schema's opnieuw ophalen.
  Future<void> verversIndeling() async {
    final inst = await _api.installatie();
    _inst = inst;
    await _bewaar('installatie', jsonEncode(inst.toJson()));
    notifyListeners();
    await laadSchemas();
    await ververs(handmatig: true);
  }

  // ─── WIJZIGEN ────────────────────────────────────────────

  Future<void> _wijzig(HuisStatus Function(HuisStatus s) zoals,
      Future<void> Function(EvohomeApi api, Installatie inst) doe) async {
    final oud = _status, inst = _inst;
    if (oud == null || inst == null) return;
    _versie++;
    _lopend++;
    final mijn = _versie;
    _status = zoals(oud);
    notifyListeners();
    try {
      await doe(_api, inst);
    } catch (e) {
      // Alleen terugdraaien als er intussen niets anders is gewijzigd.
      if (mijn == _versie) _status = oud;
      rethrow;
    } finally {
      _lopend--;
      notifyListeners();
      if (_lopend == 0) unawaited(ververs(handmatig: true));
    }
  }

  ZoneStatus _zone(ZoneStatus z, double gewenst,
          [ZoneStand stand = ZoneStand.schema, DateTime? tot]) =>
      ZoneStatus(
          id: z.id,
          temperatuur: z.temperatuur,
          gewenst: gewenst,
          stand: stand,
          tot: tot);

  double _volgensSchema(ZoneStatus z) =>
      _schemas[z.id]?.gradenOp(nu()) ?? z.gewenst;

  Future<void> terugNaarNormaal() async {
    await _wijzig(
        (s) => s.met(stand: HuisStand.normaal, zones: [
              for (final z in s.zones) _zone(z, _volgensSchema(z))
            ]),
        (api, inst) => api.terugNaarNormaal(inst));
    await _zetVakantieEinde(null);
  }

  Future<void> zetStand(HuisStand stand) async {
    if (stand == HuisStand.normaal) return terugNaarNormaal();
    await _wijzig(
        (s) => s.met(stand: stand, zones: [
              for (final z in s.zones)
                stand == HuisStand.uit
                    ? _zone(z, _inst?.zone(z.id)?.min ?? 5)
                    : z
            ]),
        (api, inst) => api.zetStand(inst, stand));
    await _zetVakantieEinde(null);
  }

  Future<void> startVakantie(DateTime tot) async {
    await _wijzig((s) => s.met(stand: HuisStand.vakantie, tot: tot),
        (api, inst) => api.zetStand(inst, HuisStand.vakantie, tot: tot));
    await _zetVakantieEinde(tot);
  }

  Future<void> zetZone(String id, double graden, {DateTime? tot}) => _wijzig(
      (s) => s.met(zones: [
            for (final z in s.zones)
              z.id == id
                  ? _zone(z, graden,
                      tot == null ? ZoneStand.blijvend : ZoneStand.tijdelijk, tot)
                  : z
          ]),
      (api, _) => api.zetZone(id, graden, tot: tot));

  Future<void> volgSchema(String id) => _wijzig(
      (s) => s.met(zones: [
            for (final z in s.zones) z.id == id ? _zone(z, _volgensSchema(z)) : z
          ]),
      (api, _) => api.volgSchema(id));

  // ─── VAKANTIE BEWAKEN ────────────────────────────────────

  Future<void> _zetVakantieEinde(DateTime? t) async {
    _vakantieEinde = t;
    await _bewaar('vakantieEinde', t?.toIso8601String());
    if (!_demo) await bijVakantieEinde?.call(t);
    notifyListeners();
  }

  /// Volgens evohome-async rekent de regelaar bij `Away` in hele dagen. Staat
  /// het systeem na de gekozen tijd nog op vakantie, dan zet de app het zelf
  /// terug. Loopt de vakantie ruim een dag langer door, dan heeft iemand hem
  /// op de regelaar verlengd en blijven we eraf.
  static bool vakantieIsVoorbij(HuisStatus s, DateTime? einde, DateTime nu) =>
      einde != null &&
      s.stand == HuisStand.vakantie &&
      !nu.isBefore(einde) &&
      s.tot != null &&
      s.tot!.difference(einde) <= const Duration(hours: 25);

  Future<void> _bewaakVakantie() async {
    final s = _status, einde = _vakantieEinde;
    if (s == null || einde == null || _lopend > 0) return;
    if (vakantieIsVoorbij(s, einde, nu())) {
      try {
        await terugNaarNormaal();
      } on EvohomeFout catch (e) {
        debugPrint('Vakantie beëindigen: $e'); // volgende verversing opnieuw
      }
    } else if (nu().isAfter(einde)) {
      await _zetVakantieEinde(null);
    }
  }

  // ─── STORINGEN ───────────────────────────────────────────

  /// De API kan een melding laten staan na het vervangen; demp hem tot er
  /// een nieuwe `since` komt.
  Future<void> batterijVervangen(Storing s) async {
    _gedempt = {..._gedempt, s.sleutel};
    _logboek = [
      Vervanging(
          zone: _evohomeNaam(s.zoneId) ?? '',
          zoneId: s.zoneId,
          type: s.type,
          op: nu()),
      ..._logboek,
    ];
    notifyListeners();
    await _bewaar('gedempt', jsonEncode(_gedempt.toList()));
    await _bewaarLogboek();
  }

  Future<void> vervangenOngedaan(Storing s) async {
    _gedempt = {..._gedempt}..remove(s.sleutel);
    final i = _logboek
        .indexWhere((v) => v.zoneId == s.zoneId && v.type == s.type);
    if (i >= 0) _logboek = [..._logboek]..removeAt(i);
    notifyListeners();
    await _bewaar('gedempt', jsonEncode(_gedempt.toList()));
    await _bewaarLogboek();
  }

  Future<void> _bewaarLogboek() =>
      _bewaar('logboek', jsonEncode([for (final v in _logboek) v.toJson()]));

  Future<void> _ruimDempingOp() async {
    final actief = {for (final s in _status!.storingen) s.sleutel};
    final over = _gedempt.intersection(actief);
    if (over.length == _gedempt.length) return;
    _gedempt = over;
    await _bewaar('gedempt', jsonEncode(over.toList()));
  }

  /// Storingen waarvoor nog geen telefoonmelding is gegeven; markeert ze
  /// meteen als gemeld, zodat elke storing één keer langskomt.
  Future<List<Storing>> nieuwOmTeMelden() async {
    final d = await opslag.alles();
    final gemeld = {
      ...(jsonDecode(d['gemeld'] ?? '[]') as List).cast<String>()
    };
    final open = storingen;
    await _bewaar(
        'gemeld', jsonEncode([for (final s in _status!.storingen) s.sleutel]));
    return [for (final s in open) if (!gemeld.contains(s.sleutel)) s];
  }

  // ─── SCHEMA'S ────────────────────────────────────────────

  Future<void> laadSchemas() =>
      _schemasBezig ??= _laadSchemas().whenComplete(() => _schemasBezig = null);

  Future<void> _laadSchemas() async {
    final inst = _inst;
    if (inst == null) return;
    final api = _api;
    final nieuw = <String, Schema>{};
    try {
      for (final z in inst.zones) {
        final s = await api.schema(z.id);
        if (s != null) nieuw[z.id] = s;
      }
    } on EvohomeFout catch (e) {
      debugPrint("Schema's laden: $e");
      return;
    }
    if (!identical(api, _api) || _inst == null) return; // intussen gewisseld
    _schemas = nieuw;
    await _bewaar('schemas', _schrijfSchemas(nieuw));
    notifyListeners();
  }

  /// Eén schema vers ophalen (bij het openen van het schemascherm).
  Future<Schema?> haalSchema(String zoneId) async {
    final s = await _api.schema(zoneId);
    if (s != null) await _onthoudSchema(zoneId, s);
    return s;
  }

  Future<void> _onthoudSchema(String zoneId, Schema s) async {
    _schemas = {..._schemas, zoneId: s};
    await _bewaar('schemas', _schrijfSchemas(_schemas));
    notifyListeners();
  }

  /// Bewaart vóór de allereerste wijziging een kopie van álle schema's.
  /// Lukt dat niet, dan gaat de wijziging niet door.
  Future<void> zetSchema(String zoneId, Schema s) async {
    if (_schemaKopie == null) {
      final alle = <String, Schema>{};
      for (final z in _inst!.zones) {
        final o = await _api.schema(z.id);
        if (o != null) alle[z.id] = o;
      }
      _schemaKopie = _schrijfSchemas(alle);
      _schemaKopieOp = nu();
      await _bewaar('schemaKopie', _schemaKopie);
      await _bewaar('schemaKopieOp', _schemaKopieOp!.toIso8601String());
    }
    await _api.zetSchema(zoneId, s);
    await _onthoudSchema(zoneId, s);
    unawaited(ververs(handmatig: true));
  }

  Schema? schemaUitKopie(String zoneId) => _schemaKopie == null
      ? null
      : _leesSchemas(jsonDecode(_schemaKopie!))[zoneId];
}
