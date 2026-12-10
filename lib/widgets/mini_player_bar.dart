import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/player_provider.dart';

class MiniPlayerBar extends ConsumerWidget {
  const MiniPlayerBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(currentTrackProvider);
    if (track == null) return const SizedBox.shrink();

    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final isPlaying = playerStateAsync.valueOrNull?.playing ?? false;
    final controller = ref.read(playerControllerProvider);

    return Material(
      elevation: 8,
      child: InkWell(
        onTap: () => context.push('/player'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.headphones, size: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  track.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: Icon(isPlaying ? Icons.pause : Icons.play_arrow),
                onPressed: controller.togglePlayPause,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
