import 'package:flutter/material.dart';

import '../../scales/utils/staff_paint_helpers.dart';
import '../../scales/utils/solfege_notes.dart';
import '../logic/note_pitch.dart';
import '../logic/staff_geometry.dart';
import 'trainer_palette.dart';

class SheetMusicWidget extends StatefulWidget {
  const SheetMusicWidget({
    super.key,
    required this.notes,
    required this.showLabels,
    required this.activeIndex,
    required this.solvedCount,
    this.lineGap = 12,
  });

  final List<String> notes;
  final bool showLabels;
  final int activeIndex;
  final int solvedCount;
  final double lineGap;

  @override
  State<SheetMusicWidget> createState() => _SheetMusicWidgetState();
}

class _SheetMusicWidgetState extends State<SheetMusicWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.stop();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lineColor = Theme.of(context).brightness == Brightness.dark
        ? TrainerPalette.line
        : Colors.black;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        return CustomPaint(
          painter: _StaffPainter(
            notes: widget.notes,
            showLabels: widget.showLabels,
            activeIndex: widget.activeIndex,
            solvedCount: widget.solvedCount,
            lineGap: widget.lineGap,
            lineColor: lineColor,
            pulse: _pulse.value,
          ),
          child: const SizedBox(height: 132, width: double.infinity),
        );
      },
    );
  }
}

class _StaffPainter extends CustomPainter {
  _StaffPainter({
    required this.notes,
    required this.showLabels,
    required this.activeIndex,
    required this.solvedCount,
    required this.lineGap,
    required this.lineColor,
    required this.pulse,
  });

  final List<String> notes;
  final bool showLabels;
  final int activeIndex;
  final int solvedCount;
  final double lineGap;
  final Color lineColor;
  final double pulse;

  static const _top = 36.0;

  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = lineColor.withValues(alpha: .46)
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = _top + i * lineGap;
      canvas.drawLine(Offset(2, y), Offset(size.width - 8, y), linePaint);
    }
    StaffPaintHelpers.drawTrebleClef(
        canvas, StaffPaintConfig(topPadding: _top, lineGap: lineGap));
    final count = notes.length;
    if (count == 0) return;
    const start = 74.0;
    final step = count == 1 ? 0.0 : (size.width - start - 24) / (count - 1);
    for (var i = 0; i < count; i++) {
      final position = writtenPosition(notes[i]);
      final y = staffNoteY(position, top: _top, lineGap: lineGap);
      final x = start + step * i;
      final config = StaffPaintConfig(topPadding: _top, lineGap: lineGap);
      StaffPaintHelpers.drawLedgerLines(canvas, x, y, config);
      final sign =
          StaffPaintHelpers.accidentalFor(shortName(notes[i]).toLowerCase());
      StaffPaintHelpers.drawNoteAccidental(canvas, Offset(x, y), sign);
      final passed = i < solvedCount;
      final active = i == activeIndex && i >= solvedCount;
      final color = passed
          ? TrainerPalette.green
          : active
              ? TrainerPalette.blue
              : TrainerPalette.muted;
      final scale = active ? 1 + pulse * 0.18 : 1.0;
      final head = Rect.fromCenter(
        center: Offset(x, y),
        width: 16 * scale,
        height: 11 * scale,
      );
      if (active) {
        canvas.drawOval(
            head.inflate(2),
            Paint()
              ..color = color.withValues(alpha: .65)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
      }
      canvas.drawOval(head, Paint()..color = color);
      final side = position < 0 ? 1 : -1;
      canvas.drawLine(
        Offset(x + side * 7 * scale, y),
        Offset(x + side * 7 * scale, y - side * 28),
        Paint()
          ..color = color
          ..strokeWidth = 1.4,
      );
      if (showLabels) _label(canvas, notes[i], x, size.height - 4);
    }
  }

  void _label(Canvas canvas, String note, double x, double baseline) {
    final painter = TextPainter(
      text: TextSpan(
        text: SolfegeNotes.display(shortName(note)),
        style: const TextStyle(
            fontFamily: 'Onest',
            fontFamilyFallback: ['NotoMusic'],
            height: 1.12,
            color: TrainerPalette.muted,
            fontSize: 11),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
        canvas, Offset(x - painter.width / 2, baseline - painter.height));
  }

  @override
  bool shouldRepaint(covariant _StaffPainter oldDelegate) {
    return oldDelegate.pulse != pulse ||
        oldDelegate.activeIndex != activeIndex ||
        oldDelegate.solvedCount != solvedCount ||
        oldDelegate.showLabels != showLabels ||
        oldDelegate.lineGap != lineGap ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.notes != notes;
  }
}
