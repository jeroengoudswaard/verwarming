import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../theme/app_theme.dart';
import '../widgets/common/buttons.dart';
import '../widgets/onderdelen.dart';
import 'schema_scherm.dart';

/// De sheets die vanaf Thuis opengaan: systeemstand, vakantie, uitzetten, zone.

Future<void> toonSysteemstand(BuildContext context, EvohomeRepository repo) {
  final inst = repo.installatie, nu = repo.status?.stand;
  if (inst == null) return Future.value();
  return toonSheet(context, titel: 'Systeemstand', inhoud: (c, _) => [
        for (final s in HuisStand.values)
          if (inst.apiNaamVoor(s) != null)
            Keuze(
              icoon: standIcoon(s),
              titel: standNaam(s),
              uitleg: standUitleg(s),
              gekozen: s == nu,
              onTap: () {
                Navigator.pop(c);
                if (s == HuisStand.vakantie) {
                  toonVakantie(context, repo);
                } else if (s == HuisStand.uit) {
                  if (nu != s) toonUitzetten(context, repo);
                } else if (s != nu) {
                  voerUit(context, () => repo.zetStand(s));
                }
              },
            ),
      ]);
}

Future<void> toonUitzetten(BuildContext context, EvohomeRepository repo) =>
    toonSheet(context, titel: 'Verwarming uitzetten?', inhoud: (c, _) {
      const stijl = TextStyle(fontSize: AppMaten.fsGroot, height: 1.5);
      return [
        const Text(
            'Alle kamers gaan naar antivorst. De verwarming springt dan alleen aan als het in een kamer bijna vriest.',
            style: stijl),
        const SizedBox(height: 12),
        const Text(
            'Je schema blijft bewaard. Het blijft uit tot je zelf teruggaat naar normaal.',
            style: stijl),
        const SizedBox(height: 20),
        PrimaryButton(
          donker: isDonker(c),
          breed: true,
          tekst: 'Uitzetten',
          onPressed: () {
            Navigator.pop(c);
            voerUit(context, () => repo.zetStand(HuisStand.uit));
          },
        ),
        TextButton(
            onPressed: () => Navigator.pop(c), child: const Text('Annuleren')),
      ];
    });

Future<void> toonVakantie(BuildContext context, EvohomeRepository repo) {
  final nu = repo.nu();
  final loopt = repo.status?.stand == HuisStand.vakantie;
  var tot = (loopt ? repo.vakantieEinde ?? repo.status?.tot : null) ??
      DateTime(nu.year, nu.month, nu.day + 7, 16);
  return toonSheet(context,
      titel: 'Vakantie',
      sub: loopt ? null : 'Alle zones gaan nu naar een lage temperatuur.',
      inhoud: (c, zet) {
    final d = isDonker(c);
    final geldig = tot.isAfter(repo.nu());
    return [
      const Text('Wanneer terug naar normaal?',
          style:
              TextStyle(fontSize: AppMaten.fsGroot, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Keuze(
        icoon: Icons.calendar_today_outlined,
        titel: hoofdletter(datumTekst(tot, nu)),
        rechts: 'Datum',
        gekozen: false,
        onTap: () async {
          final eerste = DateTime(nu.year, nu.month, nu.day);
          final k = await showDatePicker(
            context: c,
            initialDate: tot.isBefore(eerste) ? eerste : tot,
            firstDate: eerste,
            // Langer accepteert de API niet.
            lastDate: DateTime(nu.year, nu.month, nu.day + 98),
          );
          if (k != null && c.mounted) {
            zet(() => tot = DateTime(k.year, k.month, k.day, tot.hour, tot.minute));
          }
        },
      ),
      Keuze(
        icoon: Icons.schedule,
        titel: tijdTekst(tot),
        rechts: 'Tijd',
        gekozen: false,
        onTap: () async {
          final k = await showTimePicker(
              context: c, initialTime: TimeOfDay.fromDateTime(tot));
          if (k != null && c.mounted) {
            zet(() => tot =
                DateTime(tot.year, tot.month, tot.day, k.hour, k.minute));
          }
        },
      ),
      const SizedBox(height: 4),
      Text(
          geldig
              ? 'Vanaf ${datumTekst(tot, nu)} om ${tijdTekst(tot)} volgt alles weer het schema.'
              : 'Kies een moment in de toekomst.',
          style: TextStyle(
              fontSize: AppMaten.fsGroot,
              height: 1.5,
              color: geldig ? null : AppKleuren.gevaar(d))),
      const SizedBox(height: 8),
      Text('Zet de tijd een paar uur voor je thuiskomst, dan is het huis warm.',
          style: bijtekst(d)),
      const SizedBox(height: 20),
      PrimaryButton(
        donker: d,
        breed: true,
        tekst: loopt ? 'Tijd wijzigen' : 'Vakantie starten',
        onPressed: !geldig
            ? null
            : () {
                Navigator.pop(c);
                voerUit(context, () => repo.startVakantie(tot));
              },
      ),
      TextButton(
          onPressed: () => Navigator.pop(c), child: const Text('Annuleren')),
    ];
  });
}

enum _Duur { schemapunt, tijdstip, blijvend }

Future<void> toonZone(BuildContext context, EvohomeRepository repo, String id) {
  final z = repo.status?.zone(id), info = repo.installatie?.zone(id);
  if (z == null || info == null) return Future.value();
  final nu = repo.nu();
  final stand = repo.status!.stand;
  final vast = stand == HuisStand.uit || stand == HuisStand.vakantie;
  final volgende = repo.schema(id)?.volgende(nu);

  var doel = ((z.gewenst * 2).round() / 2).clamp(info.min, info.max).toDouble();
  var duur = z.stand == ZoneStand.blijvend
      ? _Duur.blijvend
      : z.stand == ZoneStand.tijdelijk || volgende == null
          ? _Duur.tijdstip
          : _Duur.schemapunt;
  // Op tien minuten: zo rekent de regelaar.
  var tijdstip = z.tot ??
      DateTime(nu.year, nu.month, nu.day, nu.hour + 2, nu.minute ~/ 10 * 10);

  return toonSheet(context,
      titel: info.naam,
      sub: [
        z.temperatuur == null
            ? 'Temperatuur onbekend'
            : 'Nu ${graden(z.temperatuur!)}',
        zoneRegel(z, stand, repo.schema(id), nu),
      ].join(', '), inhoud: (c, zet) {
    final d = isDonker(c);
    void naarSchema() {
      Navigator.pop(c);
      Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => SchemaScherm(repo: repo, zone: info)));
    }

    if (vast) {
      return [
        Text(
            stand == HuisStand.uit
                ? 'De verwarming staat uit. Ga eerst terug naar normaal om deze zone aan te passen.'
                : 'Het huis staat op vakantie. Ga eerst terug naar normaal om deze zone aan te passen.',
            style: const TextStyle(fontSize: AppMaten.fsGroot, height: 1.5)),
        const SizedBox(height: 16),
        SecondaryButton(
            donker: d,
            breed: true,
            tekst: 'Schema bekijken',
            icoon: Icons.calendar_view_week,
            onPressed: naarSchema),
      ];
    }
    return [
      GradenTeller(
          waarde: doel,
          min: info.min,
          max: info.max,
          onWijzig: (v) => zet(() => doel = v)),
      Text('Hoe lang?',
          style: bijtekst(d).copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      if (volgende != null)
        Keuze(
            titel: 'Tot volgend schemapunt',
            rechts: momentTekst(volgende.moment, nu),
            gekozen: duur == _Duur.schemapunt,
            onTap: () => zet(() => duur = _Duur.schemapunt)),
      Keuze(
          titel: 'Tot tijdstip',
          rechts: momentTekst(tijdstip, nu),
          gekozen: duur == _Duur.tijdstip,
          onTap: () async {
            final k = await showTimePicker(
                context: c, initialTime: TimeOfDay.fromDateTime(tijdstip));
            if (k == null || !c.mounted) return;
            zet(() {
              final min = k.minute ~/ 10 * 10;
              var t = DateTime(nu.year, nu.month, nu.day, k.hour, min);
              if (!t.isAfter(repo.nu())) {
                t = DateTime(nu.year, nu.month, nu.day + 1, k.hour, min);
              }
              tijdstip = t;
              duur = _Duur.tijdstip;
            });
          }),
      Keuze(
          titel: 'Blijvend',
          gekozen: duur == _Duur.blijvend,
          onTap: () => zet(() => duur = _Duur.blijvend)),
      const SizedBox(height: 8),
      PrimaryButton(
        donker: d,
        breed: true,
        tekst: 'Instellen op ${graden(doel)}',
        onPressed: () {
          Navigator.pop(c);
          final tot = switch (duur) {
            _Duur.schemapunt => volgende!.moment,
            _Duur.tijdstip => tijdstip,
            _Duur.blijvend => null,
          };
          voerUit(context, () => repo.zetZone(id, doel, tot: tot));
        },
      ),
      const SizedBox(height: 4),
      Row(children: [
        Expanded(
          child: TextButton(
              onPressed: z.stand == ZoneStand.schema
                  ? null
                  : () {
                      Navigator.pop(c);
                      voerUit(context, () => repo.volgSchema(id));
                    },
              child: const Text('Terug naar schema')),
        ),
        Expanded(
          child: TextButton(
              onPressed: naarSchema, child: const Text('Schema bekijken')),
        ),
      ]),
    ];
  });
}
