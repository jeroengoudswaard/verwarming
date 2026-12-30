import 'package:flutter/material.dart';
import '../../teksten.dart';
import '../../theme/app_theme.dart';

/// Ja/nee-dialoog. [gevaarlijk] kleurt de bevestigknop rood.
Future<bool> bevestig(
  BuildContext context, {
  required bool donker,
  required String titel,
  String? tekst,
  required String jaTekst,
  bool gevaarlijk = false,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppKleuren.kaart(donker),
      title: Text(titel),
      content: tekst == null ? null : Text(tekst),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(AppStrings.of(ctx).annuleren)),
        FilledButton(
          style: gevaarlijk
              ? FilledButton.styleFrom(
                  backgroundColor: AppKleuren.gevaar(donker),
                  foregroundColor: Colors.white)
              : null,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(jaTekst),
        ),
      ],
    ),
  );
  return r ?? false;
}

void toonMelding(BuildContext context, String tekst, {SnackBarAction? actie}) =>
    meld(ScaffoldMessenger.of(context), tekst, actie: actie);

/// Variant voor als het scherm of sheet intussen gesloten kan zijn.
void meld(ScaffoldMessengerState m, String tekst, {SnackBarAction? actie}) => m
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(
      content: Text(tekst), action: actie, behavior: SnackBarBehavior.floating));
