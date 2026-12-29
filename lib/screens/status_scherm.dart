import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../theme/app_theme.dart';
import '../widgets/common/buttons.dart';
import '../widgets/common/card_container.dart';
import '../widgets/common/dialogs.dart';
import '../widgets/onderdelen.dart';

/// Wat moet ik doen? Batterijen bovenaan, dan verbindingen, dan de rest.
class StatusScherm extends StatelessWidget {
  final EvohomeRepository repo;
  const StatusScherm({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final f = repo.storingen;
    final batterij = f.where((s) => s.isBatterij);
    final verbinding = f.where((s) => s.isVerbinding);
    final overig = f.where((s) => !s.isBatterij && !s.isVerbinding);
    return Column(children: [
      Kop(titel: 'Status', repo: repo),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => repo.ververs(handmatig: true),
          child: f.isEmpty
              ? LayoutBuilder(
                  builder: (context, c) => SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    child: SizedBox(
                        height: c.maxHeight,
                        child: repo.status == null
                            ? LegeStaat(
                                donker: d,
                                icoon: Icons.hourglass_empty,
                                titel: 'Nog geen gegevens',
                                uitleg: 'Trek omlaag om te verversen.')
                            : _inOrde(d)),
                  ),
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    ..._groep(context, d, 'Batterij vervangen', batterij),
                    ..._groep(context, d, 'Geen verbinding', verbinding),
                    ..._groep(context, d, 'Overig', overig),
                    if (batterij.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: Text(
                            'Heeft een kamer meer radiatorknoppen? Kijk dan op de knoppen zelf welke batterij leeg is.',
                            style: bijtekst(d)),
                      ),
                  ],
                ),
        ),
      ),
    ]);
  }

  Widget _inOrde(bool d) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, size: 88, color: AppKleuren.succes(d)),
          const SizedBox(height: 12),
          const Text('Alles in orde',
              style: TextStyle(
                  fontSize: AppMaten.fsTitel, fontWeight: FontWeight.w700)),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
            child: Text('Geen lege batterijen en alle zones zijn bereikbaar.',
                textAlign: TextAlign.center, style: bijtekst(d)),
          ),
        ],
      );

  List<Widget> _groep(BuildContext context, bool d, String titel,
          Iterable<Storing> storingen) =>
      [
        if (storingen.isNotEmpty) SectieKop(donker: d, tekst: titel),
        for (final s in storingen)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardContainer(
              donker: d,
              padding: EdgeInsets.zero,
              child: Column(children: [
                Regel(
                  icoon: storingIcoon(s),
                  icoonKleur: AppKleuren.gevaar(d),
                  titel: repo.zoneNaam(s.zoneId),
                  uitleg: storingLang(s) +
                      (s.sinds == null
                          ? ''
                          : '\nSinds ${datumTekst(s.sinds!, repo.nu())}, ${tijdTekst(s.sinds!)}'),
                ),
                if (s.isBatterij)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: SecondaryButton(
                      donker: d,
                      breed: true,
                      tekst: 'Ik heb de batterij vervangen',
                      onPressed: () {
                        repo.batterijVervangen(s);
                        toonMelding(context,
                            '${repo.zoneNaam(s.zoneId)} staat in het logboek.',
                            actie: SnackBarAction(
                                label: 'Ongedaan maken',
                                onPressed: () => repo.vervangenOngedaan(s)));
                      },
                    ),
                  ),
              ]),
            ),
          ),
      ];
}
