import 'dart:convert';
import 'dart:math' as math;

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:fl_clash/views/dashboard/dashboard.dart';
import 'package:fl_clash/views/dashboard/doki_country.dart';
import 'package:fl_clash/views/doki_glass.dart';
import 'package:fl_clash/views/proxies/card.dart' show selectGroupProxy;
import 'package:fl_clash/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _mapWidth = 1000.0;
const _mapHeight = 520.0;

Rect _dokiMapRect(Size size) {
  if (size.width <= 0 || size.height <= 0) return Rect.zero;
  final scale = math.min(
    size.width / _mapWidth,
    size.height / _mapHeight,
  ).toDouble();
  final width = _mapWidth * scale;
  final height = _mapHeight * scale;
  final freeHeight = math.max(0.0, size.height - height).toDouble();
  return Rect.fromLTWH(
    (size.width - width) / 2,
    freeHeight * 0.38,
    width,
    height,
  );
}

Color _dokiPingColor(BuildContext context, int? delay) {
  if (delay == null || delay <= 0) {
    return context.colorScheme.onSurfaceVariant;
  }
  if (delay <= 200) return context.colorScheme.success;
  if (delay <= 500) return context.colorScheme.warning;
  return context.colorScheme.error;
}

({
  Map<String, Offset> anchors,
  Map<String, Offset> positions,
}) _dokiMarkerLayout(
  List<_DokiCountrySummary> summaries,
  Rect mapRect,
) {
  final anchors = <String, Offset>{
    for (final summary in summaries)
      summary.country.code: Offset(
        mapRect.left +
            (summary.country.longitude + 180) / 360 * mapRect.width,
        mapRect.top +
            (82 - summary.country.latitude) / 142 * mapRect.height,
      ),
  };
  final positions = <String, Offset>{};
  final remaining = anchors.keys.toSet();

  while (remaining.isNotEmpty) {
    final seed = remaining.first;
    remaining.remove(seed);
    final cluster = <String>{seed};
    var expanded = true;
    while (expanded) {
      expanded = false;
      for (final candidate in remaining.toList()) {
        final point = anchors[candidate]!;
        if (cluster.any((code) => (anchors[code]! - point).distance < 28)) {
          cluster.add(candidate);
          remaining.remove(candidate);
          expanded = true;
        }
      }
    }

    if (cluster.length == 1) {
      positions[seed] = anchors[seed]!;
      continue;
    }

    final ordered = cluster.toList()..sort();
    final center = ordered
            .map((code) => anchors[code]!)
            .reduce((a, b) => a + b) /
        ordered.length.toDouble();
    final radius = math.max(18.0, ordered.length * 7.0).toDouble();
    for (var index = 0; index < ordered.length; index++) {
      final angle = -math.pi / 2 + 2 * math.pi * index / ordered.length;
      positions[ordered[index]] = Offset(
        (center.dx + math.cos(angle) * radius)
            .clamp(mapRect.left + 17, mapRect.right - 17)
            .toDouble(),
        (center.dy + math.sin(angle) * radius)
            .clamp(mapRect.top + 17, mapRect.bottom - 17)
            .toDouble(),
      );
    }
  }

  return (anchors: anchors, positions: positions);
}

class DokiMapView extends ConsumerStatefulWidget {
  const DokiMapView({super.key});

  @override
  ConsumerState<DokiMapView> createState() => _DokiMapViewState();
}

class _DokiMapViewState extends ConsumerState<DokiMapView> {
  final _mapController = TransformationController();
  late final Future<List<_DokiCountryPolygon>> _worldMap = _loadWorldMap();
  _DokiMapTab _tab = _DokiMapTab.map;
  String? _selectedCountryCode;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  Future<List<_DokiCountryPolygon>> _loadWorldMap() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/maps/world-110m.geojson',
      );
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const [];
      final features = decoded['features'];
      if (features is! List) return const [];
      return [
        for (final feature in features)
          if (feature is Map<String, dynamic>)
            if (_countryPolygonFromFeature(feature) case final polygon?)
              polygon,
      ];
    } catch (_) {
      return const [];
    }
  }

  _DokiCountryPolygon? _countryPolygonFromFeature(
    Map<String, dynamic> feature,
  ) {
    final properties = feature['properties'];
    final geometry = feature['geometry'];
    if (properties is! Map || geometry is! Map) return null;
    final rawCode = properties['ISO_A2'] ??
        properties['iso_a2'] ??
        properties['ISO3166-1-Alpha-2'];
    var code = rawCode?.toString().toUpperCase() ?? '';
    if (code.length != 2 || code == '-9') {
      code = (properties['ISO_A2_EH'] ??
                  properties['iso_a2_eh'] ??
                  properties['ISO3166-1-Alpha-2'])
              ?.toString()
              .toUpperCase() ??
          '';
    }
    if (code.length != 2 || code == '-9' || code == 'AQ') return null;

    final type = geometry['type'];
    final coordinates = geometry['coordinates'];
    final polygons = <dynamic>[];
    if (type == 'Polygon' && coordinates is List) {
      polygons.add(coordinates);
    } else if (type == 'MultiPolygon' && coordinates is List) {
      polygons.addAll(coordinates);
    } else {
      return null;
    }

    final path = Path();
    var hasPoints = false;
    for (final polygon in polygons) {
      if (polygon is! List || polygon.isEmpty) continue;
      final outerRing = polygon.first;
      if (outerRing is! List || outerRing.length < 3) continue;
      double? previousLongitude;
      var started = false;
      for (final coordinate in outerRing) {
        if (coordinate is! List || coordinate.length < 2) continue;
        final longitude = (coordinate[0] as num).toDouble();
        final latitude = (coordinate[1] as num).toDouble();
        final point = _project(longitude, latitude);
        if (previousLongitude != null &&
            (longitude - previousLongitude).abs() > 180) {
          if (started) path.close();
          path.moveTo(point.dx, point.dy);
          started = true;
        } else if (!started) {
          path.moveTo(point.dx, point.dy);
          started = true;
        } else {
          path.lineTo(point.dx, point.dy);
        }
        previousLongitude = longitude;
        hasPoints = true;
      }
      if (started) path.close();
    }
    if (!hasPoints) return null;
    return _DokiCountryPolygon(code: code, path: path);
  }

  Offset _project(double longitude, double latitude) => Offset(
    (longitude + 180) / 360 * _mapWidth,
    (82 - latitude) / 142 * _mapHeight,
  );

  List<_DokiCountrySummary> _summarizeCountries(List<Group> groups) {
    final buckets = <String, _DokiCountryBucket>{};
    for (final group in groups) {
      for (final proxy in group.all) {
        if (GroupTypeExtension.getGroupType(proxy.type) != null) continue;
        if (const {'direct', 'reject', 'reject-drop', 'pass', 'dns'}
            .contains(proxy.type.toLowerCase())) {
          continue;
        }
        final country = detectDokiCountry(proxy.name);
        if (country == null) continue;
        final bucket = buckets.putIfAbsent(
          country.code,
          () => _DokiCountryBucket(country),
        );
        if (!bucket.proxyNames.add(proxy.name)) continue;
        final delay = ref.watch(
          delayProvider(proxyName: proxy.name, testUrl: group.testUrl),
        );
        bucket.entries.add(_DokiCountryProxy(group: group, proxy: proxy));
        if (delay != null && delay > 0) {
          final previous = bucket.bestDelay;
          if (previous == null || delay < previous) bucket.bestDelay = delay;
        }
      }
    }
    final summaries = [
      for (final bucket in buckets.values)
        _DokiCountrySummary(
          country: bucket.country,
          count: bucket.proxyNames.length,
          bestDelay: bucket.bestDelay,
          entries: List.unmodifiable(bucket.entries),
        ),
    ];
    if (summaries.any((summary) => summary.bestDelay != null)) {
      summaries.sort((a, b) {
        final aDelay = a.bestDelay ?? 1 << 30;
        final bDelay = b.bestDelay ?? 1 << 30;
        final byDelay = aDelay.compareTo(bDelay);
        return byDelay == 0
            ? a.country.englishName.compareTo(b.country.englishName)
            : byDelay;
      });
    }
    return summaries;
  }

  void _zoom(double factor, Size viewportSize) {
    final currentScale = _mapController.value.getMaxScaleOnAxis();
    final nextScale = (currentScale * factor).clamp(1.0, 3.2).toDouble();
    final relativeScale = nextScale / currentScale;
    final center = Offset(viewportSize.width / 2, viewportSize.height / 2);
    _mapController.value = _mapController.value.clone()
      ..translate(center.dx, center.dy)
      ..scaleByDouble(relativeScale, relativeScale, 1, 1)
      ..translate(-center.dx, -center.dy);
  }

  void _resetMap() {
    _mapController.value = _mapController.value.clone()..setIdentity();
  }

  void _openCountryServers(_DokiCountrySummary summary) {
    showNestedSheet<void>(
      context,
      detents: const [0.96],
      builder: (_) => _DokiCountryServersSheet(summary: summary),
    );
  }

  void _openMenu() {
    showNestedSheet<void>(
      context,
      builder: (sheetContext) => _DokiQuickMenuSheet(
        onSelect: (pageLabel) {
          Navigator.of(sheetContext).pop();
          ref.read(currentPageLabelProvider.notifier).toPage(pageLabel);
        },
        onShowNetworkStats: () {
          Navigator.of(sheetContext).pop();
          _openNetworkOverview();
        },
      ),
    );
  }

  void _selectCountry(String countryCode) {
    setState(() {
      _selectedCountryCode = countryCode;
      _tab = _DokiMapTab.map;
    });
  }

  void _openNetworkOverview() {
    showNestedSheet<void>(
      context,
      builder: (_) => const DashboardView(),
    );
  }

  void _openProfiles() {
    ref.read(currentPageLabelProvider.notifier).toPage(PageLabel.profiles);
  }

  Widget _buildTitle(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Row(
      children: [
        DokiGlassSurface(
          radius: 24,
          padding: const EdgeInsets.all(4),
          child: IconButton(
            tooltip: context.appLocalizations.dokiMenu,
            onPressed: _openMenu,
            icon: GlyphIcon(AppGlyphs.sidebar(0.0)),
          ),
        ),
        const Spacer(),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: ShapeDecoration(
                color: colorScheme.primary,
                shape: AppShape.all(AppCorner.sm),
              ),
              child: Center(
                child: Text(
                  'D',
                  style: AppTextStyle.headline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onPrimary),
                ),
              ),
            ),
            Text(
              'Doki',
              style: AppTextStyle.title2.of(context, emphasized: true),
            ),
          ],
        ),
        const Spacer(),
        DokiGlassSurface(
          radius: 24,
          padding: const EdgeInsets.all(4),
          child: IconButton(
            tooltip: context.appLocalizations.dokiNetworkStats,
            onPressed: _openNetworkOverview,
            icon: const GlyphIcon(AppGlyphs.dashboard),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final localizations = context.appLocalizations;
    final groups = ref.watch(groupsProvider);
    final profiles = ref.watch(profilesProvider);
    final allSummaries = _summarizeCountries(groups);
    final summaries = allSummaries;
    final selected = _selectedSummary(summaries);
    final totalConfigs = {
      for (final group in groups)
        for (final proxy in group.all)
          if (GroupTypeExtension.getGroupType(proxy.type) == null &&
              !const {'direct', 'reject', 'reject-drop', 'pass', 'dns'}
                  .contains(proxy.type.toLowerCase()))
            proxy.name,
    }.length;
    final isPersian = localizations.localeName == 'fa';

    return Scaffold(
      titleWidget: _buildTitle(context),
      body: AppBarClearance(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsetsDirectional.fromSTEB(
                16,
                context.contentTopPadding - context.appBarInset,
                16,
                8,
              ),
              child: SegmentedControl<_DokiMapTab>(
                segments: [
                  (_DokiMapTab.configs, localizations.dokiConfigs),
                  (_DokiMapTab.countries, localizations.dokiCountries),
                  (_DokiMapTab.map, localizations.dokiMap),
                ],
                value: _tab,
                onChanged: (value) {
                  if (value == _DokiMapTab.configs) {
                    _openProfiles();
                  } else {
                    setState(() => _tab = value);
                  }
                },
              ),
            ),
            Expanded(
              child: switch (_tab) {
                _DokiMapTab.map => _buildMap(
                  context,
                  summaries,
                  selected,
                  totalConfigs: totalConfigs,
                  countryCount: allSummaries.length,
                  profileCount: profiles.length,
                  isPersian: isPersian,
                ),
                _DokiMapTab.countries => _buildCountryList(
                  context,
                  summaries,
                  isPersian: isPersian,
                ),
                _DokiMapTab.configs => const SizedBox.shrink(),
              },
            ),
          ],
        ),
      ),
    );
  }

  _DokiCountrySummary? _selectedSummary(
    List<_DokiCountrySummary> summaries,
  ) {
    final selectedCode = _selectedCountryCode;
    if (selectedCode == null) return null;
    for (final summary in summaries) {
      if (summary.country.code == selectedCode) return summary;
    }
    return null;
  }

  Widget _buildMap(
    BuildContext context,
    List<_DokiCountrySummary> summaries,
    _DokiCountrySummary? selected, {
    required int totalConfigs,
    required int countryCount,
    required int profileCount,
    required bool isPersian,
  }) {
    final colorScheme = context.colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: FutureBuilder<List<_DokiCountryPolygon>>(
                future: _worldMap,
                builder: (context, snapshot) {
                  final polygons = snapshot.data ?? const [];
                  final mapRect = _dokiMapRect(size);
                  final markerLayout = _dokiMarkerLayout(summaries, mapRect);
                  return InteractiveViewer(
                    transformationController: _mapController,
                    minScale: 1,
                    maxScale: 3.2,
                    boundaryMargin: const EdgeInsets.all(72),
                    child: SizedBox(
                      width: size.width,
                      height: size.height,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _DokiWorldMapPainter(
                                polygons: polygons,
                                selectedCountryCode: selected?.country.code,
                                landColor: colorScheme.brightness == Brightness.dark
                                    ? const Color(0xFF24384C)
                                    : const Color(0xFFD8E2EC),
                                borderColor: colorScheme.brightness == Brightness.dark
                                    ? const Color(0xFF0D1C2A)
                                    : const Color(0xFFB7C6D5),
                                selectedColor: colorScheme.primary.withValues(
                                  alpha: 0.32,
                                ),
                              ),
                              child: const SizedBox.expand(),
                            ),
                          ),
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _DokiMarkerConnectorPainter(
                                anchors: markerLayout.anchors,
                                positions: markerLayout.positions,
                                color: colorScheme.primary.withValues(
                                  alpha: 0.46,
                                ),
                              ),
                            ),
                          ),
                          for (final summary in summaries)
                            _buildCountryMarker(
                              context,
                              summary,
                              selectedCode: selected?.country.code,
                              markerPosition:
                                  markerLayout.positions[summary.country.code]!,
                              isPersian: isPersian,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            PositionedDirectional(
              end: 14,
              top: 16,
              child: Column(
                spacing: 8,
                children: [
                  DokiGlassSurface(
                    radius: 18,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: context.appLocalizations.dokiZoomIn,
                          onPressed: () => _zoom(1.25, size),
                          icon: const GlyphIcon(AppGlyphs.add),
                        ),
                        SizedBox(
                          height: 1,
                          child: ColoredBox(
                            color: context.colorScheme.outlineVariant,
                          ),
                        ),
                        IconButton(
                          tooltip: context.appLocalizations.dokiZoomOut,
                          onPressed: () => _zoom(0.8, size),
                          icon: const GlyphIcon(AppGlyphs.remove),
                        ),
                      ],
                    ),
                  ),
                  DokiGlassSurface(
                    radius: 18,
                    child: IconButton(
                      tooltip: context.appLocalizations.dokiResetMap,
                      onPressed: _resetMap,
                      icon: const GlyphIcon(AppGlyphs.locate),
                    ),
                  ),
                ],
              ),
            ),
            PositionedDirectional(
              start: 12,
              end: 12,
              bottom: 12 + context.bottomInset,
              child: selected == null
                  ? _buildEmptyCountryCard(
                      context,
                      totalConfigs: totalConfigs,
                      countryCount: countryCount,
                      profileCount: profileCount,
                    )
                  : _buildSelectedCountryCard(
                      context,
                      selected,
                      isPersian: isPersian,
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCountryMarker(
    BuildContext context,
    _DokiCountrySummary summary, {
    required String? selectedCode,
    required Offset markerPosition,
    required bool isPersian,
  }) {
    final isSelected = summary.country.code == selectedCode;
    final markerSize = isSelected ? 24.0 : 13.0;
    return Positioned(
      left: markerPosition.dx - 17,
      top: markerPosition.dy - 17,
      child: Semantics(
        button: true,
        label: summary.country.displayName(persian: isPersian),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _selectCountry(summary.country.code),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: markerSize,
                height: markerSize,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.colorScheme.primary,
                  border: Border.all(
                    color: context.colorScheme.onPrimary,
                    width: isSelected ? 3 : 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: context.colorScheme.primary.withValues(
                        alpha: isSelected ? 0.48 : 0.28,
                      ),
                      blurRadius: isSelected ? 18 : 10,
                      spreadRadius: isSelected ? 3 : 1,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedCountryCard(
    BuildContext context,
    _DokiCountrySummary summary, {
    required bool isPersian,
  }) {
    final localizations = context.appLocalizations;
    return DokiGlassSurface(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                EmojiText(
                  summary.country.flagEmoji,
                  style: AppTextStyle.title1.of(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    summary.country.displayName(persian: isPersian),
                    style: AppTextStyle.title2.of(context, emphasized: true),
                  ),
                ),
                Chip(label: localizations.dokiSelected),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _DokiMetric(
                    glyph: AppGlyphs.layers,
                    value: summary.count.toString(),
                    label: localizations.dokiConfigCount,
                  ),
                ),
                Container(
                  width: 1,
                  height: 38,
                  color: context.colorScheme.outlineVariant,
                ),
                Expanded(
                  child: _DokiMetric(
                    glyph: AppGlyphs.speed,
                    value: summary.bestDelay == null
                        ? localizations.dokiPingUnavailable
                        : '${summary.bestDelay} ms',
                    label: localizations.dokiBestPing,
                    valueColor: _dokiPingColor(context, summary.bestDelay),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _openCountryServers(summary),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(localizations.dokiViewServers),
                    const GlyphIcon(AppGlyphs.chevronForward, fill: 1),
                  ],
                ),
              ),
            ),
          ],
        ),
    );
  }

  Widget _buildEmptyCountryCard(
    BuildContext context, {
    required int totalConfigs,
    required int countryCount,
    required int profileCount,
  }) {
    final localizations = context.appLocalizations;
    return DokiGlassSurface(
      radius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: _DokiMetric(
                    glyph: AppGlyphs.layers,
                    value: totalConfigs.toString(),
                    label: localizations.dokiConfigCount,
                  ),
                ),
                Expanded(
                  child: _DokiMetric(
                    glyph: AppGlyphs.proxies,
                    value: countryCount.toString(),
                    label: localizations.dokiCountryCount,
                  ),
                ),
                Expanded(
                  child: _DokiMetric(
                    glyph: AppGlyphs.profiles,
                    value: profileCount.toString(),
                    label: localizations.dokiProfileCount,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              countryCount > 0
                  ? localizations.dokiMapSummary
                  : localizations.dokiNoCountriesDetected,
              style: AppTextStyle.headline.of(context, emphasized: true),
              textAlign: TextAlign.center,
            ),
            if (countryCount == 0) ...[
              const SizedBox(height: 6),
              Text(
                localizations.dokiNoCountriesDetectedDescription,
                style: AppTextStyle.footnote.of(context).toLighter,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              TonalButton(
                glyph: AppGlyphs.profiles,
                label: localizations.dokiConfigs,
                onPressed: _openProfiles,
              ),
            ],
          ],
        ),
    );
  }

  Widget _buildCountryList(
    BuildContext context,
    List<_DokiCountrySummary> summaries, {
    required bool isPersian,
  }) {
    final localizations = context.appLocalizations;
    if (summaries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              const GlyphIcon(AppGlyphs.proxies, size: 36),
              Text(
                localizations.dokiNoCountriesDetected,
                style: AppTextStyle.headline.of(context, emphasized: true),
                textAlign: TextAlign.center,
              ),
              Text(
                localizations.dokiNoCountriesDetectedDescription,
                style: AppTextStyle.footnote.of(context).toLighter,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }
    return ListView.separated(
      padding: EdgeInsetsDirectional.fromSTEB(
        16,
        8,
        16,
        24 + context.bottomInset,
      ),
      itemCount: summaries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final summary = summaries[index];
        return DokiGlassSurface(
          radius: 18,
          onTap: () {
            _selectCountry(summary.country.code);
            _openCountryServers(summary);
          },
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: ListItem(
            leading: EmojiText(
              summary.country.flagEmoji,
              style: AppTextStyle.title2.of(context),
            ),
            title: Text(
              summary.country.displayName(persian: isPersian),
              style: AppTextStyle.headline.of(context),
            ),
            subtitle: Text(
              '${summary.count} ${localizations.dokiConfigCount}',
              style: AppTextStyle.footnote.of(context).toLighter,
            ),
            trailing: Text(
              summary.bestDelay == null
                  ? localizations.dokiPingUnavailable
                  : '${summary.bestDelay} ms',
              style: AppTextStyle.subheadline
                  .of(context, emphasized: true)
                  .copyWith(
                    color: _dokiPingColor(context, summary.bestDelay),
                  ),
            ),
          ),
        );
      },
    );
  }
}

class _DokiQuickMenuSheet extends StatelessWidget {
  const _DokiQuickMenuSheet({
    required this.onSelect,
    required this.onShowNetworkStats,
  });

  final ValueChanged<PageLabel> onSelect;
  final VoidCallback onShowNetworkStats;

  @override
  Widget build(BuildContext context) {
    final localizations = context.appLocalizations;
    return Scaffold(
      title: localizations.dokiMenu,
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          16,
          context.appBarInset + 8,
          16,
          24 + context.bottomInset,
        ),
        children: [
          for (final item in <({Glyph glyph, String label, VoidCallback onTap})>[
            (
              glyph: AppGlyphs.settings,
              label: localizations.dokiSettings,
              onTap: () => onSelect(PageLabel.tools),
            ),
            (
              glyph: AppGlyphs.nodeGroup,
              label: localizations.dokiRouting,
              onTap: () => onSelect(PageLabel.proxies),
            ),
            (
              glyph: AppGlyphs.profiles,
              label: localizations.profiles,
              onTap: () => onSelect(PageLabel.profiles),
            ),
            (
              glyph: AppGlyphs.dashboard,
              label: localizations.dokiNetworkStats,
              onTap: onShowNetworkStats,
            ),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: DokiGlassSurface(
                radius: 16,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ListItem(
                  leading: GlyphIcon(item.glyph),
                  title: Text(item.label),
                  onTap: item.onTap,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DokiMetric extends StatelessWidget {
  const _DokiMetric({
    required this.glyph,
    required this.value,
    required this.label,
    this.valueColor,
  });

  final Glyph glyph;
  final String value;
  final String label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        GlyphIcon(glyph, color: context.colorScheme.primary),
        Text(
          value,
          style: AppTextStyle.title2
              .of(context, emphasized: true)
              .copyWith(color: valueColor),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(
          label,
          style: AppTextStyle.footnote.of(context).toLighter,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}

class _DokiCountryServersSheet extends ConsumerWidget {
  const _DokiCountryServersSheet({required this.summary});

  final _DokiCountrySummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final localizations = context.appLocalizations;
    final isPersian = localizations.localeName == 'fa';
    final resolved = [
      for (final entry in summary.entries)
        _DokiResolvedProxy(
          entry: entry,
          delay: ref.watch(
            delayProvider(
              proxyName: entry.proxy.name,
              testUrl: entry.group.testUrl,
            ),
          ),
        ),
    ];
    final selectable = resolved
        .where(
          (entry) =>
              entry.entry.group.type == GroupType.Selector ||
              entry.entry.group.type.isComputedSelected,
        )
        .toList();
    selectable.sort((a, b) {
      final aDelay = a.delay ?? 1 << 30;
      final bDelay = b.delay ?? 1 << 30;
      return aDelay.compareTo(bDelay);
    });
    final firstSelectable = selectable.isEmpty ? null : selectable.first;
    final measured = selectable
        .where((entry) => entry.delay != null && entry.delay! > 0)
        .toList();
    // A server must remain connectable before its first latency probe.
    final best = measured.isEmpty ? firstSelectable : measured.first;

    return Scaffold(
      title: summary.country.displayName(persian: isPersian),
      body: ListView(
        padding: EdgeInsetsDirectional.fromSTEB(
          16,
          8,
          16,
          24 + context.bottomInset,
        ),
        children: [
          DokiGlassSurface(
            radius: 24,
            padding: const EdgeInsets.all(16),
            child: Column(
                spacing: 14,
                children: [
                  Row(
                    children: [
                      EmojiText(
                        summary.country.flagEmoji,
                        style: AppTextStyle.title1.of(context),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          summary.country.displayName(persian: isPersian),
                          style: AppTextStyle.title2.of(
                            context,
                            emphasized: true,
                          ),
                        ),
                      ),
                      Chip(label: localizations.dokiAvailable),
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: _DokiMetric(
                          glyph: AppGlyphs.layers,
                          value: summary.count.toString(),
                          label: localizations.dokiConfigCount,
                        ),
                      ),
                      Expanded(
                        child: _DokiMetric(
                          glyph: AppGlyphs.speed,
                          value: summary.bestDelay == null
                              ? localizations.dokiPingUnavailable
                              : '${summary.bestDelay} ms',
                          label: localizations.dokiBestPing,
                          valueColor: _dokiPingColor(context, summary.bestDelay),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: best == null
                          ? null
                          : () async {
                              await ref
                                  .read(proxiesActionProvider.notifier)
                                  .changeProxy(
                                    groupName: best.entry.group.name,
                                    proxyName: best.entry.proxy.name,
                                  );
                              if (!context.mounted) return;
                              final selectedProxy = ref.read(
                                proxyNameProvider(best.entry.group.name),
                              );
                              if (selectedProxy != best.entry.proxy.name) {
                                return;
                              }
                              if (!ref.read(isStartProvider)) {
                                ref
                                    .read(commonActionProvider.notifier)
                                    .toggleRunning();
                              }
                              if (context.mounted) {
                                Navigator.of(context).pop();
                              }
                            },
                      child: Text(localizations.dokiConnectBestServer),
                    ),
                  ),
                ],
              ),
          ),
          const SizedBox(height: 14),
          TonalButton(
            glyph: AppGlyphs.speed,
            label: localizations.dokiTestPings,
            onPressed: () => _testCountryPings(ref),
          ),
          const SizedBox(height: 18),
          Text(
            localizations.dokiServers,
            style: AppTextStyle.title2.of(context, emphasized: true),
          ),
          const SizedBox(height: 8),
          if (resolved.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                localizations.dokiNoServers,
                style: AppTextStyle.body.of(context).toLighter,
                textAlign: TextAlign.center,
              ),
            ),
          for (final resolvedProxy in resolved)
            _DokiServerRow(
              resolved: resolvedProxy,
              onPressed: () {
                final group = resolvedProxy.entry.group;
                if (group.type == GroupType.Selector ||
                    group.type.isComputedSelected) {
                  _selectProxy(ref, resolvedProxy.entry);
                  Navigator.of(context).pop();
                }
              },
            ),
        ],
      ),
    );
  }

  Future<void> _testCountryPings(WidgetRef ref) async {
    final byTestUrl = <String?, List<Proxy>>{};
    for (final entry in summary.entries) {
      byTestUrl.putIfAbsent(entry.group.testUrl, () => []).add(entry.proxy);
    }
    final action = ref.read(proxiesActionProvider.notifier);
    for (final batch in byTestUrl.entries) {
      await action.delayTest(batch.value, batch.key);
    }
  }

  void _selectProxy(WidgetRef ref, _DokiCountryProxy entry) {
    selectGroupProxy(
      ref,
      groupName: entry.group.name,
      groupType: entry.group.type,
      proxyName: entry.proxy.name,
    );
  }
}

class _DokiServerRow extends ConsumerWidget {
  const _DokiServerRow({required this.resolved, required this.onPressed});

  final _DokiResolvedProxy resolved;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = resolved.entry.group;
    final proxy = resolved.entry.proxy;
    final selectable = group.type == GroupType.Selector ||
        group.type.isComputedSelected;
    final selected = ref.watch(selectedProxyNameProvider(group.name)) ==
        proxy.name;
    final delay = resolved.delay;
    final localizations = context.appLocalizations;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: DokiGlassSurface(
        radius: 18,
        selected: selected,
        onTap: selectable ? onPressed : null,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: ListItem(
          leading: GlyphIcon(
            AppGlyphs.connections,
            color: selected
                ? context.colorScheme.primary
                : context.colorScheme.onSurfaceVariant,
          ),
          title: EmojiText(
            proxy.name,
            style: AppTextStyle.headline.of(context),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(
            '${localizations.dokiProtocol}: ${proxy.type.toUpperCase()}',
            style: AppTextStyle.footnote.of(context).toLighter,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            delay == null || delay <= 0
                ? localizations.dokiPingUnavailable
                : '$delay ms',
            style: AppTextStyle.subheadline
                .of(context, emphasized: true)
                .copyWith(
                  color: _dokiPingColor(context, delay),
                ),
          ),
      ),
      ),
    );
  }
}


class _DokiMarkerConnectorPainter extends CustomPainter {
  const _DokiMarkerConnectorPainter({
    required this.anchors,
    required this.positions,
    required this.color,
  });

  final Map<String, Offset> anchors;
  final Map<String, Offset> positions;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    for (final entry in positions.entries) {
      final anchor = anchors[entry.key];
      if (anchor == null || (anchor - entry.value).distance < 4) continue;
      canvas.drawLine(anchor, entry.value, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _DokiMarkerConnectorPainter oldDelegate) =>
      !identical(anchors, oldDelegate.anchors) ||
      !identical(positions, oldDelegate.positions) ||
      color != oldDelegate.color;
}

class _DokiCountryBucket {
  _DokiCountryBucket(this.country);

  final DokiCountry country;
  final Set<String> proxyNames = {};
  final List<_DokiCountryProxy> entries = [];
  int? bestDelay;
}

class _DokiCountrySummary {
  const _DokiCountrySummary({
    required this.country,
    required this.count,
    required this.bestDelay,
    required this.entries,
  });

  final DokiCountry country;
  final int count;
  final int? bestDelay;
  final List<_DokiCountryProxy> entries;
}

class _DokiCountryProxy {
  const _DokiCountryProxy({required this.group, required this.proxy});

  final Group group;
  final Proxy proxy;
}

class _DokiResolvedProxy {
  const _DokiResolvedProxy({required this.entry, required this.delay});

  final _DokiCountryProxy entry;
  final int? delay;
}

class _DokiCountryPolygon {
  const _DokiCountryPolygon({required this.code, required this.path});

  final String code;
  final Path path;
}

enum _DokiMapTab { map, countries, configs }

class _DokiWorldMapPainter extends CustomPainter {
  const _DokiWorldMapPainter({
    required this.polygons,
    required this.selectedCountryCode,
    required this.landColor,
    required this.borderColor,
    required this.selectedColor,
  });

  final List<_DokiCountryPolygon> polygons;
  final String? selectedCountryCode;
  final Color landColor;
  final Color borderColor;
  final Color selectedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final mapRect = _dokiMapRect(size);
    if (mapRect.isEmpty) return;
    final scale = mapRect.width / _mapWidth;
    canvas.save();
    canvas.translate(mapRect.left, mapRect.top);
    canvas.scale(scale, scale);
    canvas.clipRect(const Rect.fromLTWH(0, 0, _mapWidth, _mapHeight));
    if (polygons.isEmpty) {
      _paintFallbackContinents(canvas);
    } else {
      final landPaint = Paint()..style = PaintingStyle.fill;
      final borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..strokeJoin = StrokeJoin.round
        ..color = borderColor;
      for (final polygon in polygons) {
        landPaint.color = polygon.code == selectedCountryCode
            ? selectedColor
            : landColor;
        canvas.drawPath(polygon.path, landPaint);
        canvas.drawPath(polygon.path, borderPaint);
      }
    }
    canvas.restore();
  }

  void _paintFallbackContinents(Canvas canvas) {
    const continents = <List<Offset>>[
      [
        Offset(54, 130), Offset(78, 99), Offset(117, 75), Offset(163, 68),
        Offset(203, 87), Offset(235, 116), Offset(248, 145), Offset(229, 169),
        Offset(218, 196), Offset(194, 215), Offset(177, 245), Offset(158, 228),
        Offset(140, 202), Offset(117, 188), Offset(103, 166), Offset(80, 157),
      ],
      [
        Offset(270, 73), Offset(301, 60), Offset(335, 76), Offset(333, 105),
        Offset(312, 127), Offset(286, 119),
      ],
      [
        Offset(237, 237), Offset(263, 247), Offset(286, 272), Offset(293, 300),
        Offset(280, 332), Offset(267, 363), Offset(254, 398), Offset(238, 431),
        Offset(224, 407), Offset(218, 378), Offset(206, 347), Offset(205, 316),
        Offset(215, 284),
      ],
      [
        Offset(405, 116), Offset(430, 94), Offset(463, 88), Offset(488, 103),
        Offset(515, 91), Offset(545, 83), Offset(575, 92), Offset(605, 83),
        Offset(640, 92), Offset(672, 95), Offset(705, 105), Offset(738, 112),
        Offset(770, 126), Offset(800, 142), Offset(815, 163), Offset(790, 180),
        Offset(764, 171), Offset(743, 188), Offset(714, 181), Offset(693, 198),
        Offset(666, 194), Offset(644, 206), Offset(618, 190), Offset(596, 183),
        Offset(575, 200), Offset(550, 210), Offset(526, 190), Offset(503, 182),
        Offset(481, 190), Offset(459, 174), Offset(438, 160), Offset(419, 145),
      ],
      [
        Offset(448, 205), Offset(478, 194), Offset(506, 210), Offset(520, 238),
        Offset(508, 269), Offset(496, 302), Offset(478, 338), Offset(459, 353),
        Offset(444, 325), Offset(433, 294), Offset(430, 265), Offset(436, 235),
      ],
      [
        Offset(757, 205), Offset(780, 208), Offset(801, 222), Offset(823, 226),
        Offset(845, 245), Offset(835, 260), Offset(814, 252), Offset(796, 237),
        Offset(775, 231),
      ],
      [
        Offset(815, 325), Offset(852, 312), Offset(891, 327), Offset(913, 352),
        Offset(900, 382), Offset(870, 397), Offset(838, 383), Offset(818, 355),
      ],
    ];
    final fill = Paint()
      ..color = landColor
      ..style = PaintingStyle.fill;
    final border = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    for (final points in continents) {
      final path = Path()..moveTo(points.first.dx, points.first.dy);
      for (final point in points.skip(1)) {
        path.lineTo(point.dx, point.dy);
      }
      path.close();
      canvas.drawPath(path, fill);
      canvas.drawPath(path, border);
    }
  }

  @override
  bool shouldRepaint(covariant _DokiWorldMapPainter oldDelegate) =>
      !identical(polygons, oldDelegate.polygons) ||
      selectedCountryCode != oldDelegate.selectedCountryCode ||
      landColor != oldDelegate.landColor ||
      borderColor != oldDelegate.borderColor ||
      selectedColor != oldDelegate.selectedColor;
}
