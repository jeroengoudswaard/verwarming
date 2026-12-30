import 'package:flutter/material.dart';

import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../models/models.dart';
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
    final tx = AppStrings.of(context);
    final f = repo.storingen;
    final batterij = f.where((s) => s.isBatterij);
    final verbinding = f.where((s) => s.isVerbinding);
    final overig = f.where((s) => !s.isBatterij && !s.isVerbinding);
    return Column(children: [
      Kop(titel: tx.tabStatus, repo: repo),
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
                                titel: tx.nogGeenGegevens,
                                uitleg: tx.trekOmlaag)
                            : _inOrde(d, tx)),
                  ),
                )
              : ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  children: [
                    ..._groep(context, d, tx.batterijVervangen, batterij),
                    ..._groep(context, d, tx.geenVerbinding, verbinding),
                    ..._groep(context, d, tx.overig, overig),
                    if (batterij.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                        child: Text(tx.meerKnoppen,
                            style: bijtekst(d)),
                      ),
                  ],
                ),
        ),
      ),
    ]);
  }

  Widget _inOrde(bool d, AppStrings tx) => Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.check_circle_outline, size: 88, color: AppKleuren.succes(d)),
          const SizedBox(height: 12),
          Text(tx.allesInOrde,
              style: const TextStyle(
                  fontSize: AppMaten.fsTitel, fontWeight: FontWeight.w700)),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
            child: Text(tx.allesInOrdeUitleg,
                textAlign: TextAlign.center, style: bijtekst(d)),
          ),
        ],
      );

  List<Widget> _groep(BuildContext context, bool d, String titel,
      Iterable<Storing> storingen) {
    final tx = AppStrings.of(context);
    String zone(Storing s) => repo.zoneNaam(tx, s.zoneId);
    return [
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
                  titel: zone(s),
                  uitleg: tx.storingLang(s) +
                      (s.sinds == null
                          ? ''
                          : '\n${tx.sinds(s.sinds!, repo.nu())}'),
                ),
                if (s.isBatterij)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: SecondaryButton(
                      donker: d,
                      breed: true,
                      tekst: tx.ikHebVervangen,
                      onPressed: () {
                        repo.batterijVervangen(s);
                        toonMelding(context, tx.inLogboek(zone(s)),
                            actie: SnackBarAction(
                                label: tx.ongedaan,
                                onPressed: () => repo.vervangenOngedaan(s)));
                      },
                    ),
                  ),
              ]),
            ),
          ),
    ];
  }
}
