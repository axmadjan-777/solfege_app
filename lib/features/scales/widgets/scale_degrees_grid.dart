import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/scale.dart';
import 'scale_degree_chip.dart';

class ScaleDegreesGrid extends StatelessWidget {
  const ScaleDegreesGrid(
      {super.key,
      required this.scale,
      this.activeIndex,
      this.onPlay,
      this.descending = false});

  final Scale scale;
  final int? activeIndex;
  final ValueChanged<int>? onPlay;
  final bool descending;

  @override
  Widget build(BuildContext context) {
    final highlighted = scale.mode.highlightedDegrees;
    final notes = descending && scale.descendingNotes != null
        ? scale.descendingNotes!.reversed.toList()
        : scale.notes;
    return LayoutBuilder(builder: (context, constraints) {
      final minWidth = MediaQuery.textScalerOf(context).scale(40);
      final count = math.min(7,
          math.max(1, ((constraints.maxWidth + 5) / (minWidth + 5)).floor()));
      final width = (constraints.maxWidth - 5 * (count - 1)) / count;
      return Wrap(
        spacing: 5,
        runSpacing: 8,
        children: [
          for (var i = 0; i < Scale.degrees.length; i++)
            SizedBox(
              width: width,
              child: ScaleDegreeChip(
                degree: Scale.degrees[i],
                note: notes[i],
                onTap: onPlay == null ? null : () => onPlay!(i),
                isPlaying: i == activeIndex,
                isHighlighted: highlighted.contains(Scale.degrees[i]),
              ),
            ),
        ],
      );
    });
  }
}
