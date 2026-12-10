import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants.dart';
import '../../core/services/local_store.dart';
import '../../core/services/xassida_download_service.dart';
import '../../core/theme.dart';
import '../../core/utils/confirm_dialog.dart';
import '../../core/utils/error_messages.dart';
import '../../models/xassida.dart';
import '../../providers/xassidas_provider.dart';
import '../../core/utils/insets.dart';

final _xassidaSearchProvider = StateProvider<String>((ref) => '');

class XassidaScreen extends ConsumerWidget {
  const XassidaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final xassidasAsync = ref.watch(xassidasProvider);
    final downloadedFallback = ref.watch(downloadedXassidasProvider);
    final query = ref.watch(_xassidaSearchProvider).trim().toLowerCase();
    // Watched only to re-sort when downloads or pins change.
    ref.watch(xassidaDownloadsRevisionProvider);
    ref.watch(xassidaPinsRevisionProvider);

    List<Xassida> sortAndFilter(List<Xassida> source) {
      final filtered = query.isEmpty
          ? source
          : source.where((x) => x.title.toLowerCase().contains(query)).toList();
      final sorted = [...filtered]..sort((a, b) {
          final aPinned = LocalStore.isXassidaPinned(a.id);
          final bPinned = LocalStore.isXassidaPinned(b.id);
          if (aPinned != bPinned) return aPinned ? -1 : 1;
          if (aPinned && bPinned) {
            final aOrder = LocalStore.xassidaPinOrder(a.id) ?? 0;
            final bOrder = LocalStore.xassidaPinOrder(b.id) ?? 0;
            return aOrder.compareTo(bOrder);
          }
          final aDown = XassidaDownloadService.isDownloaded(a.id) ? 0 : 1;
          final bDown = XassidaDownloadService.isDownloaded(b.id) ? 0 : 1;
          if (aDown != bDown) return aDown.compareTo(bDown);
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        });
      return sorted;
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: const Text('Xassida')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              height: 96,
              width: double.infinity,
              child: Image.asset(
                AppConstants.xassidaBannerAsset,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              onChanged: (v) =>
                  ref.read(_xassidaSearchProvider.notifier).state = v,
              decoration: InputDecoration(
                hintText: 'Rechercher un xassida…',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Theme.of(context).cardColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
              ),
            ),
          ),
          Expanded(
            child: xassidasAsync.when(
              // Downloaded xassidas are shown while the list loads.
              loading: () {
                final local = sortAndFilter(downloadedFallback);
                if (local.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                return Column(
                  children: [
                    const LinearProgressIndicator(minHeight: 2),
                    Expanded(child: _XassidaList(xassidas: local)),
                  ],
                );
              },
              error: (err, _) {
                final fallback = sortAndFilter(downloadedFallback);
                return fallback.isEmpty
                    ? Center(child: Text(friendlyErrorMessage(err)))
                    : _XassidaList(xassidas: fallback);
              },
              data: (xassidas) {
                final sorted = sortAndFilter(xassidas);
                if (sorted.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        query.isEmpty
                            ? 'Aucun xassida publié pour le moment.'
                            : 'Aucun résultat pour « $query ».',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                return _XassidaList(xassidas: sorted);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _XassidaList extends StatelessWidget {
  final List<Xassida> xassidas;
  const _XassidaList({required this.xassidas});

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding:
          withBottomInset(context, const EdgeInsets.fromLTRB(16, 4, 16, 16)),
      itemCount: xassidas.length,
      itemBuilder: (context, index) =>
          _XassidaTile(xassida: xassidas[index], position: index + 1),
    );
  }
}

class _XassidaTile extends ConsumerStatefulWidget {
  final Xassida xassida;
  final int position;
  const _XassidaTile({required this.xassida, required this.position});

  @override
  ConsumerState<_XassidaTile> createState() => _XassidaTileState();
}

class _XassidaTileState extends ConsumerState<_XassidaTile> {
  bool _opening = false;

  Future<void> _download(BuildContext context,
      XassidaDownloadsController downloadsController) async {
    try {
      await downloadsController.download(widget.xassida);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(friendlyErrorMessage(e))),
        );
      }
    }
  }

  Future<void> _open(BuildContext context) async {
    final xassida = widget.xassida;
    if (kIsWeb) {
      // flutter_pdfview does not support the web: use the browser viewer.
      if (xassida.pdfUrl.isNotEmpty) {
        await launchUrl(Uri.parse(xassida.pdfUrl),
            mode: LaunchMode.externalApplication);
      }
      return;
    }

    var path = XassidaDownloadService.localPathFor(xassida.id);
    if (path == null) {
      if (xassida.pdfUrl.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Ce xassida n’est disponible que hors connexion.')),
          );
        }
        return;
      }
      setState(() => _opening = true);
      try {
        // Opening a Xassida keeps it downloaded for next time.
        await ref.read(xassidaDownloadsControllerProvider).download(xassida);
        path = XassidaDownloadService.localPathFor(xassida.id);
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(friendlyErrorMessage(e))),
          );
        }
        return;
      } finally {
        if (mounted) setState(() => _opening = false);
      }
    }
    if (path != null && context.mounted) {
      context.push('/xassida/reader',
          extra: {'filePath': path, 'title': xassida.title});
    }
  }

  @override
  Widget build(BuildContext context) {
    final xassida = widget.xassida;
    final isDownloaded = XassidaDownloadService.isDownloaded(xassida.id);
    final isPinned = LocalStore.isXassidaPinned(xassida.id);
    final progress = ref.watch(xassidaDownloadProgressProvider(xassida.id));
    final downloadsController = ref.read(xassidaDownloadsControllerProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: isPinned
            ? Border.all(color: AppTheme.accentOf(context), width: 1.4)
            : Border.all(
                color: AppTheme.accentOf(context).withValues(alpha: 0.25),
                width: 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(context),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor:
                    AppTheme.accentOf(context).withValues(alpha: 0.18),
                child: Text(
                  '${widget.position}',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: AppTheme.primary),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      xassida.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (!kIsWeb) ...[
                IconButton(
                  icon: Icon(
                    isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                    color: isPinned ? AppTheme.accentOf(context) : null,
                    size: 20,
                  ),
                  tooltip: isPinned ? 'Désépingler' : 'Épingler en favori',
                  onPressed: () => downloadsController.togglePin(xassida.id),
                ),
                if (_opening)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                else if (isDownloaded)
                  IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    tooltip: 'Supprimer le téléchargement',
                    onPressed: () async {
                      final confirmed = await confirmAction(
                        context,
                        title: 'Supprimer ce téléchargement ?',
                        message:
                            '« ${xassida.title} » sera supprimé de votre appareil. '
                            'Vous pourrez le retélécharger tant qu\'il reste disponible.',
                      );
                      if (confirmed) {
                        await downloadsController.remove(xassida.id);
                      }
                    },
                  )
                else if (progress != null)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(value: progress.fraction),
                  )
                else if (xassida.pdfUrl.isNotEmpty)
                  IconButton(
                    icon: const Icon(Icons.download_outlined, size: 20),
                    tooltip: 'Télécharger pour lire hors connexion',
                    onPressed: () => _download(context, downloadsController),
                  ),
              ] else
                const Icon(Icons.open_in_new, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
