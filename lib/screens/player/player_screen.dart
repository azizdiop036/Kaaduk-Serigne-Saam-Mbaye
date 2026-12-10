import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/constants.dart';
import '../../core/utils/confirm_dialog.dart';
import '../../providers/downloads_provider.dart';
import '../../providers/favorites_provider.dart';
import '../../providers/player_provider.dart';
import '../../core/utils/insets.dart';

/// Menu value of the "Personnalisé..." sleep timer entry.
const _customSleepTimerValue = -1;

class PlayerScreen extends ConsumerWidget {
  const PlayerScreen({super.key});

  Future<void> _showCustomSleepTimerPicker(
      BuildContext context, PlayerController controller) {
    var selected = Duration.zero;
    return showModalBottomSheet(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 12),
              child: Text('Choisir la durée du minuteur',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ),
            SizedBox(
              height: 200,
              child: CupertinoTimerPicker(
                mode: CupertinoTimerPickerMode.hms,
                initialTimerDuration: selected,
                onTimerDurationChanged: (d) => selected = d,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () {
                    if (selected > Duration.zero) {
                      controller.setSleepTimer(selected);
                    }
                    Navigator.pop(context);
                  },
                  child: const Text('Démarrer le minuteur'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _format(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(currentTrackProvider);
    final service = ref.watch(audioPlayerServiceProvider);
    final playerStateAsync = ref.watch(playerStateStreamProvider);
    final positionAsync = ref.watch(positionStreamProvider);
    final speed = ref.watch(playbackSpeedProvider);
    final sleepRemaining =
        ref.watch(sleepTimerRemainingStreamProvider).valueOrNull;
    final controller = ref.read(playerControllerProvider);
    final favoritesController = ref.read(favoritesControllerProvider);
    final downloadsController = ref.read(downloadsControllerProvider);

    if (track == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Aucun audio en cours de lecture.')),
      );
    }

    final isPlaying = playerStateAsync.valueOrNull?.playing ?? false;
    final processingState = playerStateAsync.valueOrNull?.processingState;
    // A track waiting to be retried is shown as loading.
    final isBuffering = processingState == ProcessingState.loading ||
        processingState == ProcessingState.buffering ||
        (ref.watch(waitingForRetryProvider).valueOrNull ??
            service.isWaitingForRetry);
    final position = positionAsync.valueOrNull ?? Duration.zero;
    final total = service.player.duration ?? track.duration;
    final isFavorite = ref.watch(favoriteIdsProvider).contains(track.id);
    final downloadProgress = ref.watch(downloadProgressProvider(track.id));
    final isDownloaded = ref
        .watch(downloadedEntriesProvider)
        .any((d) => d['audioId'] == track.id);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lecture'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share),
            onPressed: () => SharePlus.instance.share(
              ShareParams(
                text:
                    'Écoutez « ${track.title} » — Kaddug Seriñ Saam Mbay\n${AppConstants.audioShareUrl(track.id)}',
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: withBottomInset(context, const EdgeInsets.all(20)),
        child: SingleChildScrollView(
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 220,
                height: 220,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: track.imageUrl != null
                    ? Image.network(track.imageUrl!, fit: BoxFit.cover)
                    : Image.asset(AppConstants.portraitAsset,
                        fit: BoxFit.cover),
              ),
              const SizedBox(height: 24),
              Text(
                track.title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if ((track.description ?? '').trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                _Description(
                    key: ValueKey(track.id), text: track.description!.trim()),
              ],
              const SizedBox(height: 20),
              Slider(
                value: position.inMilliseconds
                    .clamp(
                        0, total.inMilliseconds == 0 ? 1 : total.inMilliseconds)
                    .toDouble(),
                max: (total.inMilliseconds == 0 ? 1 : total.inMilliseconds)
                    .toDouble(),
                onChanged: (v) =>
                    controller.seek(Duration(milliseconds: v.toInt())),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_format(position)),
                  Text(_format(total)),
                ],
              ),
              const SizedBox(height: 8),
              // Stays on one line on narrow screens and with large text.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.skip_previous, size: 30),
                      onPressed:
                          controller.hasPrevious ? controller.previous : null,
                    ),
                    IconButton(
                      icon: const Icon(Icons.replay_10, size: 32),
                      onPressed: controller.skipBackward,
                    ),
                    isBuffering
                        ? const SizedBox(
                            width: 64,
                            height: 64,
                            child: Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(strokeWidth: 3),
                            ),
                          )
                        : IconButton(
                            iconSize: 64,
                            icon: Icon(isPlaying
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_filled),
                            onPressed: controller.togglePlayPause,
                          ),
                    IconButton(
                      icon: const Icon(Icons.forward_10, size: 32),
                      onPressed: controller.skipForward,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_next, size: 30),
                      onPressed: controller.hasNext ? controller.next : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,
                  children: [
                    PopupMenuButton<double>(
                      initialValue: speed,
                      onSelected: controller.setSpeed,
                      itemBuilder: (context) => AppConstants.playbackSpeeds
                          .map((s) =>
                              PopupMenuItem(value: s, child: Text('${s}x')))
                          .toList(),
                      child: Chip(label: Text('Vitesse ${speed}x')),
                    ),
                    if (sleepRemaining != null)
                      Chip(
                        label: Text('Minuteur : ${_format(sleepRemaining)}'),
                        deleteIcon: const Icon(Icons.close, size: 18),
                        onDeleted: controller.cancelSleepTimer,
                      )
                    else
                      PopupMenuButton<int>(
                        onSelected: (minutes) {
                          if (minutes == _customSleepTimerValue) {
                            _showCustomSleepTimerPicker(context, controller);
                          } else {
                            controller
                                .setSleepTimer(Duration(minutes: minutes));
                          }
                        },
                        itemBuilder: (context) => [
                          ...AppConstants.sleepTimerMinutes.map((m) =>
                              PopupMenuItem(value: m, child: Text('$m min'))),
                          const PopupMenuDivider(),
                          const PopupMenuItem(
                            value: _customSleepTimerValue,
                            child: Text('Personnalisé...'),
                          ),
                        ],
                        child: const Chip(label: Text('Minuteur')),
                      ),
                    IconButton(
                      iconSize: 30,
                      icon: Icon(
                          isFavorite ? Icons.favorite : Icons.favorite_border),
                      color: isFavorite ? Colors.redAccent : null,
                      onPressed: () => favoritesController.toggle(track.id),
                    ),
                    // No downloads on the web.
                    if (!kIsWeb)
                      if (isDownloaded)
                        IconButton(
                          iconSize: 30,
                          icon: const Icon(Icons.delete_outline),
                          tooltip: 'Supprimer le téléchargement',
                          onPressed: () async {
                            final confirmed = await confirmAction(
                              context,
                              title: 'Supprimer ce téléchargement ?',
                              message:
                                  '« ${track.title} » sera supprimé de votre appareil. '
                                  'Vous pourrez le retélécharger tant qu\'il reste disponible.',
                            );
                            if (confirmed) {
                              await downloadsController.remove(track.id);
                            }
                          },
                        )
                      else if (downloadProgress != null)
                        SizedBox(
                          width: 30,
                          height: 30,
                          child: CircularProgressIndicator(
                              value: downloadProgress.fraction),
                        )
                      else
                        IconButton(
                          iconSize: 30,
                          icon: const Icon(Icons.download_outlined),
                          tooltip: 'Télécharger',
                          onPressed: () => downloadsController.download(track),
                        ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Teaching description, collapsed to 3 lines with a "Voir plus" toggle.
class _Description extends StatefulWidget {
  final String text;
  const _Description({super.key, required this.text});

  @override
  State<_Description> createState() => _DescriptionState();
}

class _DescriptionState extends State<_Description> {
  static const _collapsedLines = 3;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      fontSize: 13,
      height: 1.4,
      color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: _collapsedLines,
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final overflows = painter.didExceedMaxLines;
        return Column(
          children: [
            Text(
              widget.text,
              textAlign: TextAlign.center,
              style: style,
              maxLines: _expanded ? null : _collapsedLines,
              overflow:
                  _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            ),
            if (overflows)
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(0, 32),
                  textStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                ),
                onPressed: () => setState(() => _expanded = !_expanded),
                child: Text(_expanded ? 'Voir moins' : 'Voir plus'),
              ),
          ],
        );
      },
    );
  }
}
