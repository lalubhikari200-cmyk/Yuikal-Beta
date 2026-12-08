import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

/// The search bar used on Home and Search.
class SearchField extends StatelessWidget {
  const SearchField({super.key, this.controller, this.onChanged, this.onSubmitted});

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: color),
        );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      textInputAction: TextInputAction.search,
      inputFormatters: [LengthLimitingTextInputFormatter(100)],
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      style: TextStyle(fontSize: 15, color: palette.text),
      decoration: InputDecoration(
        hintText: 'Search anime...',
        hintStyle: TextStyle(color: palette.mutedText),
        prefixIcon: Icon(Icons.search_rounded, color: palette.violet),
        filled: true,
        fillColor: palette.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 15),
        enabledBorder: border(palette.border),
        focusedBorder: border(palette.violet),
      ),
    );
  }
}
