import '../../scales/utils/treble_staff_layout.dart';
import 'note_pitch.dart';

/// Use the letter as written. Enharmonic keys can share audio but not staff height.
int writtenPosition(String note) {
  final midi = midiOf(note);
  if (midi == null) throw FormatException('Неизвестная нота', note);
  return TrebleStaffLayout.diatonicIndexForWrittenNote(
          midi, shortName(note).toLowerCase()) -
      TrebleStaffLayout.diatonicIndex(71);
}

/// 0 — средняя линия стана. Шаг позиции — полпромежутка между линейками.
double staffNoteY(
  int position, {
  double top = 36,
  double lineGap = 12,
}) {
  final middle = top + 2 * lineGap;
  return middle - position * (lineGap / 2);
}
