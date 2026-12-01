import 'package:flutter/material.dart';
import '../../config/map_config.dart';
import '../models/walking_route.dart';
import '../services/offline_map_data.dart';
import '../services/route_planner.dart';
import 'route_actions.dart';
import 'route_endpoint_fields.dart';
import 'route_summary.dart';

class DirectionsPanel extends StatelessWidget {
  const DirectionsPanel({super.key, required this.planner, required this.data});
  final RoutePlanner planner;
  final OfflineMapData data;

  String get _modeLabel => switch (planner.mode) {
    TravelMode.walk => 'Walk',
    TravelMode.drive => 'Drive',
    TravelMode.motorcycle => 'Motorcycle approx.',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final onlineConfigured = planner.onlineRoutingConfigured;
    final onlineActive = onlineConfigured && MapConfig.networkEnabled;

    return Material(
      color: cs.surface,
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: cs.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('Directions', style: theme.textTheme.titleLarge),
            subtitle: Text(
              '$_modeLabel · ${onlineActive ? 'Southeast Asia (11 countries)' : 'Online road routing inactive'}',
            ),
            trailing: IconButton(
              tooltip: 'Close directions',
              onPressed: planner.close,
              icon: const Icon(Icons.close),
            ),
          ),
          Divider(height: 1, color: cs.outlineVariant),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final mode in TravelMode.values)
                        ChoiceChip(
                          label: Text(switch (mode) {
                            TravelMode.walk => 'Walk',
                            TravelMode.drive => 'Drive',
                            TravelMode.motorcycle => 'Motorcycle approx.',
                          }),
                          selected: planner.mode == mode,
                          selectedColor: cs.primary,
                          labelStyle: TextStyle(
                            color: planner.mode == mode
                                ? cs.onPrimary
                                : cs.onSurface,
                            fontWeight: planner.mode == mode
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: planner.mode == mode
                                ? cs.primary
                                : cs.outlineVariant,
                          ),
                          shape: const StadiumBorder(),
                          onSelected: (_) => planner.setMode(mode),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (!onlineConfigured)
                    _NoticeBox(
                      icon: Icons.info_outline,
                      color: cs.surfaceContainerHighest,
                      borderColor: cs.outlineVariant,
                      text:
                          'Online road routing is not configured. Set ROUTING_PROXY_URL (or ROUTING_BASE_URL and ROUTING_API_KEY) to enable 11-country road directions. Only straight-line estimates are available outside the local demo area.',
                    )
                  else if (!MapConfig.networkEnabled)
                    _NoticeBox(
                      icon: Icons.wifi_off_rounded,
                      color: cs.surfaceContainerHighest,
                      borderColor: cs.outlineVariant,
                      text:
                          'Offline mode: regional basemap and place search remain available, while road directions require an online connection (straight-line estimate only).',
                    ),
                  if (planner.mode == TravelMode.motorcycle) ...[
                    if (!onlineConfigured || !MapConfig.networkEnabled)
                      const SizedBox(height: 8),
                    _NoticeBox(
                      icon: Icons.two_wheeler_outlined,
                      color: cs.surfaceContainerHighest,
                      borderColor: cs.outlineVariant,
                      text:
                          'Motorcycle mode approximates car routing; motorcycle restrictions may differ.',
                    ),
                  ],
                  RouteEndpointFields(planner: planner, data: data),
                  const SizedBox(height: 4),
                  FilledButton.icon(
                    onPressed:
                        planner.busy ||
                            planner.from == null ||
                            planner.to == null
                        ? null
                        : planner.calculate,
                    icon: Icon(switch (planner.mode) {
                      TravelMode.walk => Icons.directions_walk,
                      TravelMode.drive => Icons.directions_car_outlined,
                      TravelMode.motorcycle => Icons.two_wheeler_outlined,
                    }),
                    label: Text(
                      planner.busy
                          ? 'Calculating route…'
                          : switch (planner.mode) {
                              TravelMode.walk => 'Calculate walking route',
                              TravelMode.drive => 'Calculate driving route',
                              TravelMode.motorcycle =>
                                'Calculate motorcycle route',
                            },
                    ),
                  ),
                  if (planner.busy) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  if (planner.error != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        planner.error!,
                        style: TextStyle(color: cs.error),
                      ),
                    ),
                  if (planner.result != null)
                    RouteSummary(route: planner.result!),
                  RouteActions(planner: planner, data: data),
                  const SizedBox(height: 4),
                  ExpansionTile(
                    tilePadding: EdgeInsets.zero,
                    childrenPadding: const EdgeInsets.only(bottom: 8),
                    title: Text(
                      'Offline routing & coverage',
                      style: theme.textTheme.labelLarge,
                    ),
                    children: [
                      _CoverageRow(
                        label: 'Regional basemap',
                        value:
                            'All 11 SEA countries (online + offline display pack)',
                      ),
                      _CoverageRow(
                        label: 'Regional place search',
                        value: 'All 11 SEA countries (online + offline index)',
                      ),
                      _CoverageRow(
                        label: 'Online road routing',
                        value: onlineActive
                            ? 'Configured for 11-country road & walking routes'
                            : !onlineConfigured
                            ? 'Not configured (straight-line fallback)'
                            : 'Paused offline (straight-line fallback)',
                      ),
                      _CoverageRow(
                        label: 'Offline routing graph',
                        value:
                            'Optional local Intramuros demo only (display pack is not a regional road graph)',
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: planner.showCoverage,
                            child: const Text('Show offline demo area'),
                          ),
                          TextButton(
                            onPressed: planner.busy ? null : planner.sample,
                            child: Text(
                              planner.isDriving
                                  ? 'Try sample drive'
                                  : 'Try sample walk',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoticeBox extends StatelessWidget {
  const _NoticeBox({
    required this.icon,
    required this.color,
    required this.borderColor,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final Color borderColor;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: borderColor),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    ),
  );
}

class _CoverageRow extends StatelessWidget {
  const _CoverageRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
