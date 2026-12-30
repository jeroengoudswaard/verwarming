import 'package:flutter/material.dart';

import '../teksten.dart';
import '../models/models.dart';
import '../services/evohome_api.dart';
import '../services/evohome_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/common/buttons.dart';
import '../widgets/common/card_container.dart';
import '../widgets/onderdelen.dart';
import 'login_scherm.dart';
import 'sheets.dart';

/// Startscherm: foutmeldingen, huidige status met aan/uit, Vakantie,
/// Terug naar normaal en daaronder de zones.
class ThuisScherm extends StatelessWidget {
  final EvohomeRepository repo;
  final VoidCallback naarStatus;
  const ThuisScherm({super.key, required this.repo, required this.naarStatus});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    final s = repo.status;
    const gat = SizedBox(height: 8);
    return Column(children: [
      Kop(titel: tx.tabThuis, repo: repo),
      Expanded(
        child: RefreshIndicator(
          onRefresh: () => repo.ververs(handmatig: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 9, 16, 24),
            children: [
              if (repo.fout != null) ...[_foutKaart(context, d), gat],
              if (s == null)
                if (repo.fout == null)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(tx.eersteKeer,
                        textAlign: TextAlign.center, style: bijtekst(d)),
                  )
                else
                  const SizedBox.shrink()
              else ...[
                _meldingen(d, tx),
                gat,
                _statusKaart(context, d, s),
                gat,
                _knoppen(context, d, s),
                SectieKop(donker: d, tekst: tx.zones),
                for (final z in s.zones) ...[_zone(context, d, s, z), gat],
              ],
            ],
          ),
        ),
      ),
    ]);
  }

  Widget _foutKaart(BuildContext context, bool d) {
    final tx = AppStrings.of(context);
    final inloggen = repo.fout!.soort == FoutSoort.inloggen;
    return CardContainer(
      donker: d,
      padding: EdgeInsets.zero,
      child: Regel(
        icoon: inloggen ? Icons.lock_outline : Icons.cloud_off,
        titel: inloggen ? tx.logOpnieuwIn : tx.verversenMislukt,
        uitleg: inloggen
            ? tx.sleutelVerlopen
            : tx.fout(repo.fout!),
        rechts: TextButton(
          onPressed: inloggen
              ? () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => LoginScherm(repo: repo)))
              : () => repo.ververs(handmatig: true),
          child: Text(inloggen ? tx.inloggen : tx.opnieuw),
        ),
      ),
    );
  }

  Widget _meldingen(bool d, AppStrings tx) {
    final f = repo.storingen;
    if (f.isEmpty) {
      return CardContainer(
        donker: d,
        padding: EdgeInsets.zero,
        child: Regel(
            icoon: Icons.check_circle_outline,
            icoonKleur: AppKleuren.succes(d),
            titel: tx.geenMeldingen,
            uitleg: tx.geenMeldingenUitleg),
      );
    }
    final rood = AppKleuren.gevaar(d);
    return Material(
      color: AppKleuren.gevaarVlak(d),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppMaten.radiusGroot),
          side: BorderSide(color: rood)),
      child: InkWell(
        onTap: naarStatus,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Column(children: [
            Row(children: [
              Expanded(
                child: Text(tx.aantalMeldingen(f.length),
                    style: const TextStyle(
                        fontSize: AppMaten.fsGroot,
                        fontWeight: FontWeight.w700)),
              ),
              Icon(Icons.chevron_right, color: AppKleuren.tekstZacht(d)),
            ]),
            for (final s in f)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(children: [
                  Icon(storingIcoon(s), size: 20, color: rood),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(repo.zoneNaam(tx, s.zoneId),
                        style: const TextStyle(
                            fontSize: AppMaten.fsGroot,
                            fontWeight: FontWeight.w500)),
                  ),
                  Text(tx.storingKort(s), style: bijtekst(d)),
                ]),
              ),
          ]),
        ),
      ),
    );
  }

  /// Einde van de vakantie zoals het echt gaat lopen: de regelaar kan eerder
  /// stoppen dan gekozen; stopt hij later, dan zet de app hem terug.
  DateTime? _einde(HuisStatus s) {
    final e = repo.vakantieEinde, tot = s.tot;
    if (s.stand != HuisStand.vakantie || e == null) return tot;
    return EvohomeRepository.vakantieIsVoorbij(s, e, e) ? (tot!.isBefore(e) ? tot : e) : tot;
  }

  Widget _statusKaart(BuildContext context, bool d, HuisStatus s) {
    final tx = AppStrings.of(context);
    final aan = s.stand != HuisStand.uit;
    final vakantie = s.stand == HuisStand.vakantie;
    final uitTeZetten = repo.installatie?.apiNaamVoor(HuisStand.uit) != null;
    return Material(
      color: vakantie ? AppKleuren.accentVlak(d) : AppKleuren.kaart(d),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppMaten.radiusGroot),
        side: BorderSide(
            color: vakantie ? AppKleuren.accent(d) : AppKleuren.kaartRand(d)),
      ),
      child: Column(children: [
        Regel(
          icoon: standIcoon(s.stand),
          icoonKleur: vakantie ? AppKleuren.accent(d) : null,
          titel: tx.standNaam(s.stand),
          titelGrootte: 20,
          uitleg: tx.statusRegel(s, (id) => repo.zoneNaam(tx, id), repo.nu(),
              einde: _einde(s)),
          onTap: () => toonSysteemstand(context, repo),
        ),
        if (uitTeZetten) ...[
          Divider(height: 1, color: AppKleuren.kaartRand(d)),
          MergeSemantics(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 12, 2),
              child: Row(children: [
                Expanded(
                  child: Text(tx.verwarming,
                      style: const TextStyle(
                          fontSize: AppMaten.fsGroot,
                          fontWeight: FontWeight.w700)),
                ),
                Text(aan ? tx.aan : tx.uit, style: bijtekst(d)),
                const SizedBox(width: 8),
                Switch(
                  value: aan,
                  onChanged: (v) => v
                      ? voerUit(context, repo.terugNaarNormaal)
                      : toonUitzetten(context, repo),
                ),
              ]),
            ),
          ),
        ],
      ]),
    );
  }

  Widget _knoppen(BuildContext context, bool d, HuisStatus s) {
    final tx = AppStrings.of(context);
    final uit = s.stand == HuisStand.uit;
    final vakantie = s.stand == HuisStand.vakantie;
    void terug() => voerUit(context, repo.terugNaarNormaal);
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: SecondaryButton(
            donker: d,
            tekst: vakantie ? tx.tijdWijzigen : tx.vakantie,
            icoon: vakantie ? Icons.schedule : Icons.luggage_outlined,
            onPressed: uit ? null : () => toonVakantie(context, repo),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: s.allesNormaal
              ? SecondaryButton(
                  donker: d,
                  tekst: tx.allesNormaal,
                  icoon: Icons.check,
                  onPressed: null)
              : s.stand == HuisStand.normaal
                  ? SecondaryButton(
                      donker: d,
                      tekst: tx.terugNaarNormaal,
                      icoon: Icons.undo,
                      onPressed: terug)
                  : PrimaryButton(
                      donker: d,
                      tekst: tx.terugNaarNormaal,
                      icoon: Icons.undo,
                      onPressed: terug),
        ),
      ]),
    );
  }

  Widget _zone(BuildContext context, bool d, HuisStatus s, ZoneStatus z) {
    final tx = AppStrings.of(context);
    final storing =
        repo.storingen.where((f) => f.zoneId == z.id).firstOrNull;
    final warm = z.vraagtWarmte && s.stand != HuisStand.uit;
    return CardContainer(
      donker: d,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      onTap: () => toonZone(context, repo, z.id),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(repo.zoneNaam(tx, z.id),
                style: const TextStyle(
                    fontSize: AppMaten.fsGroot, fontWeight: FontWeight.w700)),
            if (storing != null)
              StoringPil(storing)
            else
              Text(tx.zoneRegel(z, s.stand, repo.schema(z.id), repo.nu()),
                  style: bijtekst(d)),
          ]),
        ),
        const SizedBox(width: 12),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(z.temperatuur == null ? '–' : tx.graden(z.temperatuur!),
              semanticsLabel: z.temperatuur == null
                  ? tx.temperatuurOnbekend
                  : null,
              style: const TextStyle(
                  fontSize: AppMaten.fsCijfer,
                  height: 1.1,
                  fontWeight: FontWeight.w700)),
          Row(children: [
            if (warm)
              Icon(Icons.local_fire_department,
                  size: 16,
                  color: AppKleuren.accent(d),
                  semanticLabel: tx.vraagtWarmte),
            const SizedBox(width: 3),
            Text(tx.naar(z.gewenst),
                style: warm
                    ? bijtekst(d).copyWith(
                        color: AppKleuren.accentTekst(d),
                        fontWeight: FontWeight.w700)
                    : bijtekst(d)),
          ]),
        ]),
      ]),
    );
  }
}
