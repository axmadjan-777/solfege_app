import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/scale.dart';
import 'key_signature_lookup.dart';
import 'treble_staff_layout.dart';
import 'solfege_notes.dart';

class StaffPaintConfig {
  const StaffPaintConfig({
    this.topPadding = 28,
    this.lineGap = 10,
    this.clefWidth = 34,
    this.accidentalSpacing = 11,
  });

  final double topPadding;
  final double lineGap;
  final double clefWidth;
  final double accidentalSpacing;

  double get staffTop => topPadding;
  double get staffBottom => topPadding + 4 * lineGap;

  double leftInset(int keySignCount) =>
      8 +
      clefWidth +
      (keySignCount == 0 ? 6 : keySignCount * accidentalSpacing + 8);
}

abstract final class StaffPaintHelpers {
  static void drawStaffLines(
    Canvas canvas,
    Size size,
    StaffPaintConfig config,
    double leftInset,
  ) {
    final paint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: .64)
      ..strokeWidth = 1;
    for (var i = 0; i < 5; i++) {
      final y = config.topPadding + i * config.lineGap;
      canvas.drawLine(Offset(leftInset, y), Offset(size.width - 8, y), paint);
    }
  }

  static void drawTrebleClef(Canvas canvas, StaffPaintConfig config) {
    final gLineY = TrebleStaffLayout.yForMidi(
      TrebleStaffLayout.referenceMidi,
      topPadding: config.topPadding,
      lineGap: config.lineGap,
    );
    final clef = TextPainter(
      text: TextSpan(
        text: '𝄞',
        style: TextStyle(
          fontFamily: 'NotoMusic',
          fontSize: config.lineGap * 5,
          color: AppColors.textPrimary,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    const x = 10.0;
    final y = gLineY - clef.height * .6;
    clef.paint(canvas, Offset(x, y));
    clef.dispose();
  }

  static void drawKeySignature(
    Canvas canvas,
    Scale scale,
    StaffPaintConfig config,
  ) {
    final info = KeySignatureLookup.forScale(scale);
    if (info.signCount == 0) return;
    final symbol = TrebleStaffLayout.accidentalSymbol(info.category);
    final midis = TrebleStaffLayout.keySignatureMidis(scale);
    final noteNames = TrebleStaffLayout.keySignatureNoteNames(scale);
    var x = 15 + config.clefWidth;
    for (var i = 0; i < midis.length; i++) {
      final y = TrebleStaffLayout.yForWrittenNote(
        midis[i],
        noteNames[i],
        topPadding: config.topPadding,
        lineGap: config.lineGap,
      );
      _drawAccidental(canvas, Offset(x, y), symbol);
      x += config.accidentalSpacing;
    }
  }

  /// An accidental replaces the whole key-signature alteration for a letter.
  static String accidentalFor(String name, {Scale? scale}) {
    final letter = SolfegeNotes.letterIndex(name);
    final key = scale == null
        ? null
        : TrebleStaffLayout.keySignatureNoteNames(scale)
            .where((n) => SolfegeNotes.letterIndex(n) == letter)
            .firstOrNull;
    if (name == (key ?? SolfegeNotes.naturalNames[letter])) return '';
    if (name.endsWith('-дубль-диез')) return '𝄪';
    if (name.endsWith('-дубль-бемоль')) return '𝄫';
    if (name.endsWith('-диез')) return '♯';
    if (name.endsWith('-бемоль')) return '♭';
    return '♮';
  }

  static void drawNoteAccidental(Canvas canvas, Offset note, String sign) {
    if (sign.isEmpty) return;
    final width = sign == '𝄪' || sign == '𝄫' ? 21.0 : 17.5;
    _drawAccidental(canvas, Offset(note.dx - width, note.dy), sign);
  }

  static void drawNoteHead(
    Canvas canvas,
    Offset center, {
    required bool filled,
    double width = 12,
    double height = 9,
  }) {
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    if (filled) {
      canvas.drawOval(
        rect,
        Paint()
          ..color = AppColors.textPrimary
          ..style = PaintingStyle.fill,
      );
    } else {
      canvas.drawOval(
        rect,
        Paint()
          ..color = AppColors.textPrimary
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4,
      );
    }
  }

  static void drawLedgerLines(
    Canvas canvas,
    double x,
    double noteY,
    StaffPaintConfig config,
  ) {
    final paint = Paint()
      ..color = AppColors.textSecondary.withValues(alpha: .64)
      ..strokeWidth = 1;
    final ledgerLines = TrebleStaffLayout.ledgerLineYsForY(
      noteY,
      topPadding: config.topPadding,
      lineGap: config.lineGap,
    );
    const ledgerWidth = 25.0;

    for (final ledgerY in ledgerLines) {
      canvas.drawLine(
        Offset(x - ledgerWidth / 2, ledgerY),
        Offset(x + ledgerWidth / 2, ledgerY),
        paint,
      );
    }
  }

  static void drawResolutionArc(
    Canvas canvas,
    Offset from,
    Offset to,
  ) {
    final paint = Paint()
      ..color = AppColors.coral.withValues(alpha: 0.85)
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;

    final midX = (from.dx + to.dx) / 2;
    final lift = math.min(18.0, (to.dx - from.dx).abs() * 0.35 + 10);
    final control = Offset(midX, math.min(from.dy, to.dy) - lift);
    final path = Path()
      ..moveTo(from.dx, from.dy)
      ..quadraticBezierTo(control.dx, control.dy, to.dx, to.dy);
    canvas.drawPath(path, paint);

    const arrowSize = 4.0;
    final angle = math.atan2(to.dy - control.dy, to.dx - control.dx);
    final head = Path()
      ..moveTo(to.dx, to.dy)
      ..lineTo(
        to.dx - arrowSize * math.cos(angle - math.pi / 6),
        to.dy - arrowSize * math.sin(angle - math.pi / 6),
      )
      ..moveTo(to.dx, to.dy)
      ..lineTo(
        to.dx - arrowSize * math.cos(angle + math.pi / 6),
        to.dy - arrowSize * math.sin(angle + math.pi / 6),
      );
    canvas.drawPath(head, paint);
  }

  static void drawDegreeLabel(
    Canvas canvas,
    Offset center,
    String label,
  ) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          fontFamily: 'Onest',
          fontFamilyFallback: ['NotoMusic'],
          height: 1.15,
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(center.dx - tp.width / 2, center.dy - 18));
    tp.dispose();
  }

  static void _drawAccidental(Canvas canvas, Offset center, String symbol) {
    final tp = TextPainter(
      text: TextSpan(
        text: symbol,
        style: const TextStyle(
          fontFamily: 'NotoMusic',
          height: 1,
          fontSize: 20,
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(
        canvas,
        Offset(
            center.dx,
            center.dy -
                tp.height / 2 -
                (symbol == '♭' || symbol == '𝄫' ? 4 : 1)));
    tp.dispose();
  }
}
