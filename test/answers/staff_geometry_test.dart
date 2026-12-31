import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/note_trainer/data/song_catalog.dart';
import 'package:solfege_app/features/note_trainer/logic/staff_geometry.dart';
import 'package:solfege_app/features/scales/data/scale_builder.dart';
import 'package:solfege_app/features/scales/models/scale_mode.dart';
import 'package:solfege_app/features/scales/utils/staff_paint_helpers.dart';

void main() {
  test(
      'Treble positions use written letter and octave for all catalogue entries',
      () {
    expect(staffNoteY(writtenPosition('G4')), 72);
    expect(staffNoteY(writtenPosition('C4')), 96);
    expect(staffNoteY(writtenPosition('F5')), 36);
    expect(writtenPosition('D#4'), isNot(writtenPosition('Eb4')));
    final notes = songCatalog.expand((song) => song.expectedNotes);
    expect(notes, hasLength(17));
    for (final name in notes) {
      final octave = int.parse(name[name.length - 1]);
      expect(writtenPosition(name),
          7 * (octave - 4) + 'CDEFGAB'.indexOf(name[0]) - 6);
    }
  });

  test('Written accidentals are relative to each of the fifteen key signatures',
      () {
    final groups = const ScaleBuilder().buildAllGroups();
    expect(groups, hasLength(15));
    final seen = <String>{};
    for (final group in groups) {
      expect(group.scales, hasLength(5));
      for (final scale in group.scales) {
        final changed = <int>[];
        for (final (i, note) in scale.notes.indexed) {
          final symbol = StaffPaintHelpers.accidentalFor(note, scale: scale);
          if (symbol.isNotEmpty) {
            changed.add(i + 1);
            seen.add(symbol);
          }
        }
        expect(
            changed,
            switch (scale.mode) {
              ScaleMode.major || ScaleMode.naturalMinor => <int>[],
              ScaleMode.harmonicMajor => [6],
              ScaleMode.harmonicMinor => [7],
              ScaleMode.melodicMinor => [6, 7],
            },
            reason: scale.name);
        for (final note in scale.descendingNotes ?? const <String>[]) {
          expect(StaffPaintHelpers.accidentalFor(note, scale: scale), isEmpty,
              reason: scale.name);
        }
      }
    }
    expect(seen, containsAll(['♯', '♭', '♮', '𝄪', '𝄫']));
  });
}
