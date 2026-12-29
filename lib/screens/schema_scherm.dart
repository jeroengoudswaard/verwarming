import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/evohome_api.dart';
import '../services/evohome_repository.dart';
import '../teksten.dart';
import '../theme/app_theme.dart';
import '../widgets/common/buttons.dart';
import '../widgets/common/card_container.dart';
import '../widgets/common/dialogs.dart';
import '../widgets/onderdelen.dart';

/// Keuze van de zone waarvan je het schema wilt zien.
class SchemaLijst extends StatelessWidget {
  final EvohomeRepository repo;
  const SchemaLijst({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    return Scaffold(
      appBar: AppBar(title: const Text("Schema's")),
      body: ListenableBuilder(
        listenable: repo,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            for (final z in repo.installatie?.zones ?? const <ZoneInfo>[])
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardContainer(
                  donker: d,
                  padding: EdgeInsets.zero,
                  child: Regel(
                    titel: z.naam,
                    uitleg: _volgende(z.id),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => SchemaScherm(repo: repo, zone: z))),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String _volgende(String id) {
    final v = repo.schema(id)?.volgende(repo.nu());
    return v == null
        ? 'Schema nog niet opgehaald'
        : 'Hierna ${graden(v.graden)} om ${momentTekst(v.moment, repo.nu())}';
  }
}

/// Weekschema van één zone, per dag. Wijzigingen gaan pas naar Evohome met
/// Opslaan; vóór de allereerste bewaart de repository een kopie van alles.
class SchemaScherm extends StatefulWidget {
  final EvohomeRepository repo;
  final ZoneInfo zone;
  const SchemaScherm({super.key, required this.repo, required this.zone});

  @override
  State<SchemaScherm> createState() => _SchemaSchermState();
}

class _SchemaSchermState extends State<SchemaScherm> {
  late int _dag = widget.repo.nu().weekday - 1;
  List<List<Schakelpunt>>? _dagen;
  bool _gewijzigd = false;
  bool _bezig = false;
  bool _vers = false; // pas wijzigen op basis van het actuele schema
  String? _fout;

  EvohomeRepository get repo => widget.repo;

  @override
  void initState() {
    super.initState();
    _neem(repo.schema(widget.zone.id));
    _haal();
  }

  void _neem(Schema? s) =>
      _dagen = s == null ? null : [for (final d in s.dagen) [...d]];

  Future<void> _haal() async {
    setState(() => _fout = null);
    try {
      final s = await repo.haalSchema(widget.zone.id);
      if (!mounted) return;
      setState(() {
        _neem(s);
        _vers = true;
      });
    } on EvohomeFout catch (e) {
      if (mounted) setState(() => _fout = e.tekst);
    }
  }

  void _wijzig(VoidCallback f) => setState(() {
        f();
        for (final d in _dagen!) {
          d.sort();
        }
        _gewijzigd = true;
      });

  Future<void> _bewaar(Schema s) async {
    final m = ScaffoldMessenger.of(context);
    setState(() => _bezig = true);
    try {
      await repo.zetSchema(widget.zone.id, s);
      if (!mounted) return;
      setState(() {
        _neem(s);
        _gewijzigd = false;
      });
      meld(m, 'Schema opgeslagen.');
    } on EvohomeFout catch (e) {
      meld(m, 'Niet gelukt. ${e.tekst}');
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  Future<void> _bewerk([Schakelpunt? p]) async {
    final punten = _dagen![_dag];
    var minuut = p?.minuut ?? 12 * 60;
    var gr = p?.graden ?? 20.0;
    await toonSheet<void>(context,
        titel: p == null ? 'Moment toevoegen' : 'Moment wijzigen',
        sub: hoofdletter(dagNaam(_dag)), inhoud: (c, zet) {
      final bezet =
          punten.any((q) => !identical(q, p) && q.minuut == minuut);
      return [
        Keuze(
          icoon: Icons.schedule,
          titel: Schakelpunt(minuut, gr).tijd,
          rechts: 'Vanaf',
          gekozen: false,
          onTap: () async {
            final k = await showTimePicker(
                context: c,
                initialTime: TimeOfDay(hour: minuut ~/ 60, minute: minuut % 60));
            // De regelaar rekent in stappen van tien minuten.
            if (k != null && c.mounted) {
              zet(() => minuut = k.hour * 60 + k.minute ~/ 10 * 10);
            }
          },
        ),
        GradenTeller(
            waarde: gr,
            min: widget.zone.min,
            max: widget.zone.max,
            onWijzig: (v) => zet(() => gr = v)),
        if (bezet)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Er is al een moment op deze tijd.',
                style: TextStyle(color: AppKleuren.gevaar(isDonker(c)))),
          ),
        PrimaryButton(
          donker: isDonker(c),
          breed: true,
          tekst: p == null ? 'Toevoegen' : 'Klaar',
          onPressed: bezet
              ? null
              : () {
                  Navigator.pop(c);
                  _wijzig(() {
                    if (p != null) punten.remove(p);
                    punten.add(Schakelpunt(minuut, gr));
                  });
                },
        ),
        if (p != null)
          TextButton(
            // Evohome wil minstens één moment per dag.
            onPressed: punten.length <= 1
                ? null
                : () {
                    Navigator.pop(c);
                    _wijzig(() => punten.remove(p));
                  },
            child: const Text('Verwijderen'),
          ),
      ];
    });
  }

  Future<void> _kopieer() async {
    final naar = <int>{};
    await toonSheet<void>(context,
        titel: '${hoofdletter(dagNaam(_dag))} kopiëren naar', inhoud: (c, zet) => [
              for (var i = 0; i < 7; i++)
                if (i != _dag)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(hoofdletter(dagNaam(i))),
                    value: naar.contains(i),
                    onChanged: (v) =>
                        zet(() => v! ? naar.add(i) : naar.remove(i)),
                  ),
              const SizedBox(height: 8),
              PrimaryButton(
                donker: isDonker(c),
                breed: true,
                tekst: 'Kopiëren',
                onPressed: naar.isEmpty
                    ? null
                    : () {
                        Navigator.pop(c);
                        _wijzig(() {
                          for (final i in naar) {
                            _dagen![i] = [..._dagen![_dag]];
                          }
                        });
                      },
              ),
            ]);
  }

  Future<void> _herstel(Schema kopie) async {
    if (await bevestig(context,
        donker: isDonker(context),
        titel: 'Oorspronkelijk schema terugzetten?',
        tekst:
            'Dit is het schema van ${widget.zone.naam} van ${datumTekst(repo.schemaKopieOp!, repo.nu())}, vóór je eerste wijziging in deze app.',
        jaTekst: 'Terugzetten')) {
      await _bewaar(kopie);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final kopie = repo.schemaUitKopie(widget.zone.id);
    return PopScope(
      canPop: !_gewijzigd,
      onPopInvokedWithResult: (weg, _) async {
        if (weg) return;
        final nav = Navigator.of(context);
        if (await bevestig(context,
            donker: d,
            titel: 'Wijzigingen weggooien?',
            tekst: 'Je hebt het schema nog niet opgeslagen.',
            jaTekst: 'Weggooien',
            gevaarlijk: true)) {
          nav.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.zone.naam),
          actions: [
            if (_dagen != null && _vers)
              PopupMenuButton<VoidCallback>(
                tooltip: 'Meer',
                enabled: !_bezig,
                onSelected: (f) => f(),
                itemBuilder: (_) => [
                  PopupMenuItem(
                      value: _kopieer,
                      child: const Text('Dag kopiëren naar andere dagen')),
                  if (kopie != null)
                    PopupMenuItem(
                        value: () => _herstel(kopie),
                        child: const Text('Oorspronkelijk schema terugzetten')),
                ],
              ),
          ],
        ),
        body: _dagen == null ? _leeg(d) : _inhoud(d),
        bottomNavigationBar: _gewijzigd
            ? SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: PrimaryButton(
                      donker: d,
                      breed: true,
                      tekst: _bezig ? 'Bezig met opslaan' : 'Schema opslaan',
                      onPressed: _bezig ? null : () => _bewaar(Schema(_dagen!))),
                ),
              )
            : null,
      ),
    );
  }

  Widget _leeg(bool d) => _fout == null && !_vers
      ? const Center(child: CircularProgressIndicator())
      : LegeStaat(
          donker: d,
          icoon: Icons.calendar_view_week,
          titel: _fout == null ? 'Geen schema' : 'Schema ophalen mislukt',
          uitleg: _fout ?? 'Deze zone heeft geen schema in Evohome.',
          knop: _fout == null
              ? null
              : SecondaryButton(donker: d, tekst: 'Opnieuw', onPressed: _haal));

  Widget _inhoud(bool d) {
    final punten = _dagen![_dag];
    final wijzigbaar = _vers && !_bezig;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Semantics(
                  selected: i == _dag,
                  label: dagNaam(i),
                  excludeSemantics: true,
                  button: true,
                  onTap: () => setState(() => _dag = i),
                  child: Material(
                    color: i == _dag
                        ? AppKleuren.accent(d)
                        : AppKleuren.kaart2(d),
                    borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _dag = i),
                      child: SizedBox(
                        height: 48,
                        child: Center(
                          child: Text(dagNaam(i).substring(0, 2),
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: i == _dag
                                      ? AppKleuren.opAccent(d)
                                      : AppKleuren.tekst(d))),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            if (_fout != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                    'Dit is het bewaarde schema. Wijzigen kan pas als er verbinding is. ${_fout!}',
                    style: bijtekst(d)),
              ),
            for (final p in punten)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CardContainer(
                  donker: d,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  onTap: wijzigbaar ? () => _bewerk(p) : null,
                  child: Row(children: [
                    Expanded(
                        child: Text('vanaf ${p.tijd}',
                            style: const TextStyle(fontSize: AppMaten.fsGroot))),
                    Text(graden(p.graden),
                        style: const TextStyle(
                            fontSize: AppMaten.fsTitel,
                            fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            const SizedBox(height: 4),
            SecondaryButton(
                donker: d,
                breed: true,
                icoon: Icons.add,
                tekst: punten.length >= Schema.maxPerDag
                    ? 'Maximaal ${Schema.maxPerDag} momenten per dag'
                    : 'Moment toevoegen',
                onPressed: wijzigbaar && punten.length < Schema.maxPerDag
                    ? _bewerk
                    : null),
          ],
        ),
      ),
    ]);
  }
}
