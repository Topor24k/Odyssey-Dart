import 'package:flutter/material.dart';

class OfflinePackState extends StatelessWidget {
  const OfflinePackState({
    super.key,
    required this.loading,
    required this.onRetry,
    this.problem,
  });
  final bool loading;
  final String? problem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (loading)
              const CircularProgressIndicator()
            else
              const Icon(Icons.map_outlined, size: 48),
            const SizedBox(height: 16),
            Text(
              problem ?? 'Opening offline map…',
              textAlign: TextAlign.center,
            ),
            if (!loading)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    ),
  );
}
