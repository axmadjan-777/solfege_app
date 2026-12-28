import 'package:flutter_test/flutter_test.dart';
import 'package:solfege_app/features/theory/level0/review_notation.dart';

void main() {
  test(
      'a steady pulse cannot pass eighths or rests without playing the pattern',
      () {
    for (final lesson in ['L02-05', 'L02-06']) {
      final items = notationReviewItems(lesson);
      expect(items, hasLength(4));
      for (final (index, step) in items.indexed) {
        expect(step.pulse, isNotNull, reason: '$lesson requires tapping');
        final pulse = step.pulse!;
        final beats = List.generate(4, pulse.beatMs);
        expect(pulse.score(beats).correct, isFalse);
        final pattern = [...beats];
        if (lesson == 'L02-05') {
          pattern.insert(index + 1, beats[index] + 375);
        } else {
          pattern.removeAt(index);
        }
        expect(pulse.score(pattern).correct, isTrue);
        final displaced = [...pattern]..[0] += 300;
        expect(pulse.score(displaced).correct, isFalse);
        expect(
            pulse
                .score(pattern.map((n) => n + 65).toList(), offsetMs: 65)
                .correct,
            isTrue);
      }
    }
  });
}
