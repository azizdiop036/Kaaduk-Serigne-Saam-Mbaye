import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_pdfview/flutter_pdfview.dart';

import '../../core/services/local_store.dart';
import '../../core/theme.dart';
import '../../core/utils/error_messages.dart';

/// In-app PDF reader for Xassida. Reopens on the last page read and offers
/// night mode, go-to-page and full screen.
class PdfViewerScreen extends StatefulWidget {
  final String filePath;
  final String title;

  const PdfViewerScreen(
      {super.key, required this.filePath, required this.title});

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> {
  PDFViewController? _controller;
  int? _totalPages;
  late int _currentPage = LocalStore.xassidaLastPage(widget.filePath);
  // Page the PDFView is (re)created on: the saved page at first, then the
  // current one whenever night mode rebuilds it.
  late int _startPage = _currentPage;
  String? _error;
  bool _ready = false;
  bool _nightMode = LocalStore.pdfNightMode();
  bool _fullScreen = false;

  @override
  void dispose() {
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  Future<void> _goToPage(int page) async {
    if (_controller == null || _totalPages == null) return;
    final target = page.clamp(0, _totalPages! - 1);
    await _controller!.setPage(target);
  }

  // Resumes on the last page read.
  void _onRender(int? pages) {
    setState(() {
      _totalPages = pages;
      _ready = true;
    });
  }

  void _onPageChanged(int? page) {
    final p = page ?? 0;
    setState(() => _currentPage = p);
    LocalStore.setXassidaLastPage(widget.filePath, p);
  }

  Future<void> _toggleNightMode() async {
    final next = !_nightMode;
    await LocalStore.setPdfNightMode(next);
    // nightMode is only read when the native view is created: rebuild it
    // (new key) on the page currently shown.
    setState(() {
      _nightMode = next;
      _startPage = _currentPage;
      _ready = false;
      _controller = null;
    });
  }

  void _toggleFullScreen() {
    setState(() => _fullScreen = !_fullScreen);
    SystemChrome.setEnabledSystemUIMode(
      _fullScreen ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
  }

  Future<void> _pickPage() async {
    final total = _totalPages;
    if (total == null || total < 2) return;
    var selected = _currentPage.toDouble();
    final page = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Aller à la page',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  '${selected.round() + 1} / $total',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.accentOf(context),
                  ),
                ),
                Slider(
                  value: selected,
                  max: (total - 1).toDouble(),
                  divisions: total - 1,
                  onChanged: (v) => setSheetState(() => selected = v),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () =>
                        Navigator.of(context).pop(selected.round()),
                    child: const Text('Aller'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (page != null) await _goToPage(page);
  }

  @override
  Widget build(BuildContext context) {
    final progress =
        (_totalPages ?? 0) > 0 ? (_currentPage + 1) / _totalPages! : 0.0;
    final pageBackground = _nightMode ? const Color(0xFF1E1E1E) : Colors.white;

    return Scaffold(
      backgroundColor: AppTheme.darkBackground,
      appBar: _fullScreen
          ? null
          : AppBar(
              title: Text(widget.title,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              actions: [
                IconButton(
                  tooltip: _nightMode ? 'Mode jour' : 'Mode nuit',
                  icon: Icon(_nightMode
                      ? Icons.light_mode_outlined
                      : Icons.dark_mode_outlined),
                  onPressed: _error == null ? _toggleNightMode : null,
                ),
                IconButton(
                  tooltip: 'Plein écran',
                  icon: const Icon(Icons.fullscreen),
                  onPressed: _error == null ? _toggleFullScreen : null,
                ),
              ],
            ),
      body: _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 48, color: AppTheme.mintAccent),
                    const SizedBox(height: 12),
                    Text(
                      friendlyErrorMessage(_error!),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            )
          : Stack(
              children: [
                Positioned.fill(
                  child: Container(
                    color: pageBackground,
                    child: PDFView(
                      key: ValueKey(_nightMode),
                      filePath: widget.filePath,
                      enableSwipe: true,
                      swipeHorizontal: false,
                      autoSpacing: true,
                      pageFling: true,
                      nightMode: _nightMode,
                      backgroundColor: pageBackground,
                      defaultPage: _startPage,
                      // BOTH never crops the page; HEIGHT cut off the right
                      // edge, where Arabic lines start.
                      fitPolicy: FitPolicy.BOTH,
                      onViewCreated: (controller) => _controller = controller,
                      onRender: _onRender,
                      onPageChanged: (page, total) => _onPageChanged(page),
                      onError: (error) =>
                          setState(() => _error = error.toString()),
                      onPageError: (page, error) =>
                          setState(() => _error = '$error'),
                    ),
                  ),
                ),
                if (!_ready)
                  Positioned.fill(
                    child: ColoredBox(
                      color: pageBackground,
                      child: const Center(
                        child: CircularProgressIndicator(
                            color: AppTheme.mintAccent),
                      ),
                    ),
                  ),
                if (_fullScreen)
                  Positioned(
                    top: 12,
                    right: 12,
                    child: SafeArea(
                      child: Material(
                        color: Colors.black.withValues(alpha: 0.45),
                        shape: const CircleBorder(),
                        child: IconButton(
                          tooltip: 'Quitter le plein écran',
                          icon: const Icon(Icons.fullscreen_exit,
                              color: Colors.white),
                          onPressed: _toggleFullScreen,
                        ),
                      ),
                    ),
                  ),
                if (_ready && _totalPages != null && !_fullScreen)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                        child: _PageBar(
                          currentPage: _currentPage,
                          totalPages: _totalPages!,
                          progress: progress,
                          onPrevious: _currentPage > 0
                              ? () => _goToPage(_currentPage - 1)
                              : null,
                          onNext: _currentPage < _totalPages! - 1
                              ? () => _goToPage(_currentPage + 1)
                              : null,
                          onPickPage: _pickPage,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _PageBar extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final double progress;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPickPage;

  const _PageBar({
    required this.currentPage,
    required this.totalPages,
    required this.progress,
    required this.onPrevious,
    required this.onNext,
    required this.onPickPage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.primary,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_left, color: Colors.white),
            onPressed: onPrevious,
          ),
          Expanded(
            // Tap the page counter to jump to any page.
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onPickPage,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Page ${currentPage + 1} / $totalPages',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.unfold_more,
                            size: 16, color: AppTheme.mintAccent),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.2),
                        color: AppTheme.mintAccent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right, color: Colors.white),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}
