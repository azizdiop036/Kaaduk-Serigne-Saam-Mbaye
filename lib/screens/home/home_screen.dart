import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme.dart';
import '../../core/utils/duration_format.dart';
import '../../core/utils/error_messages.dart';
import '../../models/announcement.dart';
import '../../models/audio_teaching.dart';
import '../../models/category.dart';
import '../../providers/downloads_provider.dart';
import '../../providers/library_provider.dart';
import '../../providers/notifications_provider.dart';
import '../../providers/player_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/offline_audio_list.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audiosAsync = ref.watch(publishedAudiosProvider);
    final mostPlayedAsync = ref.watch(mostPlayedAudiosProvider);
    final recommended = ref.watch(recommendedAudiosProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final playerController = ref.read(playerControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final downloadedAudios = ref.watch(downloadedAudiosProvider);
    final categories = categoriesAsync.valueOrNull ?? const <Category>[];

    String categoryName(String? categoryId) {
      if (categoryId == null) return 'Enseignement';
      final match = categories.where((c) => c.id == categoryId);
      return match.isEmpty ? 'Enseignement' : match.first.name;
    }

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 40,
        // Center keeps the logo square: `leading` is stretched to the
        // toolbar height.
        leading: const Center(
          child: Padding(
            padding: EdgeInsets.only(left: 10),
            child: AppLogo(size: 24),
          ),
        ),
        titleSpacing: 8,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              AppConstants.appName,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
            Text(
              'Bonne écoute',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.normal,
                color: AppTheme.accentOf(context),
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SizedBox(
              width: 42,
              height: 42,
              child: Badge(
                label: Text('$unreadCount'),
                isLabelVisible: unreadCount > 0,
                child: Material(
                  shape: const CircleBorder(),
                  color: AppTheme.accentOf(context).withValues(alpha: 0.16),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => context.push('/notifications'),
                    child: const Icon(Icons.notifications_outlined, size: 22),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: audiosAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => downloadedAudios.isEmpty
            ? Center(child: Text(friendlyErrorMessage(err)))
            : OfflineAudioList(
                audios: downloadedAudios,
                onTapAudio: (audio) => playAndOpen(
                    context, playerController, audio,
                    queue: downloadedAudios),
              ),
        data: (audios) {
          if (audios.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Aucun enseignement publié pour le moment. Revenez bientôt.',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }

          // `audios` is sorted newest first.
          final teachingOfDay = audios.first;
          final newest = audios.take(10).toList();

          return RefreshIndicator(
            onRefresh: () {
              ref.invalidate(announcementsProvider);
              return ref.refresh(publishedAudiosProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _FeaturedAudioCard(
                  audio: teachingOfDay,
                  categoryName: categoryName(teachingOfDay.categoryId),
                  onTap: () => playAndOpen(
                      context, playerController, teachingOfDay,
                      queue: audios),
                ),
                const _AnnouncementsSection(),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Nouveaux audios',
                        style: Theme.of(context).textTheme.titleMedium),
                    GestureDetector(
                      onTap: () => context.go('/library'),
                      child: Text(
                        'Voir tout',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppTheme.accentOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 160,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: newest.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final a = newest[index];
                      return _NewAudioCard(
                        audio: a,
                        onTap: () => playAndOpen(context, playerController, a,
                            queue: newest),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                Text('Les plus écoutés',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                mostPlayedAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (mostPlayed) => Column(
                    children: [
                      for (final a in mostPlayed)
                        _MostPlayedTile(
                          audio: a,
                          categoryName: categoryName(a.categoryId),
                          onTap: () => playAndOpen(context, playerController, a,
                              queue: mostPlayed),
                        ),
                    ],
                  ),
                ),
                if (recommended.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('Recommandé pour vous',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 8),
                  Column(
                    children: [
                      for (final a in recommended)
                        _MostPlayedTile(
                          audio: a,
                          categoryName: categoryName(a.categoryId),
                          onTap: () => playAndOpen(context, playerController, a,
                              queue: recommended),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 20),
                const _WaveDonationCard(),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FeaturedAudioCard extends StatelessWidget {
  final AudioTeaching audio;
  final String categoryName;
  final VoidCallback onTap;
  const _FeaturedAudioCard(
      {required this.audio, required this.categoryName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppTheme.primary, Color(0xFF255C44)],
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Enseignement du jour',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7), fontSize: 13),
            ),
            const SizedBox(height: 4),
            Text(
              audio.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 20),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const AppLogo(size: 72),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    '${formatDuration(audio.duration)} · $categoryName',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _NewAudioCard extends StatelessWidget {
  final AudioTeaching audio;
  final VoidCallback onTap;
  const _NewAudioCard({required this.audio, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 108,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 108,
              height: 84,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.accentOf(context).withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.headphones,
                  color: AppTheme.accentOf(context), size: 24),
            ),
            const SizedBox(height: 8),
            Text(
              audio.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _MostPlayedTile extends StatelessWidget {
  final AudioTeaching audio;
  final String categoryName;
  final VoidCallback onTap;
  const _MostPlayedTile(
      {required this.audio, required this.categoryName, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppTheme.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child:
                  const Icon(Icons.headphones, color: Colors.white, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    audio.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$categoryName · ${formatDuration(audio.duration)}',
                    style: TextStyle(
                        fontSize: 12, color: AppTheme.accentOf(context)),
                  ),
                ],
              ),
            ),
            Icon(Icons.play_arrow,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.5)),
          ],
        ),
      ),
    );
  }
}

class _AnnouncementsSection extends ConsumerWidget {
  const _AnnouncementsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final announcementsAsync = ref.watch(announcementsProvider);
    final announcements =
        announcementsAsync.valueOrNull ?? const <Announcement>[];
    if (announcements.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'ANNONCES',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              letterSpacing: 1,
              color: AppTheme.accentOf(context),
            ),
          ),
          const SizedBox(height: 10),
          _AnnouncementsCarousel(announcements: announcements),
        ],
      ),
    );
  }
}

// Shared by the card and its measuring pass so both get the same width.
const double _kCardPadding = 16;
const double _kCardImageSize = 72;
const double _kCardImageGap = 14;
const TextStyle _kCardTitleStyle =
    TextStyle(fontWeight: FontWeight.w800, fontSize: 16, letterSpacing: -0.2);
const TextStyle _kCardDescriptionStyle = TextStyle(fontSize: 12.5, height: 1.3);
const TextStyle _kCardLinkStyle =
    TextStyle(fontWeight: FontWeight.w700, fontSize: 11.5);

/// Announcement carousel that advances every 10 seconds and can also be
/// swiped.
class _AnnouncementsCarousel extends StatefulWidget {
  final List<Announcement> announcements;
  const _AnnouncementsCarousel({required this.announcements});

  @override
  State<_AnnouncementsCarousel> createState() => _AnnouncementsCarouselState();
}

class _AnnouncementsCarouselState extends State<_AnnouncementsCarousel> {
  final _controller = PageController();
  Timer? _timer;
  int _page = 0;

  // PageView gives all pages the same height, and descriptions are never
  // truncated, so the height is taken from the tallest card. Cards are laid
  // out off-screen (Offstage) to measure their real size.
  double? _measuredHeight;
  List<GlobalKey> _measureKeys = [];

  @override
  void initState() {
    super.initState();
    _resetMeasureKeys();
    _startAutoAdvance();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeight());
  }

  @override
  void didUpdateWidget(covariant _AnnouncementsCarousel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.announcements.length != widget.announcements.length) {
      _page = 0;
      _startAutoAdvance();
    }
    if (!identical(oldWidget.announcements, widget.announcements)) {
      _resetMeasureKeys();
      _measuredHeight = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureHeight());
    }
  }

  void _resetMeasureKeys() {
    _measureKeys =
        List.generate(widget.announcements.length, (_) => GlobalKey());
  }

  void _measureHeight() {
    if (!mounted) return;
    var tallest = 0.0;
    for (final key in _measureKeys) {
      final height = key.currentContext?.size?.height;
      if (height != null && height > tallest) tallest = height;
    }
    if (tallest > 0 && tallest != _measuredHeight) {
      setState(() => _measuredHeight = tallest);
    }
  }

  void _startAutoAdvance() {
    _timer?.cancel();
    if (widget.announcements.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      _page = (_page + 1) % widget.announcements.length;
      _controller.animateToPage(
        _page,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Nothing is shown until the height is measured, to avoid a frame with
    // an overflowing card.
    if (_measuredHeight == null) {
      return Offstage(
        child: Column(
          children: [
            for (var i = 0; i < widget.announcements.length; i++)
              Padding(
                key: _measureKeys[i],
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _AnnouncementCard(announcement: widget.announcements[i]),
              ),
          ],
        ),
      );
    }
    return Column(
      children: [
        SizedBox(
          height: _measuredHeight!,
          child: PageView.builder(
            controller: _controller,
            itemCount: widget.announcements.length,
            onPageChanged: (index) => _page = index,
            itemBuilder: (context, index) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child:
                  _AnnouncementCard(announcement: widget.announcements[index]),
            ),
          ),
        ),
        if (widget.announcements.length > 1) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < widget.announcements.length; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _page ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _page
                        ? AppTheme.accentOf(context)
                        : AppTheme.accentOf(context).withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AnnouncementCard extends StatelessWidget {
  final Announcement announcement;
  const _AnnouncementCard({required this.announcement});

  @override
  Widget build(BuildContext context) {
    final hasLink =
        announcement.linkUrl != null && announcement.linkUrl!.isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppTheme.accentOf(context);
    final surface = Theme.of(context).colorScheme.surface;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [accent.withValues(alpha: isDark ? 0.14 : 0.10), surface],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: hasLink
              ? () => launchUrl(Uri.parse(announcement.linkUrl!),
                  mode: LaunchMode.externalApplication)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(_kCardPadding),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    width: _kCardImageSize,
                    height: _kCardImageSize,
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: accent.withValues(alpha: 0.25), width: 1.5),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: announcement.imageUrl != null
                        ? CachedNetworkImage(
                            imageUrl: announcement.imageUrl!,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => _placeholder(context),
                          )
                        : _placeholder(context),
                  ),
                ),
                const SizedBox(width: _kCardImageGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        announcement.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _kCardTitleStyle,
                      ),
                      const SizedBox(height: 5),
                      // Not truncated: the carousel height fits every card.
                      Text(
                        announcement.description,
                        style: _kCardDescriptionStyle.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.65),
                        ),
                      ),
                      if (hasLink) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color:
                                accent.withValues(alpha: isDark ? 0.18 : 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Flexible(
                                child: Text(
                                  announcement.linkLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      _kCardLinkStyle.copyWith(color: accent),
                                ),
                              ),
                              const SizedBox(width: 3),
                              Icon(Icons.arrow_forward_rounded,
                                  size: 13, color: accent),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.28),
            accent.withValues(alpha: 0.12)
          ],
        ),
      ),
      alignment: Alignment.center,
      child: Icon(Icons.campaign_rounded, color: accent, size: 28),
    );
  }
}

class _WaveDonationCard extends ConsumerWidget {
  const _WaveDonationCard();

  static const _defaultTitle = 'Soutenir le projet';
  static const _defaultSubtitle =
      'Votre soutien nous aide à préserver et diffuser les enseignements.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder<List<String?>>(
      future: Future.wait([
        SupabaseService.fetchSetting('donations_enabled'),
        SupabaseService.fetchSetting('wave_link'),
        SupabaseService.fetchSetting('donation_card_title'),
        SupabaseService.fetchSetting('donation_card_subtitle'),
      ]),
      builder: (context, snapshot) {
        final results = snapshot.data;
        if (results == null) return const SizedBox.shrink();
        final enabled = results[0] == 'true';
        final link = results[1];
        if (!enabled || link == null || link.isEmpty) {
          return const SizedBox.shrink();
        }
        final title = (results[2] != null && results[2]!.isNotEmpty)
            ? results[2]!
            : _defaultTitle;
        final subtitle = (results[3] != null && results[3]!.isNotEmpty)
            ? results[3]!
            : _defaultSubtitle;
        return Container(
          decoration: BoxDecoration(
            color: const Color(0xFFEDEDED),
            borderRadius: BorderRadius.circular(16),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => launchUrl(Uri.parse(link),
                mode: LaunchMode.externalApplication),
            child: ListTile(
              leading:
                  const Icon(Icons.volunteer_activism, color: AppTheme.primary),
              title: Text(
                title,
                style: const TextStyle(
                    fontWeight: FontWeight.w600, color: Colors.black),
              ),
              subtitle: Text(
                subtitle,
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
              trailing: SizedBox(
                width: 44,
                height: 44,
                child: ClipOval(
                  child: Container(
                    color: const Color(0xFFEDEDED),
                    child: Transform.scale(
                      scale: 1.7,
                      child: Image.asset(
                        AppConstants.waveLogoAsset,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
