import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/audio_teaching.dart';
import 'audio_tile.dart';

/// Lists downloaded teachings when the server cannot be reached.
class OfflineAudioList extends StatelessWidget {
  final List<AudioTeaching> audios;
  final void Function(AudioTeaching audio) onTapAudio;

  const OfflineAudioList(
      {super.key, required this.audios, required this.onTapAudio});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.accentOf(context).withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: AppTheme.primary),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                    'Hors connexion — voici vos enseignements téléchargés.'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final audio in audios)
          AudioTile(audio: audio, onTap: () => onTapAudio(audio)),
      ],
    );
  }
}
