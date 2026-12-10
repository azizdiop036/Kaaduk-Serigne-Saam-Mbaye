import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants.dart';
import '../../core/services/notification_service.dart';
import '../../widgets/mini_player_bar.dart';

class RootScaffold extends StatefulWidget {
  final Widget child;

  const RootScaffold({super.key, required this.child});

  @override
  State<RootScaffold> createState() => _RootScaffoldState();
}

class _RootScaffoldState extends State<RootScaffold> {
  static const _tabs = ['/', '/library', '/tasbih', '/quran', '/plus'];

  @override
  void initState() {
    super.initState();
    // After the first frame, so the system dialog shows over the app.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NotificationService.maybeAskOnFirstLaunch();
    });
  }

  int _indexForLocation(String location) {
    final index = _tabs.indexWhere((t) => location == t);
    return index == -1 ? 0 : index;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    final location = GoRouterState.of(context).matchedLocation;
    final currentIndex = _indexForLocation(location);

    // Tabs replace each other, so system back returns to Accueil first and
    // only leaves the app from there.
    return PopScope(
      canPop: location == '/',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: Scaffold(
        body: child,
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MiniPlayerBar(),
            NavigationBar(
              selectedIndex: currentIndex,
              onDestinationSelected: (index) => context.go(_tabs[index]),
              destinations: const [
                NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Accueil'),
                NavigationDestination(
                  icon: _ImageNavIcon(AppConstants.audioIconAsset, scale: 1.0),
                  label: 'Audios',
                ),
                // No zoom: this artwork already fills its frame.
                NavigationDestination(
                  icon: _ImageNavIcon(AppConstants.tasbihIconAsset, scale: 1.0),
                  label: 'Kourouss',
                ),
                NavigationDestination(
                    icon: _ImageNavIcon(AppConstants.coranIconAsset),
                    label: 'Coran'),
                NavigationDestination(icon: Icon(Icons.menu), label: 'Plus'),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Navigation bar icon from a PNG asset, zoomed in to compensate for the
/// margin around the artwork.
class _ImageNavIcon extends StatelessWidget {
  final String asset;
  final double scale;

  const _ImageNavIcon(this.asset, {this.scale = 1.6});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 30,
      height: 30,
      child: ClipRect(
        child: Transform.scale(
          scale: scale,
          child: Image.asset(asset, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
