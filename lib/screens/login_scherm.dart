import 'package:flutter/material.dart';

import '../teksten.dart';
import '../services/evohome_api.dart';
import '../services/evohome_repository.dart';
import '../services/meldingen_service.dart';
import '../theme/app_theme.dart';
import '../widgets/common/buttons.dart';
import '../widgets/onderdelen.dart';

class LoginScherm extends StatefulWidget {
  final EvohomeRepository repo;

  /// Alleen bij de eerste keer: vraagt daarna toestemming voor meldingen.
  final MeldingenService? meldingen;
  const LoginScherm({super.key, required this.repo, this.meldingen});

  @override
  State<LoginScherm> createState() => _LoginSchermState();
}

class _LoginSchermState extends State<LoginScherm> {
  late final _email = TextEditingController(text: widget.repo.email);
  final _wachtwoord = TextEditingController();
  bool _zichtbaar = false;
  bool _bezig = false;
  String Function(AppStrings tx)? _fout;

  @override
  void dispose() {
    _email.dispose();
    _wachtwoord.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (_bezig) return;
    if (_email.text.trim().isEmpty || _wachtwoord.text.isEmpty) {
      setState(() => _fout = (tx) => tx.inlogLeeg);
      return;
    }
    setState(() {
      _bezig = true;
      _fout = null;
    });
    final nav = Navigator.of(context);
    try {
      await widget.repo.logIn(_email.text.trim(), _wachtwoord.text);
      await widget.meldingen?.vraagToestemming();
      if (mounted && nav.canPop()) nav.pop();
    } catch (e) {
      debugPrint('Inloggen: $e');
      if (mounted) {
        setState(() => _fout =
            (tx) => e is EvohomeFout ? tx.fout(e) : tx.inlogMislukt);
      }
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
    final tx = AppStrings.of(context);
    final opnieuw = Navigator.of(context).canPop();
    return Scaffold(
      appBar: opnieuw ? AppBar() : null,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Icon(Icons.local_fire_department,
                        size: 64, color: AppKleuren.accent(d)),
                  ),
                  const SizedBox(height: 12),
                  Text(tx.inlogTitel,
                      style: const TextStyle(
                          fontSize: 32,
                          height: 1.2,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Text(tx.inlogUitleg,
                      style: bijtekst(d).copyWith(fontSize: AppMaten.fsGroot)),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    enabled: !_bezig,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username],
                    decoration: InputDecoration(labelText: tx.email),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _wachtwoord,
                    enabled: !_bezig,
                    obscureText: !_zichtbaar,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _logIn(),
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: tx.wachtwoord,
                      suffixIcon: IconButton(
                        tooltip: _zichtbaar
                            ? tx.wachtwoordVerbergen
                            : tx.wachtwoordTonen,
                        icon: Icon(_zichtbaar
                            ? Icons.visibility_off
                            : Icons.visibility),
                        onPressed: () => setState(() => _zichtbaar = !_zichtbaar),
                      ),
                    ),
                  ),
                  if (_fout != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_fout!(tx),
                          style: TextStyle(
                              fontSize: AppMaten.fsGroot,
                              color: AppKleuren.gevaar(d))),
                    ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                      donker: d,
                      breed: true,
                      tekst: _bezig ? tx.inlogBezig : tx.inloggen,
                      onPressed: _bezig ? null : _logIn),
                  if (!opnieuw)
                    TextButton(
                        onPressed:
                            _bezig ? null : () => widget.repo.zetDemo(true),
                        child: Text(tx.eerstDemo)),
                  const SizedBox(height: 12),
                  Text(tx.wachtwoordUitleg,
                      style: bijtekst(d)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
