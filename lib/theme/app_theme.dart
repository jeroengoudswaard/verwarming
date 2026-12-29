import 'package:flutter/material.dart';

/// Kleurenpalet, overgenomen uit Gym Tracker: warm oranje op een koel
/// leisteen-grijs. Helpers nemen `donker` mee zodat elk scherm
/// met één bool de juiste kleur pakt.
class AppKleuren {
  AppKleuren._();

  // ─── DONKERE MODUS ───────────────────────────────────────
  static const donkerAchtergrond1 = Color(0xFF0F1216);
  static const donkerAchtergrond2 = Color(0xFF151A20);
  static const donkerKaart        = Color(0xFF1B2129);
  static const donkerKaartRand    = Color(0xFF2A323D);
  static const donkerKaart2       = Color(0xFF222A34);
  static const donkerTekst        = Color(0xFFF3F5F7);
  static const donkerTekstZacht   = Color(0xFFB4BEC9);
  static const donkerTekstMos     = Color(0xFF8994A1);
  static const donkerAccent       = Color(0xFFFF8A3D);
  static const donkerSucces       = Color(0xFF4ADE80);
  static const donkerGevaar       = Color(0xFFFF6B6B);

  // ─── LICHTE MODUS ────────────────────────────────────────
  static const lichtAchtergrond1  = Color(0xFFF3F4F6);
  static const lichtAchtergrond2  = Color(0xFFECEEF1);
  static const lichtKaart         = Color(0xFFFFFFFF);
  static const lichtKaartRand     = Color(0xFFE1E5EA);
  static const lichtKaart2        = Color(0xFFF1F3F6);
  static const lichtTekst         = Color(0xFF161B22);
  static const lichtTekstZacht    = Color(0xFF424C58);
  static const lichtTekstMos      = Color(0xFF5F6975);
  static const lichtAccent        = Color(0xFFEA6A14);
  static const lichtSucces        = Color(0xFF16A34A);
  static const lichtGevaar        = Color(0xFFDC2626);

  // ─── HELPERS ─────────────────────────────────────────────
  static Color achtergrond1(bool d) => d ? donkerAchtergrond1 : lichtAchtergrond1;
  static Color achtergrond2(bool d) => d ? donkerAchtergrond2 : lichtAchtergrond2;
  static Color kaart(bool d)        => d ? donkerKaart        : lichtKaart;
  static Color kaartRand(bool d)    => d ? donkerKaartRand    : lichtKaartRand;
  static Color kaart2(bool d)       => d ? donkerKaart2       : lichtKaart2;
  static Color tekst(bool d)        => d ? donkerTekst        : lichtTekst;
  static Color tekstZacht(bool d)   => d ? donkerTekstZacht   : lichtTekstZacht;
  static Color tekstMos(bool d)     => d ? donkerTekstMos     : lichtTekstMos;
  static Color accent(bool d)       => d ? donkerAccent       : lichtAccent;
  static Color succes(bool d)       => d ? donkerSucces       : lichtSucces;
  static Color gevaar(bool d)       => d ? donkerGevaar       : lichtGevaar;

  /// Tekst en iconen op het accent. Ook in het licht donker: wit op
  /// #EA6A14 haalt te weinig contrast.
  static Color opAccent(bool d) => d ? donkerAchtergrond1 : lichtTekst;

  /// Accent als tekstkleur; in het licht is oranje op wit slecht leesbaar.
  static Color accentTekst(bool d) => d ? donkerAccent : lichtTekst;

  /// Zachte vlakken achter een gekozen optie of een waarschuwing.
  static Color accentVlak(bool d) =>
      d ? const Color(0xFF3A2618) : const Color(0xFFFCE8DA);
  static Color gevaarVlak(bool d) =>
      d ? const Color(0xFF3A2024) : const Color(0xFFFDECEC);
}

/// Maten-schaal, overgenomen van strokes_gained (AppMaten).
class AppMaten {
  AppMaten._();

  static const double radiusKlein  = 8;
  static const double radiusMiddel = 12;
  static const double radiusGroot  = 16;
  static const double radiusSheet  = 18;

  static const double fsKlein = 12;
  static const double fsBasis = 14;
  static const double fsGroot = 16;
  static const double fsCijfer = 28;
  static const double fsTitel = 22;
  static const double fsGrootCijfer = 64;
}

InputBorder _veldRand(Color kleur, double dikte) => UnderlineInputBorder(
      borderRadius: BorderRadius.circular(AppMaten.radiusMiddel),
      borderSide: dikte == 0
          ? BorderSide.none
          : BorderSide(color: kleur, width: dikte),
    );

ThemeData bouwThema(bool donker) {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppKleuren.accent(donker),
    brightness: donker ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: AppKleuren.accent(donker),
    onPrimary: AppKleuren.opAccent(donker),
    surface: AppKleuren.achtergrond1(donker),
    onSurface: AppKleuren.tekst(donker),
    error: AppKleuren.gevaar(donker),
  );
  // Roboto zonder de ruime letterafstand van Material 3.
  const strak = TextStyle(letterSpacing: 0);
  return ThemeData(
    colorScheme: scheme,
    textTheme: const TextTheme(
        bodyLarge: strak,
        bodyMedium: strak,
        bodySmall: strak,
        labelLarge: strak,
        titleMedium: strak),
    useMaterial3: true,
    fontFamily: 'Roboto',
    // Onderbalk: dezelfde letter als de rest, zonder de brede M3-spatiëring.
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppKleuren.kaart(donker),
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppKleuren.accent(donker),
      iconTheme: WidgetStateProperty.resolveWith((st) => IconThemeData(
          color: st.contains(WidgetState.selected)
              ? AppKleuren.opAccent(donker)
              : AppKleuren.tekstZacht(donker))),
      labelTextStyle: WidgetStateProperty.resolveWith((st) => TextStyle(
            fontFamily: 'Roboto',
            fontSize: AppMaten.fsKlein,
            letterSpacing: 0,
            fontWeight: st.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
            color: st.contains(WidgetState.selected)
                ? AppKleuren.accentTekst(donker)
                : AppKleuren.tekstZacht(donker),
          )),
    ),
    // Segmenten blijven op één regel ("Systeem" brak af in "Systee/m").
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(const TextStyle(
            fontFamily: 'Roboto',
            fontSize: AppMaten.fsBasis,
            fontWeight: FontWeight.w600,
            letterSpacing: 0)),
        padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 8)),
      ),
    ),
    scaffoldBackgroundColor: AppKleuren.achtergrond1(donker),
    appBarTheme: AppBarTheme(
      backgroundColor: AppKleuren.achtergrond1(donker),
      foregroundColor: AppKleuren.tekst(donker),
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppKleuren.tekst(donker),
        fontSize: AppMaten.fsTitel,
        fontWeight: FontWeight.w700,
      ),
    ),
    // Gevuld veld ZONDER omlijning: het zwevende label staat dan binnen het
    // vlak. Met OutlineInputBorder zweeft het label half boven het veld en
    // werd het afgeknipt (zichtbaar in de schema-editor).
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppKleuren.kaart(donker),
      floatingLabelStyle: TextStyle(color: AppKleuren.tekstZacht(donker)),
      labelStyle: TextStyle(color: AppKleuren.tekstZacht(donker)),
      // Dunne rand: velden op de paginaachtergrond (zoals de schemanaam)
      // hadden dezelfde kleur als de achtergrond en waren onzichtbaar.
      border: _veldRand(AppKleuren.kaartRand(donker), 1),
      enabledBorder: _veldRand(AppKleuren.tekstMos(donker), 1),
      focusedBorder: _veldRand(AppKleuren.accent(donker), 2),
      disabledBorder: _veldRand(AppKleuren.kaartRand(donker), 1),
      errorBorder: _veldRand(AppKleuren.gevaar(donker), 1),
      focusedErrorBorder: _veldRand(AppKleuren.gevaar(donker), 2),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppKleuren.tekst(donker),
      contentTextStyle: TextStyle(
          fontFamily: 'Roboto',
          fontSize: AppMaten.fsBasis,
          color: AppKleuren.achtergrond1(donker)),
      actionTextColor:
          donker ? const Color(0xFFA84300) : AppKleuren.donkerAccent,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppKleuren.kaart(donker),
      modalBackgroundColor: AppKleuren.kaart(donker),
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppMaten.radiusSheet)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
            foregroundColor: AppKleuren.accentTekst(donker),
            minimumSize: const Size(48, 48))),
    dividerColor: AppKleuren.kaartRand(donker),
  );
}
