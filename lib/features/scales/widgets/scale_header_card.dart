import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/scale.dart';
import '../utils/key_signature_lookup.dart';
import '../utils/solfege_notes.dart';

class ScaleHeaderCard extends StatelessWidget {
  const ScaleHeaderCard({super.key, required this.scale});
  final Scale scale;

  @override
  Widget build(BuildContext context) {
    final signature = KeySignatureLookup.forScale(scale);
    final tonic = SolfegeNotes.display(scale.tonic);
    final mode = scale.mode.isMajor ? 'мажор' : 'минор';
    final signs = signature.signCount == 0
        ? 'Без знаков'
        : '${signature.signCount}${signature.isFlat ? "♭" : "♯"}';
    return Column(children: [
      Text('$tonic $mode',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.displaySmall),
      const SizedBox(height: 10),
      Text('${scale.mode.fullLabelRu} · $signs',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: AppColors.textSecondary)),
    ]);
  }
}
