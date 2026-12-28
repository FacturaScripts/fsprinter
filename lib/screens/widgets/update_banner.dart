import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/l10n.dart';
import '../../providers/update_provider.dart';

/// Aviso fijo de versión nueva, con el progreso de su descarga. No ocupa
/// espacio mientras la app está al día.
class UpdateBanner extends ConsumerWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updateProvider);
    final info = update.info;
    if (update.phase == UpdatePhase.none || info == null) {
      return const SizedBox.shrink();
    }

    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final text = switch (update.phase) {
      UpdatePhase.downloading => l10n.updateDownloading(update.percent),
      UpdatePhase.ready =>
        info.isAppImage ? l10n.updateRestarting : l10n.updateInstalling,
      UpdatePhase.failed => l10n.updateFailed(update.error),
      _ => l10n.updateAvailable(info.version),
    };
    final canInstall = update.phase == UpdatePhase.available ||
        update.phase == UpdatePhase.failed;

    return Material(
      color: colors.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            Row(
              children: [
                Icon(Icons.system_update_alt,
                    color: colors.onTertiaryContainer),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(text,
                      style: TextStyle(color: colors.onTertiaryContainer)),
                ),
                if (canInstall)
                  TextButton(
                    onPressed: ref.read(updateProvider.notifier).install,
                    child: Text(update.phase == UpdatePhase.failed
                        ? l10n.updateRetry
                        : l10n.updateDownload),
                  ),
              ],
            ),
            if (update.phase == UpdatePhase.downloading)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: LinearProgressIndicator(value: update.percent / 100),
              ),
          ],
        ),
      ),
    );
  }
}
