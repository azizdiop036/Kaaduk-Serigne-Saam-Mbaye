import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../core/services/local_store.dart';
import '../../core/theme.dart';
import '../../providers/tasbih_provider.dart';

const Map<String, String> _dhikrTranslations = {
  'سبحان الله': 'SubhanAllah',
  'الحمد لله': 'Alhamdulillah',
  'الله أكبر': 'Allahu Akbar',
  'لا إله إلا الله': 'La ilaha illa Allah',
  'أستغفر الله': 'Astaghfirullah',
};

/// Latin name shown under a dhikr: built in for the presets, typed by the
/// listener for a custom one (null if they left it empty).
String? _transcriptionOf(String dhikr) =>
    _dhikrTranslations[dhikr] ?? LocalStore.customDhikrTranscription(dhikr);

class TasbihScreen extends ConsumerStatefulWidget {
  const TasbihScreen({super.key});

  @override
  ConsumerState<TasbihScreen> createState() => _TasbihScreenState();
}

const int _historyPageSize = 10;

/// Section of the settings sheet to show.
enum _SettingsSection { all, dhikr, goal }

class _TasbihScreenState extends ConsumerState<TasbihScreen> {
  final _customDhikrController = TextEditingController();
  final _customTranscriptionController = TextEditingController();
  final _customGoalController = TextEditingController();
  bool _showAllHistory = false;

  // Captured in initState: `ref` can't be used inside dispose().
  late final TasbihController _controller;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // See TasbihController.startKeepAlive; only while the screen is visible.
    _controller = ref.read(tasbihControllerProvider);
    _controller.startKeepAlive();
    _lifecycle = AppLifecycleListener(
      onShow: _controller.startKeepAlive,
      onHide: _controller.stopKeepAlive,
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller.stopKeepAlive();
    _customDhikrController.dispose();
    _customTranscriptionController.dispose();
    _customGoalController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(tasbihCountProvider);
    final dhikr = ref.watch(tasbihCurrentDhikrProvider);
    final goal = ref.watch(tasbihGoalProvider);
    final history = ref.watch(tasbihHistoryProvider);
    final controller = ref.read(tasbihControllerProvider);
    final progress = goal > 0 ? (count / goal).clamp(0.0, 1.0) : 0.0;
    final translation = _transcriptionOf(dhikr);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kourouss'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Réglages',
            onPressed: () =>
                _openSettingsSheet(context, controller, _SettingsSection.all),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        children: [
          const SizedBox(height: 8),
          // Keeps the space reserved so the counter button never moves when
          // the goal is reached.
          Visibility(
            visible: progress >= 1,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: const Center(
              child: Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'Objectif atteint 🎉',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => _openSettingsSheet(
                  context, controller, _SettingsSection.dhikr),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Column(
                  children: [
                    Text(
                      dhikr,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                          fontSize: 30, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (translation != null) ...[
                          Text(translation,
                              style: const TextStyle(fontSize: 15)),
                          const SizedBox(width: 6),
                        ],
                        Icon(Icons.edit_outlined,
                            size: 16, color: AppTheme.accentOf(context)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Center(
            child: _TallyCounterDevice(
              count: count,
              goal: goal,
              onIncrement: () => controller.increment(),
              onReset: () => _confirmReset(context, controller),
              onEditGoal: () => _openSettingsSheet(
                  context, controller, _SettingsSection.goal),
            ),
          ),
          const SizedBox(height: 20),
          Center(
            child: _ActionButton(
              icon: Icons.undo,
              label: 'Annuler',
              onTap: controller.undo,
            ),
          ),
          const SizedBox(height: 32),
          Text('Historique', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (history.isEmpty) const Text('Aucun historique pour le moment.'),
          ...(_showAllHistory ? history : history.take(_historyPageSize))
              .map((entry) {
            final endedAt = DateTime.parse(entry['endedAt'] as String);
            // Older sessions have no dhikr; they used the default one.
            final entryDhikr = entry['dhikr'] as String? ?? dhikrPresets.first;
            final entryGoal = entry['goal'] as int? ?? 0;
            final entryCount = entry['count'] as int? ?? 0;
            final entryTranslation = _transcriptionOf(entryDhikr);
            final textTheme = Theme.of(context).textTheme;
            // Date and count, then the dhikr and its transcription, if any.
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          intl.DateFormat('dd/MM/yy HH:mm').format(endedAt),
                          style: textTheme.bodyLarge,
                        ),
                      ),
                      Text(
                        entryGoal > 0
                            ? '$entryCount / $entryGoal'
                            : '$entryCount',
                        style: textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        entryDhikr,
                        textDirection: TextDirection.rtl,
                        style: textTheme.bodyMedium,
                      ),
                      if (entryTranslation != null)
                        Text(
                          entryTranslation,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppTheme.accentOf(context),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            );
          }),
          if (!_showAllHistory && history.length > _historyPageSize)
            Center(
              child: TextButton(
                onPressed: () => setState(() => _showAllHistory = true),
                child: const Text('Voir plus'),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openSettingsSheet(
    BuildContext context,
    TasbihController controller,
    _SettingsSection section,
  ) {
    final showDhikr = section != _SettingsSection.goal;
    final showGoal = section != _SettingsSection.dhikr;
    final showToggles = section == _SettingsSection.all;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.of(context).viewInsets.bottom,
          ),
          // Full width, so every section of the sheet has the same width.
          child: SizedBox(
            width: double.infinity,
            child: Consumer(
              builder: (context, ref, _) {
                final dhikr = ref.watch(tasbihCurrentDhikrProvider);
                final goal = ref.watch(tasbihGoalProvider);
                final soundEnabled = ref.watch(tasbihSoundEnabledProvider);
                final vibrationEnabled =
                    ref.watch(tasbihVibrationEnabledProvider);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showDhikr) ...[
                      Text('Dhikr',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...dhikrPresets.map((d) => ChoiceChip(
                                label: Text(d),
                                selected: dhikr == d,
                                onSelected: (_) => controller.setDhikr(d),
                              )),
                          ActionChip(
                            label: const Text('Personnalisé…'),
                            onPressed: () async {
                              final custom = await _promptCustomDhikr(context);
                              if (custom != null && custom.$1.isNotEmpty) {
                                // Must be saved before setDhikr triggers a rebuild.
                                await LocalStore.setCustomDhikrTranscription(
                                    custom.$1, custom.$2);
                                await controller.setDhikr(custom.$1);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                    if (showDhikr && showGoal) const SizedBox(height: 20),
                    if (showGoal) ...[
                      Text('Objectif',
                          style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ...tasbihGoals.map((g) => ChoiceChip(
                                label: Text('$g'),
                                selected: goal == g,
                                onSelected: (_) => controller.setGoal(g),
                              )),
                          // A custom goal gets its own chip, so the
                          // "Personnalisé…" button stays available.
                          if (!tasbihGoals.contains(goal))
                            ChoiceChip(
                              label: Text('$goal'),
                              selected: true,
                              onSelected: (_) {},
                            ),
                          ChoiceChip(
                            label: const Text('Personnalisé…'),
                            selected: false,
                            onSelected: (_) async {
                              final custom =
                                  await _promptCustomGoal(context, goal);
                              if (custom != null && custom > 0) {
                                await controller.setGoal(custom);
                              }
                            },
                          ),
                        ],
                      ),
                    ],
                    if (showToggles) ...[
                      const SizedBox(height: 20),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Vibration'),
                        value: vibrationEnabled,
                        onChanged: (v) => controller.setVibrationEnabled(v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Son'),
                        value: soundEnabled,
                        onChanged: (v) => controller.setSoundEnabled(v),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  /// The dhikr text and its optional Latin transcription.
  Future<(String, String)?> _promptCustomDhikr(BuildContext context) {
    _customDhikrController.clear();
    _customTranscriptionController.clear();
    return showDialog<(String, String)>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Dhikr personnalisé'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _customDhikrController,
              autofocus: true,
              textDirection: TextDirection.rtl,
              decoration: const InputDecoration(
                labelText: 'Dhikr',
                hintText: 'السلام',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _customTranscriptionController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Transcription (facultatif)',
                hintText: 'Ex : As-Salam',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop((
              _customDhikrController.text.trim(),
              _customTranscriptionController.text.trim(),
            )),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Future<int?> _promptCustomGoal(BuildContext context, int currentGoal) {
    _customGoalController.text =
        tasbihGoals.contains(currentGoal) ? '' : '$currentGoal';
    return showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Objectif personnalisé'),
        content: TextField(
          controller: _customGoalController,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(hintText: 'Ex : 1500'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context)
                .pop(int.tryParse(_customGoalController.text.trim())),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmReset(
      BuildContext context, TasbihController controller) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Réinitialiser le compteur ?'),
        content: const Text('Le compte du jour sera remis à zéro.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Réinitialiser'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await controller.reset();
  }
}

/// Drawing of a hand tally counter, with a goal display, an LCD count and
/// the RESET and COUNT buttons.
class _TallyCounterDevice extends StatelessWidget {
  final int count;
  final int goal;
  final VoidCallback onIncrement;
  final VoidCallback onReset;
  final VoidCallback onEditGoal;

  const _TallyCounterDevice({
    required this.count,
    required this.goal,
    required this.onIncrement,
    required this.onReset,
    required this.onEditGoal,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentOf(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 240,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppTheme.primary, Color(0xFF0D2A1F)],
        ),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 14,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onEditGoal,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                alignment: Alignment.center,
                child: Text(
                  'Objectif : $goal',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primary),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xFF0A140F),
              borderRadius: BorderRadius.circular(10),
              border:
                  Border.all(color: accent.withValues(alpha: 0.4), width: 2),
            ),
            alignment: Alignment.center,
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
                color: accent,
                letterSpacing: 2,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'KOUROUSS',
            style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: accent,
                letterSpacing: 2),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                children: [
                  Text('RESET',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accent)),
                  const SizedBox(height: 6),
                  Material(
                    color: Colors.white,
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onReset,
                      child: const SizedBox(
                        width: 46,
                        height: 46,
                        child: Icon(Icons.restart_alt,
                            color: AppTheme.primary, size: 22),
                      ),
                    ),
                  ),
                ],
              ),
              Column(
                children: [
                  Text('COUNT',
                      style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: accent)),
                  const SizedBox(height: 6),
                  Material(
                    color: Colors.transparent,
                    shape: const CircleBorder(),
                    elevation: 6,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onIncrement,
                      child: Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            center: const Alignment(-0.3, -0.3),
                            colors: [
                              isDark
                                  ? const Color(0xFF8FF2CE)
                                  : const Color(0xFFE9CD87),
                              accent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _ActionButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Column(
          children: [
            Icon(icon,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.6)),
            const SizedBox(height: 4),
            Text(label,
                style:
                    TextStyle(fontSize: 11, color: AppTheme.accentOf(context))),
          ],
        ),
      ),
    );
  }
}
