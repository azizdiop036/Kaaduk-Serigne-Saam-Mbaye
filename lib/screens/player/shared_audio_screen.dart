import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/local_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/utils/error_messages.dart';
import '../../models/audio_teaching.dart';
import '../../providers/player_provider.dart';

/// Opened from a shared audio link: loads the teaching, starts it and
/// replaces itself with the player, above the home screen.
class SharedAudioScreen extends ConsumerStatefulWidget {
  final String audioId;

  const SharedAudioScreen({super.key, required this.audioId});

  @override
  ConsumerState<SharedAudioScreen> createState() => _SharedAudioScreenState();
}

class _SharedAudioScreenState extends ConsumerState<SharedAudioScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() => _error = null);
    AudioTeaching? audio;
    try {
      audio = await SupabaseService.fetchPublishedAudio(widget.audioId);
    } catch (e) {
      // Offline: a downloaded copy can still be played.
      final entry = LocalStore.downloadFor(widget.audioId);
      if (entry != null) {
        audio = AudioTeaching.fromDownloadEntry(entry);
      } else {
        if (mounted) setState(() => _error = friendlyErrorMessage(e));
        return;
      }
    }
    if (!mounted) return;
    if (audio == null) {
      setState(() => _error = 'Cet audio n’est plus disponible.');
      return;
    }

    final router = GoRouter.of(context);
    final playback = ref.read(playerControllerProvider).playTeaching(audio);
    router.go('/');
    router.push('/player');
    try {
      await playback;
    } catch (_) {
      // The player screen reports loading problems itself.
    }
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    return Scaffold(
      appBar: AppBar(title: const Text('Lecture')),
      body: Center(
        child: error == null
            ? const CircularProgressIndicator()
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(error, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _open,
                      child: const Text('Réessayer'),
                    ),
                    TextButton(
                      onPressed: () => context.go('/'),
                      child: const Text('Accueil'),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}
