import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_config.dart';
import 'teksten.dart';
import 'main_nav.dart';
import 'screens/login_scherm.dart';
import 'services/evohome_repository.dart';
import 'services/meldingen_service.dart';
import 'theme/app_theme.dart';

class VerwarmingApp extends StatelessWidget {
  final AppConfig config;
  final EvohomeRepository repo;
  final MeldingenService meldingen;

  const VerwarmingApp(
      {super.key,
      required this.config,
      required this.repo,
      required this.meldingen});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: config,
        builder: (context, _) => MaterialApp(
          // Zelfde naam als onder het icoon: volgt Android, niet de app-taal.
          onGenerateTitle: (_) => AppStrings(
                  nl: AppStrings.kiesLocale(WidgetsBinding
                              .instance.platformDispatcher.locales)
                          .languageCode ==
                      'nl')
              .verwarming,
          debugShowCheckedModeBanner: false,
          theme: bouwThema(false),
          darkTheme: bouwThema(true),
          themeMode: config.thema,
          locale: config.locale,
          supportedLocales: AppStrings.locales,
          localeListResolutionCallback: (voorkeur, _) =>
              AppStrings.kiesLocale(voorkeur),
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          // Tekstschaal begrenzen, zelfde grens als Gym Tracker.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              alwaysUse24HourFormat: true,
              textScaler: MediaQuery.of(context)
                  .textScaler
                  .clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3),
            ),
            child: child!,
          ),
          home: ListenableBuilder(
            listenable: repo,
            builder: (context, _) => repo.ingelogd
                ? MainNav(config: config, repo: repo, meldingen: meldingen)
                : LoginScherm(repo: repo, meldingen: meldingen),
          ),
        ),
      );
}
