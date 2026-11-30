import 'package:flutter/material.dart';
import 'translations.dart';

/// English source strings are stable UI keys, never persisted as translated values.
String tr(BuildContext context, String text) =>
    Localizations.maybeLocaleOf(context)?.languageCode == 'ru' ? (russian[text] ?? text) : (text == 'Teammates & Followers Only' ? 'Teammates & Friends Only' : text);

class PickText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextOverflow? overflow;
  final int? maxLines;
  const PickText(this.data, {super.key, this.style, this.textAlign, this.overflow, this.maxLines});
  @override
  Widget build(BuildContext context) => Text(tr(context, data), style: style,
      textAlign: textAlign, overflow: overflow, maxLines: maxLines);
}
