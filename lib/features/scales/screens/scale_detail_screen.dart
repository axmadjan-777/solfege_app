import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/wave_field.dart';
import '../logic/scale_playback.dart';
import '../models/scale.dart';
import '../models/scale_direction.dart';
import '../services/scale_audio_factory.dart';
import '../services/scale_audio_player.dart';
import '../services/tone_generator.dart';
import '../widgets/scale_degrees_grid.dart';
import '../widgets/scale_educational_card.dart';
import '../widgets/scale_header_card.dart';
import '../widgets/scale_listening_tips_card.dart';
import '../widgets/scale_play_button.dart';
import '../widgets/scale_staff_card.dart';

class ScaleDetailScreen extends StatefulWidget {
  const ScaleDetailScreen({
    super.key,
    required this.scale,
    this.audioPlayer,
  });

  final Scale scale;
  final ScaleAudioPlayer? audioPlayer;

  @override
  State<ScaleDetailScreen> createState() => _ScaleDetailScreenState();
}

class _ScaleDetailScreenState extends State<ScaleDetailScreen> {
  late final ScalePlayback _playback = ScalePlayback(
    widget.audioPlayer ??
        ScaleAudioFactory.createDefault(
          onNote: (index, descending, wav) {
            if (!mounted) return;
            WavePulse.wav(wav);
            setState(() {
              _descending = descending;
              _active = index;
            });
          },
        ),
  );
  int? _active;
  bool _descending = false;
  AudioPlayer? _note;
  int _previewId = 0;

  @override
  void initState() {
    super.initState();
    _playback.addListener(_onPlaybackChanged);
  }

  @override
  void dispose() {
    _playback.removeListener(_onPlaybackChanged);
    _playback.disposePlayer();
    _note?.dispose();
    super.dispose();
  }

  void _onPlaybackChanged() => setState(() {
        _active = null;
        _descending = false;
      });

  Scale get scale => widget.scale;

  Future<void> _playDegree(int index) async {
    final id = ++_previewId;
    try {
      final player = _note ??= AudioPlayer();
      final wav = ToneGenerator.wavFromMidi(scale.midiNotes[index]);
      await player.play(BytesSource(wav));
      if (!mounted || id != _previewId) return;
      WavePulse.wav(wav);
      setState(() => _active = index);
      await Future<void>.delayed(const Duration(milliseconds: 420));
    } catch (_) {
      if (mounted) _showAudioError();
    } finally {
      if (mounted && id == _previewId) setState(() => _active = null);
    }
  }

  void _showAudioError() {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
          const SnackBar(content: Text('Не удалось воспроизвести звук')));
  }

  Future<void> _play(ScaleDirection direction) async {
    try {
      _previewId++;
      await _note?.stop();
      if (!mounted) return;
      await _playback.play(scale, direction);
    } catch (_) {
      if (mounted) _showAudioError();
    }
  }

  @override
  Widget build(BuildContext context) {
    final playingDirection = _playback.activeDirection;
    final styles = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Гаммы')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(top: 22, bottom: 36),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ScaleHeaderCard(scale: scale),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ScalePlaybackStaff(
                  scale: scale, activeIndex: _active, descending: _descending),
            ),
            const WaveField(height: 90),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Wrap(
                  alignment: WrapAlignment.spaceEvenly,
                  spacing: 5,
                  runSpacing: 8,
                  children: [
                    for (final direction in ScaleDirection.values)
                      ScalePlayButton(
                        direction: direction,
                        isLoading: playingDirection == direction,
                        onPressed: () => _play(direction),
                      ),
                  ]),
            ),
            if (playingDirection != null)
              Semantics(
                liveRegion: true,
                label: _playback.playbackMessage(scale, playingDirection),
                child: const SizedBox.shrink(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 0),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Ступени', style: styles.titleLarge),
                    const SizedBox(height: 14),
                    ScaleDegreesGrid(
                      scale: scale,
                      activeIndex: _active == 7 ? 0 : _active,
                      onPlay: _playback.isPlaying ? null : _playDegree,
                      descending: _descending,
                    ),
                    const SizedBox(height: 24),
                    Text(scale.description,
                        style: styles.bodyLarge
                            ?.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 16),
                    Text('Тоника: ${scale.tonic}',
                        style: styles.labelLarge
                            ?.copyWith(color: AppColors.primary)),
                    const SizedBox(height: 28),
                    ScaleEducationalCard(scale: scale),
                    const SizedBox(height: 20),
                    ScaleStaffCard(scale: scale),
                    const SizedBox(height: 20),
                    ScaleListeningTipsCard(tips: scale.listeningTips),
                  ]),
            ),
          ],
        ),
      ),
    );
  }
}
