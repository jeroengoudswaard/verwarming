import '../models/models.dart';

enum FoutSoort { netwerk, inloggen, teDruk, server }

/// Wat er misging. De tekst erbij staat in AppStrings.fout.
enum Fout {
  teVaakInloggen(FoutSoort.teDruk),
  onjuisteInlog(FoutSoort.inloggen),
  uitgelogd(FoutSoort.inloggen),
  geenReactie(FoutSoort.netwerk),
  geenVerbinding(FoutSoort.netwerk),
  teDruk(FoutSoort.teDruk),
  serverfout(FoutSoort.server),
  onverwacht(FoutSoort.server),
  nietUitgevoerd(FoutSoort.server),
  geenEvohome(FoutSoort.server),
  regelaarWeg(FoutSoort.server),
  standOnbekend(FoutSoort.server);

  final FoutSoort soort;
  const Fout(this.soort);
}

class EvohomeFout implements Exception {
  final Fout fout;

  /// HTTP-status bij [Fout.serverfout].
  final int? status;
  const EvohomeFout(this.fout, {this.status});
  FoutSoort get soort => fout.soort;
  @override
  String toString() => 'EvohomeFout(${fout.name}${status == null ? '' : ' $status'})';
}

/// Wat de app van Evohome nodig heeft. [EvohomeClient] praat met de echte
/// dienst, [DemoApi] met een verzonnen huis.
abstract interface class EvohomeApi {
  Future<Installatie> installatie();
  Future<HuisStatus> status(Installatie inst);

  /// [tot] null = blijvend.
  Future<void> zetStand(Installatie inst, HuisStand stand, {DateTime? tot});

  /// Stand op normaal én alle zones terug op het schema.
  Future<void> terugNaarNormaal(Installatie inst);

  /// [tot] null = blijvend.
  Future<void> zetZone(String zoneId, double graden, {DateTime? tot});
  Future<void> volgSchema(String zoneId);

  /// Null als de zone geen schema heeft.
  Future<Schema?> schema(String zoneId);
  Future<void> zetSchema(String zoneId, Schema schema);
}
