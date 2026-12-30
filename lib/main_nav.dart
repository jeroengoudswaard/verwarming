import 'dart:async';

import 'package:flutter/material.dart';

import 'app_config.dart';
import 'teksten.dart';
import 'screens/meer_scherm.dart';
import 'screens/status_scherm.dart';
import 'screens/thuis_scherm.dart';
import 'services/evohome_repository.dart';
import 'services/meldingen_service.dart';
import 'theme/app_theme.dart';

/// Drie tabs. Ververst bij openen, bij terugkeren en elke vijf minuten
/// zolang de app in beeld is.
class MainNav extends StatefulWidget {
  final AppConfig config;
  final EvohomeRepository repo;
  final MeldingenService meldingen;
  const MainNav(
      {super.key,
      required this.config,
      required this.repo,
      required this.meldingen});

  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) => widget.repo.ververs());
  }

  void _startTimer() {
    _timer?.cancel();
    // Elke minuut: de repository bepaalt zelf of er echt ververst mag worden,
    // en teksten als "tot 22:30" blijven kloppen.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      widget.repo.ververs();
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      widget.repo.ververs();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = Theme.of(context).brightness == Brightness.dark;
    final tx = AppStrings.of(context);
    final repo = widget.repo;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final n = repo.storingen.length;
        Widget bel(IconData i) => Badge(
              isLabelVisible: n > 0,
              label: Text('$n'),
              backgroundColor: AppKleuren.gevaar(d),
              textColor: d ? AppKleuren.donkerAchtergrond1 : Colors.white,
              child: Icon(i),
            );
        return Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(index: _tab, children: [
              ThuisScherm(repo: repo, naarStatus: () => setState(() => _tab = 1)),
              StatusScherm(repo: repo),
              MeerScherm(
                  config: widget.config, repo: repo, meldingen: widget.meldingen),
            ]),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              NavigationDestination(
                  icon: const Icon(Icons.home_outlined),
                  selectedIcon: const Icon(Icons.home),
                  label: tx.tabThuis),
              NavigationDestination(
                  icon: bel(Icons.notifications_outlined),
                  selectedIcon: bel(Icons.notifications),
                  label: tx.tabStatus),
              NavigationDestination(
                  icon: const Icon(Icons.menu), label: tx.tabMeer),
            ],
          ),
        );
      },
    );
  }
}
