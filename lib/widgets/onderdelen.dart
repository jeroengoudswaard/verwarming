import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/evohome_api.dart';
import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../theme/app_theme.dart';
import 'common/dialogs.dart';
import 'common/tikbaar.dart';

bool isDonker(BuildContext c) => Theme.of(c).brightness == Brightness.dark;

/// Voert een wijziging uit en meldt alleen een mislukking (of [klaar]).
/// Werkt ook als het sheet intussen dicht is.
void voerUit(BuildContext context, Future<void> Function() f, {String? klaar}) {
  final m = ScaffoldMessenger.of(context);
  final tx = AppStrings.of(context);
  f().then((_) {
    if (klaar != null) meld(m, klaar);
  }, onError: (Object e) {
    debugPrint('Wijziging mislukt: $e');
    meld(m, '${tx.nietGelukt} ${e is EvohomeFout ? tx.fout(e) : ''}'.trim());
  });
}

/// Paginakop met "Stand van …" en een dunne voortgangsbalk.
class Kop extends StatelessWidget {
  final String titel;
  final EvohomeRepository? repo;
  const Kop({super.key, required this.titel, this.repo});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    final r = repo;
    final op = r?.status?.opgehaald;
    final sub = r == null
        ? null
        : [
            if (r.demo) 'Demo',
            if (op != null) tx.standVan(tx.momentTekst(op, r.nu())),
            if (r.isVerversen) op == null ? tx.gegevensOphalen : tx.wordtVerverst,
          ].join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titel,
              style: const TextStyle(
                  fontSize: AppMaten.fsTitel, fontWeight: FontWeight.w700)),
          if (sub != null) Text(hoofdletter(sub), style: bijtekst(d)),
        ]),
      ),
      SizedBox(
        height: 3,
        child: r?.isVerversen ?? false
            ? LinearProgressIndicator(
                color: AppKleuren.accent(d),
                backgroundColor: AppKleuren.kaartRand(d))
            : null,
      ),
    ]);
  }
}

TextStyle bijtekst(bool d) => TextStyle(
    fontSize: AppMaten.fsBasis, height: 1.4, letterSpacing: 0, color: AppKleuren.tekstZacht(d));

/// Icoon, titel en uitleg op een rij.
class Regel extends StatelessWidget {
  final IconData? icoon;
  final Color? icoonKleur;
  final String titel;
  final String? uitleg;
  final Widget? rechts;
  final VoidCallback? onTap;
  final double titelGrootte;

  const Regel(
      {super.key,
      this.icoon,
      this.icoonKleur,
      required this.titel,
      this.uitleg,
      this.rechts,
      this.onTap,
      this.titelGrootte = AppMaten.fsGroot});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final inhoud = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(children: [
        if (icoon != null) ...[
          Icon(icoon, color: icoonKleur ?? AppKleuren.tekstZacht(d)),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(titel,
                style: TextStyle(
                    fontSize: titelGrootte, fontWeight: FontWeight.w700)),
            if (uitleg != null) Text(uitleg!, style: bijtekst(d)),
          ]),
        ),
        if (rechts != null || onTap != null) const SizedBox(width: 8),
        rechts ??
            (onTap == null
                ? const SizedBox.shrink()
                : Icon(Icons.chevron_right, color: AppKleuren.tekstMos(d))),
      ]),
    );
    return onTap == null
        ? ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48), child: inhoud)
        : Tikbaar(onTap: onTap, child: inhoud);
  }
}

/// Grote keuzeknop in een sheet.
class Keuze extends StatelessWidget {
  final IconData? icoon;
  final String titel;
  final String? uitleg;
  final String? rechts;
  final bool gekozen;
  final VoidCallback onTap;
  const Keuze(
      {super.key,
      this.icoon,
      required this.titel,
      this.uitleg,
      this.rechts,
      required this.gekozen,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        selected: gekozen,
        child: Material(
          color: gekozen ? AppKleuren.accentVlak(d) : AppKleuren.kaart2(d),
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
            side: BorderSide(
                color: gekozen ? AppKleuren.accent(d) : AppKleuren.kaartRand(d),
                width: gekozen ? 2 : 1),
          ),
          child: Regel(
            icoon: icoon,
            icoonKleur: gekozen ? AppKleuren.accent(d) : null,
            titel: titel,
            uitleg: uitleg,
            onTap: onTap,
            rechts: rechts != null
                ? Text(rechts!, style: bijtekst(d))
                : gekozen
                    ? Icon(Icons.check, color: AppKleuren.accent(d))
                    : const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }
}

/// Batterij- of verbindingslabel bij een zone.
class StoringPil extends StatelessWidget {
  final Storing storing;
  const StoringPil(this.storing, {super.key});

  @override
  Widget build(BuildContext context) {
    final k = AppKleuren.gevaar(isDonker(context));
    return Container(
      margin: const EdgeInsets.only(top: 3),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
          color: AppKleuren.gevaarVlak(isDonker(context)),
          borderRadius: BorderRadius.circular(AppMaten.radiusKlein)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(storingIcoon(storing), size: 14, color: k),
        const SizedBox(width: 4),
        Text(AppStrings.of(context).storingPil(storing),
            style: TextStyle(
                color: k,
                fontSize: AppMaten.fsKlein,
                fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

IconData storingIcoon(Storing s) => s.isBatterij
    ? Icons.battery_alert
    : s.isVerbinding
        ? Icons.wifi_off
        : Icons.warning_amber;

IconData standIcoon(HuisStand s) => switch (s) {
      HuisStand.normaal => Icons.schedule,
      HuisStand.eco => Icons.eco_outlined,
      HuisStand.vakantie => Icons.luggage_outlined,
      HuisStand.vrijeDag => Icons.wb_sunny_outlined,
      HuisStand.aangepast => Icons.tune,
      HuisStand.uit => Icons.power_settings_new,
      HuisStand.onbekend => Icons.help_outline,
    };

/// Grote −/+ teller voor een temperatuur, in stappen van een halve graad.
class GradenTeller extends StatelessWidget {
  final double waarde;
  final double min;
  final double max;
  final ValueChanged<double> onWijzig;
  const GradenTeller(
      {super.key,
      required this.waarde,
      required this.min,
      required this.max,
      required this.onWijzig});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    Widget knop(IconData i, String label, double naar) => Material(
          color: AppKleuren.kaart2(d),
          shape: CircleBorder(side: BorderSide(color: AppKleuren.kaartRand(d))),
          clipBehavior: Clip.antiAlias,
          child: Tikbaar(
            label: label,
            minSize: const Size(72, 72),
            onTap: naar < min || naar > max ? null : () => onWijzig(naar),
            child: Icon(i,
                size: 32,
                color: naar < min || naar > max
                    ? AppKleuren.tekstMos(d)
                    : AppKleuren.tekst(d)),
          ),
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(children: [
        knop(Icons.remove, tx.lager, waarde - 0.5),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(tx.graden(waarde),
                  style: const TextStyle(
                      fontSize: AppMaten.fsGrootCijfer,
                      height: 1.1,
                      fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        knop(Icons.add, tx.hoger, waarde + 0.5),
      ]),
    );
  }
}

/// Bottom sheet met greep, titel en scrollende inhoud.
Future<T?> toonSheet<T>(BuildContext context,
        {required String titel,
        String? sub,
        required List<Widget> Function(BuildContext c, StateSetter zet) inhoud}) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, zet) => SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(titel,
                    style: const TextStyle(
                        fontSize: AppMaten.fsTitel, fontWeight: FontWeight.w700)),
                if (sub != null) Text(sub, style: bijtekst(isDonker(context))),
                const SizedBox(height: 12),
                ...inhoud(context, zet),
              ],
            ),
          ),
        ),
      ),
    );
