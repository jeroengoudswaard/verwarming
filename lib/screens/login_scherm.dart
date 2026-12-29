import 'package:flutter/material.dart';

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
  String? _fout;

  @override
  void dispose() {
    _email.dispose();
    _wachtwoord.dispose();
    super.dispose();
  }

  Future<void> _logIn() async {
    if (_bezig) return;
    if (_email.text.trim().isEmpty || _wachtwoord.text.isEmpty) {
      setState(() => _fout = 'Vul je e-mailadres en wachtwoord in.');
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
            e is EvohomeFout ? e.tekst : 'Inloggen lukt niet. Probeer het opnieuw.');
      }
    } finally {
      if (mounted) setState(() => _bezig = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = isDonker(context);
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
                  const Text('Inloggen bij je Evohome',
                      style: TextStyle(
                          fontSize: 32,
                          height: 1.2,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 12),
                  Text(
                      'Gebruik je account van Total Connect Comfort, hetzelfde als in de Evohome-app.',
                      style: bijtekst(d).copyWith(fontSize: AppMaten.fsGroot)),
                  const SizedBox(height: 24),
                  TextField(
                    controller: _email,
                    enabled: !_bezig,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username],
                    decoration: const InputDecoration(labelText: 'E-mailadres'),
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
                      labelText: 'Wachtwoord',
                      suffixIcon: IconButton(
                        tooltip: _zichtbaar
                            ? 'Wachtwoord verbergen'
                            : 'Wachtwoord tonen',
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
                      child: Text(_fout!,
                          style: TextStyle(
                              fontSize: AppMaten.fsGroot,
                              color: AppKleuren.gevaar(d))),
                    ),
                  const SizedBox(height: 20),
                  PrimaryButton(
                      donker: d,
                      breed: true,
                      tekst: _bezig ? 'Bezig met inloggen' : 'Inloggen',
                      onPressed: _bezig ? null : _logIn),
                  if (!opnieuw)
                    TextButton(
                        onPressed:
                            _bezig ? null : () => widget.repo.zetDemo(true),
                        child: const Text('Eerst rondkijken in de demo')),
                  const SizedBox(height: 12),
                  Text(
                      'Je wachtwoord wordt niet bewaard. De app bewaart alleen een versleutelde toegangssleutel op je telefoon.',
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
