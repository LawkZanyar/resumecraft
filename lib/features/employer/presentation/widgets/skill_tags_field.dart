import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

/// Edits a list of skill tags: type a skill and press Enter (or a comma) to
/// add it; tap the x on a chip to remove it.
class SkillTagsField extends StatefulWidget {
  const SkillTagsField({
    super.key,
    required this.label,
    required this.tags,
    required this.onChanged,
    this.hint = 'Type a skill and press Enter',
    this.fieldKey,
  });

  final String label;
  final List<String> tags;
  final ValueChanged<List<String>> onChanged;
  final String hint;
  final Key? fieldKey;

  @override
  State<SkillTagsField> createState() => _SkillTagsFieldState();
}

class _SkillTagsFieldState extends State<SkillTagsField> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _add(String raw) {
    final parts = raw.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty);
    final next = [...widget.tags];
    for (final p in parts) {
      if (!next.any((t) => t.toLowerCase() == p.toLowerCase())) next.add(p);
    }
    _c.clear();
    if (next.length != widget.tags.length) widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: widget.fieldKey,
          controller: _c,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: widget.hint,
            suffixIcon: IconButton(
              tooltip: 'Add skill',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _add(_c.text),
            ),
          ),
          onChanged: (v) {
            if (v.endsWith(',')) _add(v);
          },
          onSubmitted: _add,
        ),
        if (widget.tags.isNotEmpty) ...[
          AppSpacing.gapSm,
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              for (final t in widget.tags)
                InputChip(
                  label: Text(t),
                  onDeleted: () => widget.onChanged([...widget.tags]..remove(t)),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
