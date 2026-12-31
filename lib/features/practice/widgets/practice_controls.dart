import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../../scales/utils/solfege_notes.dart';
import '../../scales/utils/staff_paint_helpers.dart';
import '../../scales/utils/treble_staff_layout.dart';
import '../trainers/note_reading.dart';

class AnswerGrid extends StatelessWidget {
  const AnswerGrid(
      {super.key,
      required this.options,
      required this.onPick,
      this.compact = false});
  final bool compact;
  final List<String> options;
  final ValueChanged<String> onPick;

  static const _details = {
    'м3': 'Малая · 3 полутона',
    'б3': 'Большая · 4 полутона',
    'ч5': 'Чистая квинта',
    'большое': 'Мажорное',
    'малое': 'Минорное',
  };

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final duo = options.length == 2;
        final short = options.every((o) => o.length <= 4);
        final long = options.any((o) => o.length > 21);
        final minWidth = MediaQuery.textScalerOf(context).scale(short
            ? 58
            : long
                ? 260
                : 127);
        final count = compact && short
            ? (box.maxWidth >= 480 ? options.length : 4)
            : duo && !long
                ? 2
                : (box.maxWidth / minWidth).floor().clamp(1, options.length);
        final gap = short && !duo ? 8.0 : 12.0;
        final width = (box.maxWidth - gap * (count - 1)) / count;
        return Wrap(
          alignment: WrapAlignment.center,
          spacing: gap,
          runSpacing: 10,
          children: [
            for (final option in options)
              SizedBox(
                width: width,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: Size(
                        0,
                        compact
                            ? 52
                            : duo
                                ? 106
                                : short
                                    ? 72
                                    : 62),
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.textPrimary,
                    padding: EdgeInsets.symmetric(
                        horizontal: short ? 4 : 9, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(duo ? 23 : 16)),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  onPressed: () => onPick(option),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (compact)
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(option,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w600)))
                    else
                      Text(option,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: duo ? 20 : 17,
                              fontWeight: FontWeight.w600)),
                    if (duo && _details.containsKey(option)) ...[
                      const SizedBox(height: 6),
                      Text(_details[option]!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: AppColors.textSecondary, fontSize: 14)),
                    ]
                  ]),
                ),
              ),
          ],
        );
      });
}

class PulsePad extends StatelessWidget {
  const PulsePad(
      {super.key,
      required this.taps,
      required this.beats,
      required this.onTap});
  final int taps;
  final int beats;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final diameter = MediaQuery.sizeOf(context).height < 700 ? 172.0 : 228.0;
    return Column(children: [
      WaveField(
          open: true,
          height: diameter + 24,
          child: SizedBox.square(
            dimension: diameter,
            child: Stack(alignment: Alignment.center, children: [
              const Positioned.fill(
                  child: DecoratedBox(
                      decoration: BoxDecoration(
                color: Color(0xE31A1938),
                shape: BoxShape.circle,
              ))),
              Positioned.fill(
                  child: CircularProgressIndicator(
                value: taps / beats,
                strokeWidth: 4,
                strokeCap: StrokeCap.round,
                backgroundColor: const Color(0xFF393657),
              )),
              Padding(
                  padding: EdgeInsets.all(diameter * .13),
                  child: Material(
                    shape: const CircleBorder(
                        side: BorderSide(color: Color(0xFF8980BD))),
                    color: const Color(0xFF39315F),
                    child: InkWell(
                      key: const Key('stage-pulse'),
                      customBorder: const CircleBorder(),
                      onTap: onTap,
                      child: Center(
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.monitor_heart_outlined,
                                        size: 33, color: AppColors.primary),
                                    const SizedBox(height: 8),
                                    const Text('В такт',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 21)),
                                    Text('Доля ($taps из $beats)',
                                        style: const TextStyle(
                                            color: AppColors.textSecondary)),
                                  ]))),
                    ),
                  )),
            ]),
          )),
      const SizedBox(height: 18),
      Wrap(spacing: 16, runSpacing: 8, children: [
        for (var i = 1; i <= beats; i++)
          CircleAvatar(
            radius: 19,
            backgroundColor: i <= taps ? AppColors.primary : AppColors.surface,
            foregroundColor:
                i <= taps ? AppColors.textOnAccent : AppColors.textSecondary,
            child: Text('$i'),
          )
      ]),
    ]);
  }
}

/// One chromatic octave beginning on C. Keys are indexed by sounding pitch,
/// so a transposed interval may start on a black key or cross middle C.
class PracticePiano extends StatelessWidget {
  const PracticePiano(
      {super.key,
      required this.selected,
      required this.onKey,
      this.start = 60,
      this.highest = 71,
      this.keyLabels,
      this.color = AppColors.primary});
  final List<int> selected;
  final ValueChanged<int> onKey;
  final int start;
  final int highest;
  final Map<int, String>? keyLabels;
  final Color color;
  bool _white(int midi) => SolfegeNotes.naturalPitchClasses.contains(midi % 12);

  @override
  Widget build(BuildContext context) {
    final whites = [
      for (var m = start; m <= highest; m++)
        if (_white(m)) m
    ];
    return LayoutBuilder(builder: (context, box) {
      final width = box.maxWidth / whites.length;
      return SizedBox(
          height: 136,
          child: Stack(children: [
            for (final (i, m) in whites.indexed)
              Positioned(
                  left: i * width,
                  width: width,
                  top: 0,
                  bottom: 0,
                  child: _key(m)),
            for (final (i, m) in whites.indexed)
              if (m < highest && !_white(m + 1))
                Positioned(
                    left: (i + .69) * width,
                    width: .62 * width,
                    top: 0,
                    height: 80,
                    child: _key(m + 1)),
          ]));
    });
  }

  Widget _key(int m) {
    final white = _white(m);
    final lit = selected.contains(m);
    final base = lit
        ? color
        : white
            ? const Color(0xFFF9F8FF)
            : const Color(0xFF181825);
    final label = keyLabels?[m] ?? SolfegeNotes.fromMidi(m, useFlats: false);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 1),
      child: Material(
        color: base,
        borderRadius: BorderRadius.circular(8),
        elevation: white ? 0 : 4,
        child: InkWell(
          key: Key('practice-key-$m'),
          borderRadius: BorderRadius.circular(8),
          onTap: () => onKey(m),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(2, 0, 2, 12),
              child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    white ? label : label.replaceAll('-диез', '♯'),
                    semanticsLabel: label,
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: white || lit
                            ? AppColors.textOnAccent
                            : AppColors.textSecondary),
                  )),
            ),
          ),
        ),
      ),
    );
  }
}

class ReadingStaff extends StatelessWidget {
  const ReadingStaff(
      {super.key,
      required this.midi,
      required this.bass,
      this.compact = false});
  final bool compact;
  final int midi;
  final bool bass;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: CustomPaint(
                size: const Size(double.infinity, 150),
                painter: _Staff([midi], bass))),
        if (!compact) const WaveField(height: 90),
        if (!compact || MediaQuery.sizeOf(context).height >= 470)
          Text(bass ? 'Басовый ключ' : 'Скрипичный ключ',
              style: const TextStyle(
                  color: AppColors.primary, letterSpacing: 1.1)),
      ]);
}

class ExerciseStaff extends StatelessWidget {
  const ExerciseStaff(
      {super.key, required this.notes, this.bass = false, this.active});
  final List<int> notes;
  final bool bass;
  final int? active;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final perLine = ((box.maxWidth - 64) / 25).floor().clamp(1, 12);
        return Column(children: [
          for (int start = 0; start < notes.length; start += perLine)
            CustomPaint(
                size: Size(box.maxWidth, 144),
                painter: _Staff(notes.skip(start).take(perLine).toList(), bass,
                    active: active == null ? null : active! - start)),
        ]);
      });
}

class _Staff extends CustomPainter {
  const _Staff(this.notes, this.bass, {this.active});
  final List<int> notes;
  final int? active;
  final bool bass;
  @override
  void paint(Canvas canvas, Size size) {
    const c = StaffPaintConfig(topPadding: 46, lineGap: 13);
    StaffPaintHelpers.drawStaffLines(canvas, size, c, 8);
    if (bass) {
      final clef = TextPainter(
        text: const TextSpan(
            text: '𝄢',
            style: TextStyle(
                fontFamily: 'NotoMusic',
                color: AppColors.textPrimary,
                fontSize: 46,
                height: 1)),
        textDirection: TextDirection.ltr,
      )..layout();
      clef.paint(canvas, Offset(12, c.topPadding));
      clef.dispose();
    } else {
      StaffPaintHelpers.drawTrebleClef(canvas, c);
    }
    for (final (index, midi) in notes.indexed) {
      final y = bass
          ? c.topPadding +
              c.lineGap * (1 - NoteReading.bassStepsFromF3(midi) / 2)
          : TrebleStaffLayout.yForMidi(midi,
              topPadding: c.topPadding, lineGap: c.lineGap);
      final x = 55 + (size.width - 65) * (index + .5) / notes.length;
      StaffPaintHelpers.drawLedgerLines(canvas, x, y, c);
      final paint = Paint()
        ..color = active == index ? AppColors.success : AppColors.primary
        ..strokeWidth = 2;
      final side = y > c.topPadding + 2 * c.lineGap ? 1 : -1;
      final start = Offset(x + 7 * side, y);
      canvas.drawLine(start, start + Offset(0, -39.0 * side), paint);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-.27);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 17, height: 12), paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Staff old) =>
      old.notes != notes || old.bass != bass || old.active != active;
}
