import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/wave_field.dart';
import '../data/scales_repository.dart';
import '../models/key_signature_category.dart';
import '../models/key_signature_group.dart';
import '../models/scale_direction.dart';
import '../services/scale_audio_factory.dart';
import '../services/scale_audio_player.dart';
import '../widgets/key_signature_filter_chips.dart';
import '../widgets/key_signature_group_card.dart';
import '../utils/solfege_notes.dart';
import 'key_signature_detail_screen.dart';
import 'scale_detail_screen.dart';

class ScalesListScreen extends StatefulWidget {
  const ScalesListScreen({super.key});

  @override
  State<ScalesListScreen> createState() => _ScalesListScreenState();
}

class _ScalesListScreenState extends State<ScalesListScreen> {
  static const _repository = ScalesRepository();
  ScaleAudioPlayer? _preview;
  KeySignatureFilter _filter = KeySignatureFilter.all;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) _stop();
  }

  @override
  void dispose() {
    _preview?.dispose();
    super.dispose();
  }

  void _stop() {
    final player = _preview;
    if (player == null) return;
    _preview = null;
    player.dispose();
  }

  Future<void> _listen(KeySignatureGroup group) async {
    if (_preview != null) {
      setState(_stop);
      return;
    }
    final player = ScaleAudioFactory.createDefault(
      onNote: (index, descending, wav) {
        if (mounted && _preview != null) WavePulse.wav(wav);
      },
    );
    setState(() => _preview = player);
    try {
      await player.play(group.majorScales.first, ScaleDirection.ascending);
    } catch (_) {
      if (mounted && _preview == player) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Не удалось воспроизвести гамму')));
      }
    } finally {
      if (mounted && _preview == player) setState(_stop);
    }
  }

  void _open(KeySignatureGroup group, {bool detail = false}) {
    if (_preview != null) setState(_stop);
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => detail
          ? ScaleDetailScreen(scale: group.majorScales.first)
          : KeySignatureDetailScreen(group: group),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final groups = _repository.getGroups(filter: _filter);
    return Scaffold(
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(0, 20, 0, 32),
          itemCount: groups.length + 1,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index == 0) return _header(context, groups.first);
            final group = groups[index - 1];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: KeySignatureGroupCard(
                group: group,
                onTap: () => _open(group),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(BuildContext context, KeySignatureGroup group) {
    final styles = Theme.of(context).textTheme;
    final major = SolfegeNotes.display(group.majorScales.first.tonic);
    final minor = SolfegeNotes.display(group.minorScales.first.tonic);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(children: [
            Expanded(child: Text('Гаммы', style: styles.displaySmall)),
            IconButton.outlined(
              tooltip: 'Варианты ладов',
              onPressed: () => _open(group),
              icon: const Icon(Icons.piano_outlined, size: 20),
            ),
          ]),
        ),
        Stack(alignment: Alignment.center, children: [
          const WaveField(height: 238),
          Positioned.fill(
              child: DecoratedBox(
                  decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.background,
                AppColors.background.withValues(alpha: .82),
                Colors.transparent
              ],
              stops: const [0, .45, 1],
            ),
          ))),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 44, 24, 40),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(group.category.labelRu.toUpperCase(),
                  style: styles.labelMedium
                      ?.copyWith(color: AppColors.primary, letterSpacing: 1.4)),
              const SizedBox(height: 10),
              Text('$major мажор', style: styles.displaySmall),
              const SizedBox(height: 8),
              Text('Параллельный $minor минор',
                  style: styles.bodyMedium
                      ?.copyWith(color: AppColors.textPrimary)),
              const SizedBox(height: 22),
              SizedBox(
                  width: double.infinity,
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding:
                                const EdgeInsets.symmetric(horizontal: 18)),
                        onPressed: () => _listen(group),
                        icon: Icon(_preview == null
                            ? Icons.play_arrow_rounded
                            : Icons.stop_rounded),
                        label: Text(_preview == null ? 'Слушать' : 'Стоп'),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          backgroundColor: AppColors.surface,
                          foregroundColor: AppColors.textPrimary,
                        ),
                        onPressed: () => _open(group, detail: true),
                        iconAlignment: IconAlignment.end,
                        icon: const Icon(Icons.chevron_right_rounded, size: 19),
                        label: const Text('Подробнее'),
                      ),
                    ],
                  )),
            ]),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Тональности', style: styles.titleLarge),
            const SizedBox(height: 14),
            KeySignatureFilterChips(
              selected: _filter,
              onSelected: (filter) => setState(() {
                _stop();
                _filter = filter;
              }),
            ),
          ]),
        ),
      ],
    );
  }
}
