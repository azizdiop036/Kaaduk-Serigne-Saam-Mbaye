import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:kaaduk_serigne_saam_mbaye/core/theme.dart';
import 'package:kaaduk_serigne_saam_mbaye/models/audio_teaching.dart';
import 'package:kaaduk_serigne_saam_mbaye/providers/downloads_provider.dart';
import 'package:kaaduk_serigne_saam_mbaye/providers/favorites_provider.dart';
import 'package:kaaduk_serigne_saam_mbaye/providers/player_provider.dart';
import 'package:kaaduk_serigne_saam_mbaye/screens/player/player_screen.dart';

/// The player's controls stay on one line on small phones and with
/// enlarged system text.
void main() {
  final track = AudioTeaching(
    id: 'a',
    title: 'Cheikh Ahmadou Bamba Fardoul Diaamiha',
    audioUrl: 'https://example.com/a.mp3',
    durationSeconds: 1755,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('largeur $width, texte x$scale', (tester) async {
        tester.view.physicalSize = Size(width, 760) * 2;
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(ProviderScope(
          overrides: [
            currentTrackProvider.overrideWith((ref) => track),
            playerStateStreamProvider.overrideWith(
              (ref) => Stream.value(PlayerState(true, ProcessingState.ready)),
            ),
            positionStreamProvider.overrideWith(
                (ref) => Stream.value(const Duration(seconds: 4))),
            waitingForRetryProvider.overrideWith((ref) => Stream.value(false)),
            sleepTimerRemainingStreamProvider
                .overrideWith((ref) => Stream.value(null)),
            favoriteIdsProvider.overrideWith((ref) => const {}),
            downloadedEntriesProvider.overrideWith((ref) => const []),
          ],
          child: MaterialApp(
            theme: AppTheme.dark,
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: const PlayerScreen(),
              ),
            ),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull);

        double rowOf(IconData icon) => tester.getCenter(find.byIcon(icon)).dy;
        expect(rowOf(Icons.skip_next), rowOf(Icons.skip_previous));
        expect(rowOf(Icons.pause_circle_filled), rowOf(Icons.skip_previous));
        final chips = tester.getCenter(find.text('Minuteur')).dy;
        expect((rowOf(Icons.download_outlined) - chips).abs(), lessThan(4));
        expect((rowOf(Icons.favorite_border) - chips).abs(), lessThan(4));
      });
    }
  }
}
