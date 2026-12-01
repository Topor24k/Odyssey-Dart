import 'package:flutter/material.dart';
import '../services/offline_tile_provider.dart';

class OfflineFeedback extends StatelessWidget {
  const OfflineFeedback({
    super.key,
    required this.source,
    required this.onRetry,
  });
  final OfflineTileProvider source;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: source,
    builder: (context, _) {
      final cs = Theme.of(context).colorScheme;
      return Material(
        color: cs.surface.withValues(alpha: 0.94),
        shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (source.loading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(Icons.offline_pin_outlined, size: 16),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  source.error ??
                      (source.loading
                          ? 'Opening this area…'
                          : 'Local pack · 11 countries'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              if (source.error != null)
                TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
    },
  );
}
