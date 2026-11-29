import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:pocket_studio/app/providers.dart';
import 'package:pocket_studio/feature/settings/api_keys/api_keys_controller.dart';
import 'package:pocket_studio/core/designsystem/theme/colors.dart';
import 'package:pocket_studio/core/model/provider_config.dart';
import 'package:pocket_studio/core/designsystem/widgets/compact_action_button.dart';
import 'package:pocket_studio/core/designsystem/widgets/glow_card.dart';
import 'package:pocket_studio/core/designsystem/widgets/state_views.dart';

class ApiKeysScreen extends ConsumerWidget {
  const ApiKeysScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(apiKeysControllerProvider);
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: AppColors.violet.withValues(alpha: 0.12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 18,
                color: AppColors.violetBright,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Keys are stored in the device secure vault (Android '
                  'Keystore / iOS Keychain) and are never logged or shown. '
                  'Add your own keys from each provider.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface.withValues(alpha: 0.75),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (state.message != null) ...[
          const SizedBox(height: 10),
          _StatusBanner(text: state.message!, ok: true),
        ],
        if (state.error != null) ...[
          const SizedBox(height: 10),
          _StatusBanner(text: state.error!, ok: false),
        ],
        const SizedBox(height: 16),
        if (state.loading)
          const LoadingState(label: 'Loading keys…')
        else
          for (final config in state.configs)
            _ProviderCard(
              config: config,
              testing: state.testingId == config.providerId,
              saving: state.savingId == config.providerId,
            ),
      ],
    );
  }
}

class _ProviderCard extends ConsumerWidget {
  const _ProviderCard({
    required this.config,
    required this.testing,
    required this.saving,
  });

  final ProviderConfig config;
  final bool testing;
  final bool saving;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final controller = ref.read(apiKeysControllerProvider.notifier);
    final models = ProviderModels.forProvider(config.providerId);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlowCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _ProviderGlyph(providerId: config.providerId),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        config.label,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        config.hasKey ? 'Key saved' : 'No key saved',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: config.hasKey
                              ? AppColors.aqua
                              : theme.colorScheme.onSurface.withValues(
                                  alpha: 0.5,
                                ),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (testing)
                  const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  'Model',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: models.contains(config.model)
                          ? config.model
                          : null,
                      hint: const Text('Choose model'),
                      items: [
                        for (final m in models)
                          DropdownMenuItem(value: m, child: Text(m)),
                      ],
                      onChanged: (m) {
                        if (m != null)
                          controller.setModel(config.providerId, m);
                      },
                    ),
                  ),
                ),
              ],
            ),
            if (config.lastTest != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    config.lastTestOk == true
                        ? Icons.check_circle_outline_rounded
                        : Icons.cancel_outlined,
                    size: 15,
                    color: config.lastTestOk == true
                        ? AppColors.aqua
                        : AppColors.danger,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Last test: ${_timeAgo(config.lastTest!)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurface.withValues(
                          alpha: 0.6,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                CompactActionButton(
                  icon: Icons.key_rounded,
                  label: config.hasKey ? 'Replace key' : 'Add key',
                  active: true,
                  onPressed: saving
                      ? null
                      : () => _editKey(context, ref, config),
                ),
                CompactActionButton(
                  icon: Icons.bolt_rounded,
                  label: 'Test',
                  onPressed: testing || !config.hasKey
                      ? null
                      : () => controller.test(config.providerId),
                ),
                if (config.hasKey)
                  CompactActionButton(
                    icon: Icons.delete_outline_rounded,
                    label: 'Remove',
                    danger: true,
                    onPressed: () =>
                        _confirmRemove(context, controller, config),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editKey(
    BuildContext context,
    WidgetRef ref,
    ProviderConfig config,
  ) async {
    final keyController = TextEditingController();
    final groupController = TextEditingController();
    String? model = config.model;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('${config.label} API key'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (config.hasKey)
                  Text(
                    'A key is already saved (its value is never shown). '
                    'Replace it to update.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface
                          .withValues(alpha: 0.6),
                    ),
                  ),
                const SizedBox(height: 10),
                TextField(
                  controller: keyController,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'API key',
                    border: OutlineInputBorder(),
                  ),
                ),
                if (config.providerId == PsProviders.minimax) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: groupController,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'MiniMax Group ID',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  'Model',
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                DropdownButton<String>(
                  value:
                      ProviderModels.forProvider(config.providerId)
                          .contains(model)
                      ? model
                      : null,
                  hint: const Text('Choose model'),
                  items: [
                    for (final m in ProviderModels.forProvider(
                      config.providerId,
                    ))
                      DropdownMenuItem(value: m, child: Text(m)),
                  ],
                  onChanged: (m) => setState(() => model = m),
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
      ),
    );

    if (saved == true) {
      final key = keyController.text.trim();
      if (key.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Paste an API key to save it.')),
        );
      } else {
        await ref
            .read(apiKeysControllerProvider.notifier)
            .saveKey(
              config.providerId,
              key,
              model: model,
              groupId: groupController.text.trim().isEmpty
                  ? null
                  : groupController.text.trim(),
            );
      }
    }
  }

  Future<void> _confirmRemove(
    BuildContext context,
    ApiKeysController controller,
    ProviderConfig config,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${config.label} key?'),
        content: const Text('This deletes the key from the secure vault.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.removeKey(config.providerId);
  }

  String _timeAgo(DateTime time) {
    final diff = DateTime.now().difference(time);
    if (diff.inMinutes < 1) return 'just now';
    return '${diff.inMinutes}m ago';
  }
}

class _ProviderGlyph extends StatelessWidget {
  const _ProviderGlyph({required this.providerId});
  final String providerId;

  @override
  Widget build(BuildContext context) {
    final (icon, color) = switch (providerId) {
      PsProviders.openai => (Icons.auto_awesome_rounded, AppColors.aqua),
      PsProviders.gemini => (
        Icons.auto_awesome_rounded,
        AppColors.electricBlue,
      ),
      PsProviders.anthropic => (Icons.psychology_outlined, AppColors.amber),
      PsProviders.minimax => (Icons.linear_scale_rounded, AppColors.pink),
      PsProviders.groq => (Icons.bolt_rounded, AppColors.violet),
      _ => (Icons.cloud_outlined, AppColors.darkTextMuted),
    };
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: color.withValues(alpha: 0.15),
      ),
      child: Icon(icon, color: color, size: 22),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({required this.text, required this.ok});
  final String text;
  final bool ok;

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.aqua : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: color.withValues(alpha: 0.12),
      ),
      child: Row(
        children: [
          Icon(
            ok
                ? Icons.check_circle_outline_rounded
                : Icons.error_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(color: color, fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}
