import 'package:flutter/material.dart';

import '../app_config.dart';
import '../teksten.dart';
import '../services/evohome_repository.dart';
import '../services/meldingen_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common/card_container.dart';
import '../widgets/common/dialogs.dart';
import '../widgets/onderdelen.dart';
import 'schema_scherm.dart';
import 'zone_namen_scherm.dart';

class MeerScherm extends StatelessWidget {
  final AppConfig config;
  final EvohomeRepository repo;
  final MeldingenService meldingen;
  const MeerScherm(
      {super.key,
      required this.config,
      required this.repo,
      required this.meldingen});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    Widget kaart(List<Widget> rijen) => CardContainer(
          donker: d,
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (var i = 0; i < rijen.length; i++) ...[
              if (i > 0) Divider(height: 1, color: AppKleuren.kaartRand(d)),
              rijen[i],
            ],
          ]),
        );
    void open(Widget scherm) => Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => scherm));

    return Column(children: [
      Kop(titel: tx.tabMeer),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            SectieKop(donker: d, tekst: tx.verwarming),
            kaart([
              Regel(
                  icoon: Icons.calendar_view_week,
                  titel: tx.schemas,
                  uitleg: tx.schemasUitleg,
                  onTap: () => open(SchemaLijst(repo: repo))),
              Regel(
                  icoon: Icons.battery_full,
                  titel: tx.vervangenBatterijen,
                  uitleg: repo.logboek.isEmpty
                      ? tx.nogGeen
                      : tx.laatste(
                          repo.logboekNaam(tx, repo.logboek.first),
                          tx.datumTekst(repo.logboek.first.op, repo.nu())),
                  onTap: () => open(LogboekScherm(repo: repo))),
              Regel(
                  icoon: Icons.translate,
                  titel: tx.zoneNamen,
                  uitleg: tx.zoneNamenUitleg,
                  onTap: () => open(ZoneNamenScherm(repo: repo))),
              Regel(
                  icoon: Icons.sync,
                  titel: tx.indelingVerversen,
                  uitleg: tx.indelingUitleg,
                  onTap: () => voerUit(context, repo.verversIndeling,
                      klaar: tx.indelingVerverst)),
            ]),
            SectieKop(donker: d, tekst: tx.weergave),
            CardContainer(
              donker: d,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Segmenten(
                      titel: tx.taal,
                      opties: {for (final t in AppTaal.values) t: tx.taalNaam(t)},
                      gekozen: config.taal,
                      onKies: config.zetTaal,
                    ),
                    const SizedBox(height: 16),
                    _Segmenten(
                      titel: tx.thema,
                      opties: {
                        ThemeMode.system: tx.systeem,
                        ThemeMode.light: tx.licht,
                        ThemeMode.dark: tx.donker,
                      },
                      gekozen: config.thema,
                      onKies: config.zetThema,
                    ),
                  ]),
            ),
            SectieKop(donker: d, tekst: tx.meldingen),
            kaart([
              MergeSemantics(
                child: Regel(
                  titel: tx.batterijenEnStoringen,
                  uitleg: tx.meldingenUitleg,
                  rechts: Switch(
                      value: config.meldingen,
                      onChanged: (v) => _zetMeldingen(context, v)),
                ),
              ),
              if (config.meldingen)
                Regel(
                    titel: tx.testmelding,
                    onTap: () async {
                      final m = ScaffoldMessenger.of(context);
                      if (await meldingen.vraagToestemming()) {
                        await meldingen.toon(2, tx.testTitel, tx.testTekst);
                      } else {
                        meld(m, tx.geenToestemming);
                      }
                    }),
            ]),
            SectieKop(donker: d, tekst: tx.account),
            kaart([
              if (!repo.demo)
                Regel(
                  titel: tx.resideoAccount,
                  uitleg: repo.email,
                  rechts: TextButton(
                      onPressed: () => _logUit(context, d),
                      child: Text(tx.uitloggen)),
                ),
              MergeSemantics(
                child: Regel(
                  titel: tx.demoModus,
                  uitleg: tx.demoUitleg,
                  rechts: Switch(value: repo.demo, onChanged: repo.zetDemo),
                ),
              ),
            ]),
          ],
        ),
      ),
    ]);
  }

  Future<void> _zetMeldingen(BuildContext context, bool aan) async {
    final m = ScaffoldMessenger.of(context);
    final tx = AppStrings.of(context);
    if (aan && !await meldingen.vraagToestemming()) {
      meld(m, tx.geenToestemming);
      return;
    }
    await config.zetMeldingen(aan);
  }

  Future<void> _logUit(BuildContext context, bool d) async {
    final tx = AppStrings.of(context);
    if (await bevestig(context,
        donker: d,
        titel: tx.uitloggenVraag,
        tekst: tx.uitloggenUitleg,
        jaTekst: tx.uitloggen)) {
      await repo.logUit();
    }
  }
}

/// Titel met daaronder een keuze uit een paar opties.
class _Segmenten<T extends Object> extends StatelessWidget {
  final String titel;
  final Map<T, String> opties;
  final T gekozen;
  final ValueChanged<T> onKies;
  const _Segmenten(
      {required this.titel,
      required this.opties,
      required this.gekozen,
      required this.onKies});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(titel,
          style: const TextStyle(
              fontSize: AppMaten.fsGroot, fontWeight: FontWeight.w700)),
      const SizedBox(height: 10),
      SegmentedButton<T>(
        showSelectedIcon: false,
        segments: [
          for (final o in opties.entries)
            ButtonSegment(
                value: o.key,
                // Krimpt op een smalle telefoon met grote letters.
                label: FittedBox(fit: BoxFit.scaleDown, child: Text(o.value))),
        ],
        selected: {gekozen},
        onSelectionChanged: (s) => onKies(s.first),
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(48, 48),
          selectedBackgroundColor: AppKleuren.accent(d),
          selectedForegroundColor: AppKleuren.opAccent(d),
        ),
      ),
    ]);
  }
}

class LogboekScherm extends StatelessWidget {
  final EvohomeRepository repo;
  const LogboekScherm({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tx.vervangenBatterijen)),
      body: repo.logboek.isEmpty
          ? LegeStaat(
              donker: d,
              icoon: Icons.battery_full,
              titel: tx.logboekLeeg,
              uitleg: tx.logboekLeegUitleg)
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final v in repo.logboek)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: CardContainer(
                      donker: d,
                      padding: EdgeInsets.zero,
                      child: Regel(
                          titel: repo.logboekNaam(tx, v),
                          uitleg:
                              '${tx.onderdeel(v.type)}, ${tx.datumTekst(v.op, repo.nu())}'),
                    ),
                  ),
              ],
            ),
    );
  }
}
