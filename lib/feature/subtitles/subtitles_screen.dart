import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/common/utils/time_format.dart';
import 'package:pocket_studio/media/subtitle-engine/subtitle.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

class SubtitlesScreen extends ConsumerWidget {
  const SubtitlesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(subtitlesControllerProvider);
    final controller = ref.read(subtitlesControllerProvider.notifier);

    if (state.loading) {
      return const LoadingState(label: 'Importing…');
    }
    if (state.doc == null) {
      return Column(
        children: [
          if (state.error != null) _ErrorBanner(text: state.error!),
          Expanded(child: EmptyState(
        icon: Icons.subtitles_outlined,
        title: 'No subtitles loaded',
        message:
            'Import an .srt or .txt file to edit cues, sync timings, translate '
            'with your configured model, and export SRT.',
        actionLabel: 'Import SRT / TXT',
        onAction: controller.importFile,
          )),
        ],
      );
    }

    final doc = state.doc!;
    return Column(
      children: [
        _Toolbar(
          doc: doc,
          translating: state.translating,
          onTranslate: (lang) => controller.translate(lang),
          onShift: controller.shiftAll,
          onAdd: controller.addCue,
          onExport: () => controller.export(),
          onExportTranslated: () => controller.export(useTranslation: true),
        ),
        if (state.info != null)
          _InfoBanner(text: state.info!, onDismiss: () {}),
        if (state.error != null) _ErrorBanner(text: state.error!),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            itemCount: doc.cues.length,
            itemBuilder: (context, index) => _CueTile(
              cue: doc.cues[index],
              onEdit: () => _editCue(context, ref, doc, index),
              onDelete: () => controller.deleteCue(index),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _editCue(
    BuildContext context,
    WidgetRef ref,
    SubtitleDocument doc,
    int index,
  ) async {
    final cue = doc.cues[index];
    final start = TextEditingController(text: TimeFormat.timecode(cue.startMs));
    final end = TextEditingController(text: TimeFormat.timecode(cue.endMs));
    final text = TextEditingController(text: cue.text);

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit cue'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: start,
                      keyboardType: TextInputType.datetime,
                      decoration: const InputDecoration(
                        labelText: 'Start',
                        hintText: '00:00:01.00',
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: end,
                      keyboardType: TextInputType.datetime,
                      decoration: const InputDecoration(
                        labelText: 'End',
                        hintText: '00:00:04.00',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: text,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Text'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true) {
      final startMs = _parseTimecode(start.text);
      final endMs = _parseTimecode(end.text);
      if (startMs == null || endMs == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Times must use hh:mm:ss.mmm (e.g. 00:00:01.500).'),
          ),
        );
        start.dispose();
        end.dispose();
        text.dispose();
        return;
      }
      ref
          .read(subtitlesControllerProvider.notifier)
          .updateCue(index, startMs, endMs, text.text.trim());
    }
    start.dispose();
    end.dispose();
    text.dispose();
  }

  static int? _parseTimecode(String input) {
    final parts = input.replaceAll(',', '.').split('.');
    final hms = parts.first.split(':');
    if (hms.length != 3) return null;
    final h = int.tryParse(hms[0]);
    final m = int.tryParse(hms[1]);
    final s = int.tryParse(hms[2]);
    final milli = parts.length > 1
        ? (int.tryParse(parts[1].padRight(3, '0')) ?? 0)
        : 0;
    if (h == null || m == null || s == null) return null;
    return ((h * 60 + m) * 60 + s) * 1000 + milli;
  }
}

class _Toolbar extends ConsumerStatefulWidget {
  const _Toolbar({
    required this.doc,
    required this.translating,
    required this.onTranslate,
    required this.onShift,
    required this.onAdd,
    required this.onExport,
    required this.onExportTranslated,
  });

  final SubtitleDocument doc;
  final bool translating;
  final ValueChanged<String> onTranslate;
  final ValueChanged<int> onShift;
  final VoidCallback onAdd;
  final VoidCallback onExport;
  final VoidCallback onExportTranslated;

  @override
  ConsumerState<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends ConsumerState<_Toolbar> {
  String? _language;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final doc = widget.doc;
    final translating = widget.translating;
    const langs = <String, String>{
      'es': 'Spanish',
      'fr': 'French',
      'id': 'Indonesian',
      'my': 'Burmese (\u1019\u103c\u1014\u103a\u1019\u102c)',
      'th': 'Thai',
      'en': 'English',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  doc.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              CompactActionButton(
                icon: Icons.upload_file_rounded,
                label: 'Import',
                onPressed: () async {
                  await ref
                      .read(subtitlesControllerProvider.notifier)
                      .importFile();
                },
              ),
            ],
          ),
          Text(
            '${doc.cues.length} cues • ${TimeFormat.clock(doc.totalDurationMs)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                CompactActionButton(
                  icon: Icons.fast_rewind_rounded,
                  label: '-0.5s',
                  onPressed: () => widget.onShift(-500),
                ),
                const SizedBox(width: 6),
                CompactActionButton(
                  icon: Icons.fast_forward_rounded,
                  label: '+0.5s',
                  onPressed: () => widget.onShift(500),
                ),
                const SizedBox(width: 6),
                CompactActionButton(
                  icon: Icons.add_rounded,
                  label: 'Add cue',
                  onPressed: widget.onAdd,
                ),
                const SizedBox(width: 6),
                CompactActionButton(
                  icon: Icons.save_outlined,
                  label: 'Export SRT',
                  onPressed: widget.onExport,
                ),
                if (widget.doc.cues.any((c) => c.translation != null)) ...[
                  const SizedBox(width: 6),
                  CompactActionButton(
                    icon: Icons.translate_rounded,
                    label: 'Export translated',
                    active: true,
                    onPressed: widget.onExportTranslated,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: theme.colorScheme.surfaceContainerHighest,
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      hint: const Text('Translate to…'),
                      isExpanded: true,
                      value: _language,
                      items: [
                        for (final entry in langs.entries)
                          DropdownMenuItem(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: (v) => setState(() => _language = v),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CompactActionButton(
                icon: Icons.translate_rounded,
                label: translating ? 'Translating…' : 'Translate',
                active: translating,
                onPressed: _language == null
                    ? null
                    : () {
                        widget.onTranslate(_language!);
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CueTile extends StatelessWidget {
  const _CueTile({
    required this.cue,
    required this.onEdit,
    required this.onDelete,
  });

  final SubtitleCue cue;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlowCard(
        padding: const EdgeInsets.all(12),
        onTap: onEdit,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                color: AppColors.violet.withValues(alpha: 0.16),
              ),
              child: Text(
                '${cue.index}',
                style: const TextStyle(
                  color: AppColors.violetBright,
                  fontWeight: FontWeight.w800,
                  fontSize: 11,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${TimeFormat.timecode(cue.startMs)} → ${TimeFormat.timecode(cue.endMs)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.electricBlueBright,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    cue.text.isEmpty ? '(empty cue)' : cue.text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cue.text.isEmpty
                          ? theme.colorScheme.onSurface.withValues(alpha: 0.4)
                          : null,
                      fontStyle: cue.text.isEmpty ? FontStyle.italic : null,
                    ),
                  ),
                  if (cue.translation != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      cue.translation!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.aqua,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              color: AppColors.danger,
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({required this.text, required this.onDismiss});
  final String text;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: AppColors.aqua.withValues(alpha: 0.12),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.check_circle_outline_rounded,
          size: 16,
          color: AppColors.aqua,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.aqua, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(10),
      color: AppColors.danger.withValues(alpha: 0.12),
    ),
    child: Row(
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 16,
          color: AppColors.danger,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: AppColors.danger, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}
