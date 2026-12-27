import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/key_signature_category.dart';
import '../models/key_signature_group.dart';
import '../utils/solfege_notes.dart';

class KeySignatureGroupCard extends StatelessWidget {
  const KeySignatureGroupCard({
    super.key,
    required this.group,
    required this.onTap,
  });

  final KeySignatureGroup group;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (symbol, color) = switch (group.category) {
      KeySignatureCategory.none => ('—', AppColors.primary),
      KeySignatureCategory.sharps => (
          '${group.signCount}♯',
          const Color(0xFF8FDEFF)
        ),
      KeySignatureCategory.flats => (
          '${group.signCount}♭',
          const Color(0xFFFFB8D5)
        ),
    };
    return DecoratedBox(
      decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.divider))),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: onTap,
        title: Text(
            '${SolfegeNotes.display(group.majorScales.first.tonic)} мажор'),
        subtitle: Text(
            '${SolfegeNotes.display(group.minorScales.first.tonic)} минор'),
        leading: Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
              color: color.withValues(alpha: .13),
              borderRadius: BorderRadius.circular(15)),
          alignment: Alignment.center,
          child: Text(symbol,
              semanticsLabel: group.signCountLabel,
              style: TextStyle(
                  color: color, fontSize: 20, fontWeight: FontWeight.w600)),
        ),
        trailing: const Icon(Icons.chevron_right_rounded,
            color: AppColors.textSecondary),
      ),
    );
  }
}
