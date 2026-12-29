import '../models/models.dart';

enum FoutSoort { netwerk, inloggen, teDruk, server }

/// Fout met een tekst die zo op het scherm kan.
class EvohomeFout implements Exception {
  final FoutSoort soort;
  final String tekst;
  const EvohomeFout(this.soort, this.tekst);
  @override
  String toString() => tekst;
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
