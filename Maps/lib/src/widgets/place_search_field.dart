import 'package:flutter/material.dart';
import 'map_style.dart';

class PlaceSearchField extends StatelessWidget {
  const PlaceSearchField({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onClear,
    required this.busy,
    required this.hint,
    this.embedded = false,
  });
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final bool busy;
  final String hint;
  final bool embedded;
  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: busy
            ? const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              )
            : controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                onPressed: onClear,
                icon: const Icon(Icons.close, size: 18),
              ),
        border: embedded
            ? InputBorder.none
            : OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
                borderSide: BorderSide.none,
              ),
        enabledBorder: embedded ? InputBorder.none : null,
        focusedBorder: embedded ? InputBorder.none : null,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
      ),
    );
    if (embedded) return field;
    return MapSurface(radius: 24, child: field);
  }
}
