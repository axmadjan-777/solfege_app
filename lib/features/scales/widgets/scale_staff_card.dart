import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/scale.dart';
import '../utils/key_signature_lookup.dart';
import '../utils/scale_harmony.dart';
import '../utils/staff_paint_helpers.dart';
import '../utils/solfege_notes.dart';
import '../utils/treble_staff_layout.dart';

class ScaleStaffCard extends StatelessWidget {
  const ScaleStaffCard({super.key, required this.scale});

  final Scale scale;

  @override
  Widget build(BuildContext context) {
    final resolutions = ScaleHarmony.resolutionsFor(scale);
    final displayMidi = [...scale.midiNotes, scale.midiNotes.first + 12];
    final displayNoteNames = [...scale.notes, scale.notes.first];
    final displayDegrees = [...Scale.degrees, 'I'];

    const config = StaffPaintConfig(topPadding: 44);
    final keyCount = KeySignatureLookup.forScale(scale).signCount;
    final staffHeight = TrebleStaffLayout.minStaffHeight(
          midiNotes: displayMidi,
          noteNames: displayNoteNames,
          topPadding: config.topPadding,
          lineGap: config.lineGap,
        ) +
        28;

    final triadBlocks = [
      _TriadBlockData(
        title: 'Тоника (I)',
        rootIndex: ScaleHarmony.tonicIndex(scale),
      ),
      _TriadBlockData(
        title: 'Субдоминанта (IV)',
        rootIndex: ScaleHarmony.subdominantIndex(scale),
      ),
      _TriadBlockData(
        title: 'Доминанта (V)',
        rootIndex: ScaleHarmony.dominantIndex(scale),
      ),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Нотный стан',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Устойчивые — контур, неустойчивые — заливка. Дуги — разрешения.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            _StaffLine(
              height: staffHeight,
              minimumWidth: config.leftInset(keyCount) + 8 * 29 + 16,
              child: CustomPaint(
                painter: _ScaleWithResolutionsPainter(
                  scale: scale,
                  midiNotes: displayMidi,
                  noteNames: displayNoteNames,
                  degrees: displayDegrees,
                  resolutions: resolutions,
                  config: config,
                  keySignCount: keyCount,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Трезвучия и обращения',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            ...triadBlocks.map(
              (block) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _TriadStaffSection(
                  scale: scale,
                  title: block.title,
                  rootIndex: block.rootIndex,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TriadBlockData {
  const _TriadBlockData({
    required this.title,
    required this.rootIndex,
  });

  final String title;
  final int rootIndex;
}

class _TriadStaffSection extends StatelessWidget {
  const _TriadStaffSection({
    required this.scale,
    required this.title,
    required this.rootIndex,
  });

  final Scale scale;
  final String title;
  final int rootIndex;

  @override
  Widget build(BuildContext context) {
    final inversions = ScaleHarmony.triadInversions(scale, rootIndex);
    const config = StaffPaintConfig(topPadding: 53, lineGap: 8);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.labelLarge),
        const SizedBox(height: 8),
        ...inversions.map((inv) {
          final midis = _midisForInversion(scale, rootIndex, inv.notes);
          final height = TrebleStaffLayout.minStaffHeight(
            midiNotes: midis,
            noteNames: inv.notes,
            topPadding: config.topPadding,
            lineGap: config.lineGap,
          );
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  inv.label,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textMuted,
                      ),
                ),
                const SizedBox(height: 4),
                _StaffLine(
                  height: height + 12,
                  minimumWidth: config.leftInset(
                          KeySignatureLookup.forScale(scale).signCount) +
                      3 * 43 +
                      16,
                  child: CustomPaint(
                    painter: _TriadStaffPainter(
                      scale: scale,
                      midiNotes: midis,
                      labels: inv.notes,
                      config: config,
                    ),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  List<int> _midisForInversion(
    Scale scale,
    int rootIndex,
    List<String> orderedNotes,
  ) {
    final baseMidis = ScaleHarmony.triadMidis(scale, rootIndex);
    final baseNotes = ScaleHarmony.triadNotes(scale, rootIndex);
    final rootPositionMidis = <int>[];
    for (final midi in baseMidis) {
      var positionedMidi = midi;
      while (rootPositionMidis.isNotEmpty &&
          positionedMidi <= rootPositionMidis.last) {
        positionedMidi += 12;
      }
      rootPositionMidis.add(positionedMidi);
    }

    final result = <int>[];
    for (final note in orderedNotes) {
      var midi = rootPositionMidis[baseNotes.indexOf(note)];
      while (result.isNotEmpty && midi <= result.last) {
        midi += 12;
      }
      result.add(midi);
    }
    return result;
  }
}

class _ScaleWithResolutionsPainter extends CustomPainter {
  _ScaleWithResolutionsPainter({
    required this.scale,
    required this.midiNotes,
    required this.noteNames,
    required this.degrees,
    required this.resolutions,
    required this.config,
    required this.keySignCount,
  });

  final Scale scale;
  final List<int> midiNotes;
  final List<String> noteNames;
  final List<String> degrees;
  final List<ScaleResolution> resolutions;
  final StaffPaintConfig config;
  final int keySignCount;

  static const _stableIndices = {0, 2, 4, 7};

  @override
  void paint(Canvas canvas, Size size) {
    final leftInset = config.leftInset(keySignCount);
    StaffPaintHelpers.drawStaffLines(canvas, size, config, 0);
    StaffPaintHelpers.drawTrebleClef(canvas, config);
    StaffPaintHelpers.drawKeySignature(canvas, scale, config);

    final noteAreaWidth = size.width - leftInset - 16;
    final spacing = noteAreaWidth / midiNotes.length;
    final centers = <Offset>[];

    for (var i = 0; i < midiNotes.length; i++) {
      final midi = midiNotes[i];
      final x = leftInset + spacing * i + spacing / 2;
      final y = TrebleStaffLayout.yForWrittenNote(
        midi,
        noteNames[i],
        topPadding: config.topPadding,
        lineGap: config.lineGap,
      );
      centers.add(Offset(x, y));

      StaffPaintHelpers.drawNoteAccidental(canvas, Offset(x, y),
          StaffPaintHelpers.accidentalFor(noteNames[i], scale: scale));
      StaffPaintHelpers.drawLedgerLines(canvas, x, y, config);
      StaffPaintHelpers.drawNoteHead(
        canvas,
        Offset(x, y),
        filled: !_stableIndices.contains(i),
      );
      StaffPaintHelpers.drawDegreeLabel(
          canvas, Offset(x, size.height - 9), degrees[i]);
    }

    for (final resolution in resolutions) {
      final fromIndex = Scale.degrees.indexOf(resolution.fromDegree);
      var toIndex = Scale.degrees.indexOf(resolution.toDegree);
      if (resolution.fromDegree == 'VII' && midiNotes.length > 7) {
        toIndex = 7;
      }
      if (fromIndex < 0 || toIndex < 0) continue;
      StaffPaintHelpers.drawResolutionArc(
        canvas,
        centers[fromIndex],
        centers[toIndex],
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScaleWithResolutionsPainter oldDelegate) {
    return oldDelegate.scale.id != scale.id;
  }
}

class _TriadStaffPainter extends CustomPainter {
  _TriadStaffPainter({
    required this.scale,
    required this.midiNotes,
    required this.labels,
    required this.config,
  });

  final Scale scale;
  final List<int> midiNotes;
  final List<String> labels;
  final StaffPaintConfig config;

  @override
  void paint(Canvas canvas, Size size) {
    final keyCount = KeySignatureLookup.forScale(scale).signCount;
    final leftInset = config.leftInset(keyCount);
    StaffPaintHelpers.drawStaffLines(canvas, size, config, 0);
    StaffPaintHelpers.drawTrebleClef(canvas, config);
    StaffPaintHelpers.drawKeySignature(canvas, scale, config);

    final noteAreaWidth = size.width - leftInset - 16;
    final spacing = noteAreaWidth / midiNotes.length;

    for (var i = 0; i < midiNotes.length; i++) {
      final midi = midiNotes[i];
      final x = leftInset + spacing * i + spacing / 2;
      final y = TrebleStaffLayout.yForWrittenNote(
        midi,
        labels[i],
        topPadding: config.topPadding,
        lineGap: config.lineGap,
      );
      StaffPaintHelpers.drawNoteAccidental(canvas, Offset(x, y),
          StaffPaintHelpers.accidentalFor(labels[i], scale: scale));
      StaffPaintHelpers.drawLedgerLines(canvas, x, y, config);
      StaffPaintHelpers.drawNoteHead(canvas, Offset(x, y), filled: false);

      final label = TextPainter(
        text: TextSpan(
          text: SolfegeNotes.display(labels[i]),
          style: const TextStyle(
              fontFamily: 'Onest',
              fontFamilyFallback: ['NotoMusic'],
              height: 1.16,
              fontSize: 11,
              color: AppColors.textMuted),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, Offset(x - label.width / 2, size.height - 20));
      label.dispose();
    }
  }

  @override
  bool shouldRepaint(covariant _TriadStaffPainter oldDelegate) {
    return oldDelegate.midiNotes != midiNotes;
  }
}

/// Верхний стан следует текущей ноте. Учебная схема с разрешениями и
/// обращениями ниже остаётся доступной независимо от проигрывания.
class ScalePlaybackStaff extends StatelessWidget {
  const ScalePlaybackStaff(
      {super.key,
      required this.scale,
      this.activeIndex,
      this.descending = false});

  final Scale scale;
  final int? activeIndex;
  final bool descending;

  @override
  Widget build(BuildContext context) {
    const config = StaffPaintConfig(lineGap: 13, topPadding: 36);
    final left = config.leftInset(KeySignatureLookup.forScale(scale).signCount);
    final names = descending && scale.descendingNotes != null
        ? scale.descendingNotes!
        : scale.notes;
    return Semantics(
      label: 'Ноты: ${names.join(', ')}',
      child: LayoutBuilder(builder: (context, box) {
        final perLine = box.maxWidth - left - 8 >= 8 * 28 ? 8 : 4;
        return Column(children: [
          for (int offset = 0; offset < 8; offset += perLine)
            SizedBox(
                width: box.maxWidth,
                height: 141,
                child: CustomPaint(
                    painter: _PlaybackStaffPainter(scale, activeIndex,
                        descending, offset, perLine, config))),
        ]);
      }),
    );
  }
}

class _PlaybackStaffPainter extends CustomPainter {
  _PlaybackStaffPainter(this.scale, this.activeIndex, this.descending,
      this.offset, this.count, this.config);
  final int offset;
  final int count;
  final StaffPaintConfig config;
  final Scale scale;
  final int? activeIndex;
  final bool descending;

  @override
  void paint(Canvas canvas, Size size) {
    final keyCount = KeySignatureLookup.forScale(scale).signCount;
    final left = config.leftInset(keyCount);
    final step = (size.width - left - 8) / count;
    final midis = descending && scale.descendingMidiNotes != null
        ? [...scale.descendingMidiNotes!.reversed, scale.midiNotes.first + 12]
        : [...scale.midiNotes, scale.midiNotes.first + 12];
    final names = descending && scale.descendingNotes != null
        ? [...scale.descendingNotes!.reversed, scale.notes.first]
        : [...scale.notes, scale.notes.first];
    StaffPaintHelpers.drawStaffLines(canvas, size, config, 0);
    StaffPaintHelpers.drawTrebleClef(canvas, config);
    StaffPaintHelpers.drawKeySignature(canvas, scale, config);
    for (var i = offset; i < offset + count; i++) {
      final midi = midis[i];
      final x = left + (i - offset + .5) * step;
      final y = TrebleStaffLayout.yForWrittenNote(
        midi,
        names[i],
        topPadding: config.topPadding,
        lineGap: config.lineGap,
      );
      final active = i == activeIndex;
      final color = active ? AppColors.primary : AppColors.textPrimary;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 1.7;
      StaffPaintHelpers.drawNoteAccidental(canvas, Offset(x, y),
          StaffPaintHelpers.accidentalFor(names[i], scale: scale));
      StaffPaintHelpers.drawLedgerLines(canvas, x, y, config);
      if (active) {
        canvas.drawCircle(
            Offset(x, y),
            14,
            Paint()
              ..color = color.withValues(alpha: .5)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      }
      final above = y <= config.topPadding + 2 * config.lineGap;
      final stemX = x + (above ? -6.5 : 6.5);
      canvas.drawLine(
          Offset(stemX, y), Offset(stemX, y + (above ? 34 : -34)), paint);
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-.30);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 15, height: 11), paint);
      canvas.restore();
      final name = TextPainter(
        text: TextSpan(
            text: SolfegeNotes.display(names[i]),
            style: TextStyle(
                fontFamily: 'Onest',
                fontFamilyFallback: const ['NotoMusic'],
                height: 1.16,
                fontSize: 13,
                color: color)),
        textDirection: TextDirection.ltr,
      )..layout();
      final factor = ((step - 2) / name.width).clamp(.65, 1.0);
      canvas.save();
      canvas.translate(x, size.height - 21);
      canvas.scale(factor);
      name.paint(canvas, Offset(-name.width / 2, 0));
      name.dispose();
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_PlaybackStaffPainter oldDelegate) =>
      oldDelegate.scale != scale ||
      oldDelegate.activeIndex != activeIndex ||
      oldDelegate.descending != descending ||
      oldDelegate.offset != offset ||
      oldDelegate.count != count;
}

/// Keep clefs, key signatures and notes on the same five lines. Diagrams
/// with resolution arcs need continuous lines even on a very narrow phone.
class _StaffLine extends StatelessWidget {
  const _StaffLine(
      {required this.minimumWidth, required this.height, required this.child});
  final double minimumWidth;
  final double height;
  final Widget child;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth < minimumWidth ? minimumWidth : box.maxWidth;
        return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: width, height: height, child: child));
      });
}
