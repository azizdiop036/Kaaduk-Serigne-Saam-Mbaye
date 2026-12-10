import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants.dart';
import '../core/services/download_service.dart';
import '../core/services/local_store.dart';
import '../core/theme.dart';
import '../core/utils/duration_format.dart';
import '../models/audio_teaching.dart';
import '../providers/favorites_provider.dart';
import '../providers/history_provider.dart';
import '../providers/player_provider.dart';

/// List item for a teaching, with cover, duration, download state and
/// listening progress. The current track is highlighted.
class AudioTile extends ConsumerWidget {
  final AudioTeaching audio;
  final VoidCallback onTap;

  const AudioTile({super.key, required this.audio, required this.onTap});

  static const double _coverSize = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(favoriteIdsProvider).contains(audio.id);
    final isDownloaded = DownloadService.isDownloaded(audio.id);
    final favoritesController = ref.read(favoritesControllerProvider);
    // Refreshes progress on track changes rather than on every tick.
    ref.watch(historyRevisionProvider);
    final isCurrent = ref.watch(currentTrackProvider)?.id == audio.id;
    final isPlaying = isCurrent &&
        (ref.watch(playerStateStreamProvider).valueOrNull?.playing ?? false);

    final accent = AppTheme.accentOf(context);
    final theme = Theme.of(context);
    final progress = _progress();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: isCurrent
              ? BorderSide(color: accent, width: 1.5)
              : BorderSide(color: theme.dividerColor.withValues(alpha: 0.08)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
            child: Row(
              children: [
                _Cover(
                  imageUrl: audio.imageUrl,
                  size: _coverSize,
                  accent: accent,
                  isCurrent: isCurrent,
                  isPlaying: isPlaying,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        audio.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                          height: 1.25,
                          color: isCurrent ? accent : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _Pill(
                            icon: Icons.schedule,
                            label: formatDuration(audio.duration),
                            color: accent,
                          ),
                          if (isDownloaded)
                            const _Pill(
                              icon: Icons.download_done,
                              label: 'Hors ligne',
                              color: Colors.green,
                            ),
                        ],
                      ),
                      if (progress != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            color: accent,
                            backgroundColor: accent.withValues(alpha: 0.15),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: isFavorite
                      ? 'Retirer des favoris'
                      : 'Ajouter aux favoris',
                  icon:
                      Icon(isFavorite ? Icons.favorite : Icons.favorite_border),
                  color: isFavorite ? Colors.redAccent : null,
                  onPressed: () => favoritesController.toggle(audio.id),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Fraction listened to, or null when not started or nearly finished.
  double? _progress() {
    final total = audio.duration.inMilliseconds;
    if (total <= 0) return null;
    final value = LocalStore.lastPosition(audio.id).inMilliseconds / total;
    if (value <= 0.01 || value >= 0.98) return null;
    return value;
  }
}

class _Cover extends StatelessWidget {
  final String? imageUrl;
  final double size;
  final Color accent;
  final bool isCurrent;
  final bool isPlaying;

  const _Cover({
    required this.imageUrl,
    required this.size,
    required this.accent,
    required this.isCurrent,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    final placeholder = Image.asset(
      AppConstants.portraitAsset,
      width: size,
      height: size,
      fit: BoxFit.cover,
    );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: imageUrl != null
                ? CachedNetworkImage(
                    imageUrl: imageUrl!,
                    width: size,
                    height: size,
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => placeholder,
                  )
                : placeholder,
          ),
          Positioned(
            right: -4,
            bottom: -4,
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: isCurrent ? accent : AppTheme.primary,
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).cardTheme.color ??
                      Theme.of(context).colorScheme.surface,
                  width: 2,
                ),
              ),
              child: Icon(
                isPlaying ? Icons.graphic_eq : Icons.play_arrow_rounded,
                size: 15,
                color: isCurrent ? AppTheme.primary : Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _Pill({required this.icon, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    // Darker text in light mode for contrast.
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hsl = HSLColor.fromColor(color);
    final foreground = isDark
        ? color
        : hsl.withLightness((hsl.lightness - 0.25).clamp(0.0, 1.0)).toColor();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.14 : 0.18),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
                fontSize: 12, fontWeight: FontWeight.w600, color: foreground),
          ),
        ],
      ),
    );
  }
}
