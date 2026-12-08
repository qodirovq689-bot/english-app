import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import '../providers/app_providers.dart';

class AudioPlayerBar extends ConsumerStatefulWidget {
  final String assetPath;
  final String title;

  const AudioPlayerBar({
    super.key,
    required this.assetPath,
    required this.title,
  });

  @override
  ConsumerState<AudioPlayerBar> createState() => _AudioPlayerBarState();
}

class _AudioPlayerBarState extends ConsumerState<AudioPlayerBar> {
  double _speed = 1.0;
  String? _error;
  bool _checking = false;

  Future<void> _togglePlay() async {
    final audio = ref.read(audioServiceProvider);
    final player = audio.player;
    if (audio.currentAsset == widget.assetPath && player.playing) {
      await audio.pause();
      return;
    }
    setState(() {
      _checking = true;
      _error = null;
    });
    final err = await audio.playAsset(widget.assetPath, speed: _speed);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = err;
    });
  }

  Future<void> _changeSpeed(double next) async {
    setState(() => _speed = next);
    final audio = ref.read(audioServiceProvider);
    if (audio.currentAsset == widget.assetPath) {
      await audio.setSpeed(next);
    }
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final audio = ref.watch(audioServiceProvider);
    final player = audio.player;
    final isThisAsset = audio.currentAsset == widget.assetPath;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.headphones_rounded,
                    color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                PopupMenuButton<double>(
                  initialValue: _speed,
                  tooltip: 'Ijro tezligi',
                  onSelected: _changeSpeed,
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 0.75, child: Text('0.75x (Sekin)')),
                    PopupMenuItem(value: 1.0, child: Text('1.0x (Oddiy)')),
                    PopupMenuItem(value: 1.25, child: Text('1.25x')),
                    PopupMenuItem(value: 1.5, child: Text('1.5x (Tez)')),
                  ],
                  child: Chip(
                    label: Text('${_speed}x'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 13,
                ),
              ),
            ],
            StreamBuilder<PlayerState>(
              stream: player.playerStateStream,
              builder: (context, snap) {
                final playing = isThisAsset && (snap.data?.playing ?? false);
                return StreamBuilder<Duration>(
                  stream: player.positionStream,
                  builder: (context, posSnap) {
                    final pos =
                        isThisAsset ? (posSnap.data ?? Duration.zero) : Duration.zero;
                    final dur = isThisAsset
                        ? (player.duration ?? Duration.zero)
                        : Duration.zero;
                    final maxMs = dur.inMilliseconds > 0
                        ? dur.inMilliseconds.toDouble()
                        : 1.0;
                    final curMs = pos.inMilliseconds
                        .clamp(0, dur.inMilliseconds > 0 ? dur.inMilliseconds : 1)
                        .toDouble();

                    return Row(
                      children: [
                        IconButton.filled(
                          onPressed: _checking ? null : _togglePlay,
                          icon: _checking
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2),
                                )
                              : Icon(playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded),
                        ),
                        IconButton(
                          tooltip: 'Qayta tinglash',
                          onPressed: isThisAsset ? () => audio.replay() : _togglePlay,
                          icon: const Icon(Icons.replay_rounded),
                        ),
                        Expanded(
                          child: Slider(
                            value: curMs,
                            max: maxMs,
                            onChanged: isThisAsset && dur.inMilliseconds > 0
                                ? (v) => audio.seek(
                                    Duration(milliseconds: v.round()))
                                : null,
                          ),
                        ),
                        Text(
                          '${_fmt(pos)} / ${_fmt(dur)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
