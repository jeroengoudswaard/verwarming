import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../widgets/common/buttons.dart';
import '../widgets/common/card_container.dart';
import '../widgets/onderdelen.dart';

/// Eigen NL- en EN-naam per zone, alleen voor weergave in deze app.
class ZoneNamenScherm extends StatelessWidget {
  final EvohomeRepository repo;
  const ZoneNamenScherm({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final tx = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tx.zoneNamen)),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final z in repo.installatie?.zones ?? const <ZoneInfo>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardContainer(
                  donker: isDonker(context),
                  padding: EdgeInsets.zero,
                  child: Regel(
                    titel: repo.zoneNaam(tx, z.id),
                    uitleg: tx.inEvohome(z.naam),
                    onTap: () => _bewerk(context, z),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _bewerk(BuildContext context, ZoneInfo z) {
    final tx = AppStrings.of(context);
    final eigen = repo.eigenNamen(z.id);
    var nl = eigen?.nl ?? '', en = eigen?.en ?? '';
    Widget veld(String label, String begin, String automatisch,
            ValueChanged<String> bij) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            initialValue: begin,
            maxLength: 30,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
                labelText: label,
                hintText: automatisch,
                counterText: '',
                floatingLabelBehavior: FloatingLabelBehavior.always),
            onChanged: bij,
          ),
        );
    return toonSheet<void>(context,
        titel: repo.zoneNaam(tx, z.id),
        sub: tx.zoneNamenSub,
        inhoud: (c, _) => [
              veld('Nederlands', nl, const AppStrings(nl: true).ruimte(z.naam),
                  (v) => nl = v),
              veld('English', en, const AppStrings(nl: false).ruimte(z.naam),
                  (v) => en = v),
              const SizedBox(height: 8),
              PrimaryButton(
                donker: isDonker(c),
                breed: true,
                tekst: tx.opslaan,
                onPressed: () {
                  Navigator.pop(c);
                  repo.zetNamen(
                      z.id, ZoneNamen(nl: nl.trim(), en: en.trim()));
                },
              ),
            ]);
  }
}
