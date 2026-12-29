import 'package:flutter/material.dart';

import '../app_config.dart';
import '../services/evohome_repository.dart';
import '../services/meldingen_service.dart';
import '../teksten.dart';
import '../theme/app_theme.dart';
import '../widgets/common/card_container.dart';
import '../widgets/common/dialogs.dart';
import '../widgets/onderdelen.dart';
import 'schema_scherm.dart';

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
      const Kop(titel: 'Meer'),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            SectieKop(donker: d, tekst: 'Verwarming'),
            kaart([
              Regel(
                  icoon: Icons.calendar_view_week,
                  titel: "Schema's",
                  uitleg: 'Per zone bekijken en wijzigen',
                  onTap: () => open(SchemaLijst(repo: repo))),
              Regel(
                  icoon: Icons.battery_full,
                  titel: 'Vervangen batterijen',
                  uitleg: repo.logboek.isEmpty
                      ? 'Nog geen'
                      : 'Laatste: ${repo.logboek.first.zone}, ${datumTekst(repo.logboek.first.op, repo.nu())}',
                  onTap: () => open(LogboekScherm(repo: repo))),
              Regel(
                  icoon: Icons.sync,
                  titel: 'Indeling verversen',
                  uitleg: 'Na het toevoegen of hernoemen van een zone',
                  onTap: () => voerUit(context, repo.verversIndeling,
                      klaar: 'Indeling ververst.')),
            ]),
            SectieKop(donker: d, tekst: 'Weergave'),
            CardContainer(
              donker: d,
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Thema',
                        style: TextStyle(
                            fontSize: AppMaten.fsGroot,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 10),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                            value: ThemeMode.system, label: Text('Systeem')),
                        ButtonSegment(
                            value: ThemeMode.light, label: Text('Licht')),
                        ButtonSegment(
                            value: ThemeMode.dark, label: Text('Donker')),
                      ],
                      selected: {config.thema},
                      onSelectionChanged: (s) => config.zetThema(s.first),
                      style: SegmentedButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        selectedBackgroundColor: AppKleuren.accent(d),
                        selectedForegroundColor: AppKleuren.opAccent(d),
                      ),
                    ),
                  ]),
            ),
            SectieKop(donker: d, tekst: 'Meldingen'),
            kaart([
              MergeSemantics(
                child: Regel(
                  titel: 'Batterijen en storingen',
                  uitleg: 'Controleert ongeveer 2 keer per dag',
                  rechts: Switch(
                      value: config.meldingen,
                      onChanged: (v) => _zetMeldingen(context, v)),
                ),
              ),
              if (config.meldingen)
                Regel(
                    titel: 'Testmelding sturen',
                    onTap: () async {
                      final m = ScaffoldMessenger.of(context);
                      if (await meldingen.vraagToestemming()) {
                        await meldingen.toon(2, 'Slaapkamer: vervang batterij',
                            'Dit is een test. Zo ziet een melding eruit.');
                      } else {
                        meld(m, _geenToestemming);
                      }
                    }),
            ]),
            SectieKop(donker: d, tekst: 'Account'),
            kaart([
              if (!repo.demo)
                Regel(
                  titel: 'Resideo-account',
                  uitleg: repo.email,
                  rechts: TextButton(
                      onPressed: () => _logUit(context, d),
                      child: const Text('Uitloggen')),
                ),
              MergeSemantics(
                child: Regel(
                  titel: 'Demo-modus',
                  uitleg: 'Voorbeeldhuis, verandert niets aan je verwarming',
                  rechts: Switch(value: repo.demo, onChanged: repo.zetDemo),
                ),
              ),
            ]),
          ],
        ),
      ),
    ]);
  }

  static const _geenToestemming =
      'Sta meldingen toe in de Android-instellingen van deze app.';

  Future<void> _zetMeldingen(BuildContext context, bool aan) async {
    final m = ScaffoldMessenger.of(context);
    if (aan && !await meldingen.vraagToestemming()) {
      meld(m, _geenToestemming);
      return;
    }
    await config.zetMeldingen(aan);
  }

  Future<void> _logUit(BuildContext context, bool d) async {
    if (await bevestig(context,
        donker: d,
        titel: 'Uitloggen?',
        tekst: 'Je krijgt dan ook geen batterijmeldingen meer.',
        jaTekst: 'Uitloggen')) {
      await repo.logUit();
    }
  }
}

class LogboekScherm extends StatelessWidget {
  final EvohomeRepository repo;
  const LogboekScherm({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Vervangen batterijen')),
      body: repo.logboek.isEmpty
          ? LegeStaat(
              donker: d,
              icoon: Icons.battery_full,
              titel: 'Nog geen vervangen batterijen',
              uitleg:
                  'Tik bij een melding op "Ik heb de batterij vervangen", dan komt hij hier te staan.')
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
                          titel: v.zone,
                          uitleg:
                              '${v.type.contains('Sensor') ? 'Kamersensor' : 'Radiatorknop'}, ${datumTekst(v.op, repo.nu())}'),
                    ),
                  ),
              ],
            ),
    );
  }
}
