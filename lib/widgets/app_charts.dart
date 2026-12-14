import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Shared, theme-aware chart widgets built on fl_chart.
///
/// Only stable fl_chart APIs are used so these keep compiling across
/// fl_chart versions. No business logic lives here: every widget just
/// takes already-computed numbers.

String compactNumber(num v) {
  final a = v.abs();
  final sign = v < 0 ? '-' : '';
  if (a >= 1000000) return '$sign${(a / 1000000).toStringAsFixed(a >= 10000000 ? 0 : 1)}M';
  if (a >= 1000) return '$sign${(a / 1000).toStringAsFixed(a >= 10000 ? 0 : 1)}k';
  return '$sign${a.toStringAsFixed(a == a.roundToDouble() ? 0 : 1)}';
}

/// A data series for bar / line charts.
class ChartSeries {
  final String name;
  final List<double> values;
  final Color? color;
  const ChartSeries(this.name, this.values, {this.color});
}

/// Card shell with a Jakarta title, optional subtitle/legend and a chart.
class ChartCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  final double height;
  final List<LegendItem> legend;
  final EdgeInsetsGeometry margin;

  const ChartCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.height = 200,
    this.legend = const [],
    this.margin = const EdgeInsets.symmetric(vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: margin,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTheme.heading(fontSize: 15, fontWeight: FontWeight.w700, color: scheme.onSurface)),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle!, style: AppTheme.body(fontSize: 12, color: scheme.onSurfaceVariant)),
            ),
          if (legend.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 12, runSpacing: 4, children: legend.map((l) => l).toList()),
          ],
          const SizedBox(height: 10),
          SizedBox(height: height, child: child),
        ],
      ),
    );
  }
}

class LegendItem extends StatelessWidget {
  final String label;
  final Color color;
  final bool isLine;
  const LegendItem(this.label, this.color, {super.key, this.isLine = false});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: isLine ? 14 : 10,
          height: isLine ? 3 : 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(isLine ? 2 : 3),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppTheme.body(fontSize: 11.5, color: scheme.onSurfaceVariant)),
      ],
    );
  }
}

/// Theme-aware tooltips. fl_chart's default paints series-coloured text on a
/// slate box, which is unreadable in light mode.
class AppTooltip {
  AppTooltip._();

  static final NumberFormat _fmt = NumberFormat('#,##0.##');

  static TextStyle _style(ColorScheme s, {bool bold = false}) => AppTheme.body(
        fontSize: 12,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
        color: s.onSurface,
      );

  /// One card per bar group: the x label, then every series with its value.
  static BarTouchData bar(
    BuildContext context,
    List<String> labels,
    List<ChartSeries> series,
    List<Color> colors,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return BarTouchData(
      touchTooltipData: BarTouchTooltipData(
        getTooltipColor: (_) => scheme.surfaceContainerHighest,
        tooltipBorder: BorderSide(color: scheme.outline),
        tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        maxContentWidth: 200,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItem: (group, groupIndex, rod, rodIndex) {
          final i = group.x;
          return BarTooltipItem(
            labels[i],
            _style(scheme, bold: true),
            textAlign: TextAlign.left,
            children: [
              for (var s = 0; s < series.length; s++)
                if (i < series[s].values.length) ...[
                  TextSpan(text: '\n● ', style: _style(scheme).copyWith(color: colors[s])),
                  TextSpan(
                    text: '${series[s].name}: ${_fmt.format(series[s].values[i])}',
                    style: _style(scheme),
                  ),
                ],
            ],
          );
        },
      ),
    );
  }

  static LineTouchData line(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LineTouchData(
      touchTooltipData: LineTouchTooltipData(
        getTooltipColor: (_) => scheme.surfaceContainerHighest,
        tooltipBorder: BorderSide(color: scheme.outline),
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipItems: (spots) => [
          for (final spot in spots) LineTooltipItem(_fmt.format(spot.y), _style(scheme, bold: true)),
        ],
      ),
    );
  }
}

class _Axis {
  static Widget bottom(BuildContext context, List<String> labels, double value) {
    final i = value.round();
    if ((value - i).abs() > 0.01 || i < 0 || i >= labels.length) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        labels[i],
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.visible,
        style: AppTheme.body(fontSize: labels.length > 10 ? 9 : 10, color: scheme.onSurfaceVariant),
      ),
    );
  }

  static Widget left(BuildContext context, double value) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Text(
        compactNumber(value),
        textAlign: TextAlign.right,
        style: AppTheme.body(fontSize: 10, color: scheme.onSurfaceVariant),
      ),
    );
  }

  static FlGridData grid(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FlGridData(
      show: true,
      drawVerticalLine: false,
      getDrawingHorizontalLine: (_) => FlLine(
        color: scheme.outlineVariant.withValues(alpha: 0.7),
        strokeWidth: 1,
      ),
    );
  }

  /// Round a max value up to a "nice" ceiling so grid lines look tidy.
  static double niceMax(double v) {
    if (v <= 0) return 1;
    var step = 1.0;
    while (v / step > 10) {
      step *= 10;
    }
    final n = (v / step);
    final nice = n <= 1 ? 1 : n <= 2 ? 2 : n <= 5 ? 5 : 10;
    return nice * step;
  }
}

/// Grouped bar chart. Supports negative values.
class AppBarChart extends StatelessWidget {
  final List<String> labels;
  final List<ChartSeries> series;
  final double barWidth;

  const AppBarChart({super.key, required this.labels, required this.series, this.barWidth = 10});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppTheme.chartPalette(scheme);
    final all = series.expand((s) => s.values).toList();
    if (all.isEmpty || labels.isEmpty) return const _EmptyChart();
    final maxV = all.reduce((a, b) => a > b ? a : b);
    final minV = all.reduce((a, b) => a < b ? a : b);
    final top = _Axis.niceMax(maxV <= 0 ? 1 : maxV);
    final bottom = minV < 0 ? -_Axis.niceMax(-minV) : 0.0;

    final groups = <BarChartGroupData>[];
    for (var i = 0; i < labels.length; i++) {
      groups.add(BarChartGroupData(
        x: i,
        barsSpace: 3,
        barRods: [
          for (var s = 0; s < series.length; s++)
            BarChartRodData(
              toY: i < series[s].values.length ? series[s].values[i] : 0,
              color: series[s].color ?? palette[s % palette.length],
              width: barWidth,
              borderRadius: BorderRadius.circular(4),
            ),
        ],
      ));
    }

    return BarChart(BarChartData(
      maxY: top,
      minY: bottom,
      alignment: BarChartAlignment.spaceAround,
      gridData: _Axis.grid(context),
      borderData: FlBorderData(show: false),
      barTouchData: AppTooltip.bar(context, labels, series, [
        for (var s = 0; s < series.length; s++) series[s].color ?? palette[s % palette.length],
      ]),
      barGroups: groups,
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            getTitlesWidget: (v, m) => _Axis.left(context, v),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            getTitlesWidget: (v, m) => _Axis.bottom(context, labels, v),
          ),
        ),
      ),
    ));
  }
}

/// Multi-series line chart.
class AppLineChart extends StatelessWidget {
  final List<String> labels;
  final List<ChartSeries> series;
  final bool filled;

  const AppLineChart({super.key, required this.labels, required this.series, this.filled = true});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppTheme.chartPalette(scheme);
    final all = series.expand((s) => s.values).toList();
    if (all.isEmpty || labels.isEmpty) return const _EmptyChart();
    final maxV = all.reduce((a, b) => a > b ? a : b);
    final minV = all.reduce((a, b) => a < b ? a : b);
    final top = _Axis.niceMax(maxV <= 0 ? 1 : maxV);
    final bottom = minV < 0 ? -_Axis.niceMax(-minV) : 0.0;

    return LineChart(LineChartData(
      minX: 0,
      maxX: (labels.length - 1).toDouble().clamp(1, double.infinity),
      minY: bottom,
      maxY: top,
      gridData: _Axis.grid(context),
      borderData: FlBorderData(show: false),
      lineTouchData: AppTooltip.line(context),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            getTitlesWidget: (v, m) => _Axis.left(context, v),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 26,
            interval: 1,
            getTitlesWidget: (v, m) => _Axis.bottom(context, labels, v),
          ),
        ),
      ),
      lineBarsData: [
        for (var s = 0; s < series.length; s++)
          LineChartBarData(
            spots: [
              for (var i = 0; i < series[s].values.length; i++) FlSpot(i.toDouble(), series[s].values[i]),
            ],
            isCurved: true,
            curveSmoothness: 0.25,
            preventCurveOverShooting: true,
            barWidth: 2.5,
            color: series[s].color ?? palette[s % palette.length],
            dotData: FlDotData(show: labels.length <= 14),
            belowBarData: BarAreaData(
              show: filled && series.length == 1,
              color: (series[s].color ?? palette[s % palette.length]).withValues(alpha: 0.12),
            ),
          ),
      ],
    ));
  }
}

/// Bars + a line over the same x axis (e.g. gross as bars, target as line).
class AppComboChart extends StatelessWidget {
  final List<String> labels;
  final ChartSeries bars;
  final ChartSeries line;
  /// Optional second bar series (drawn beside the first).
  final ChartSeries? bars2;
  /// Fuller x labels for the tooltip when the axis ones are abbreviated.
  final List<String>? tooltipLabels;

  const AppComboChart({
    super.key,
    required this.labels,
    required this.bars,
    required this.line,
    this.bars2,
    this.tooltipLabels,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppTheme.chartPalette(scheme);
    final n = labels.length;
    if (n == 0) return const _EmptyChart();

    final all = [
      ...bars.values,
      ...line.values,
      if (bars2 != null) ...bars2!.values,
    ];
    if (all.isEmpty) return const _EmptyChart();
    final maxV = all.reduce((a, b) => a > b ? a : b);
    final minV = all.reduce((a, b) => a < b ? a : b);
    final top = _Axis.niceMax(maxV <= 0 ? 1 : maxV);
    final bottom = minV < 0 ? -_Axis.niceMax(-minV) : 0.0;

    final barColor = bars.color ?? palette[0];
    final bar2Color = bars2?.color ?? palette[2];
    final lineColor = line.color ?? palette[1];

    FlTitlesData titles({required bool visible}) => FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 36,
              getTitlesWidget: (v, m) => visible ? _Axis.left(context, v) : const SizedBox.shrink(),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: 1,
              getTitlesWidget: (v, m) =>
                  visible ? _Axis.bottom(context, labels, v) : const SizedBox.shrink(),
            ),
          ),
        );

    final barChart = BarChart(BarChartData(
      maxY: top,
      minY: bottom,
      alignment: BarChartAlignment.spaceAround,
      gridData: _Axis.grid(context),
      borderData: FlBorderData(show: false),
      titlesData: titles(visible: true),
      barTouchData: AppTooltip.bar(
        context,
        tooltipLabels ?? labels,
        [bars, if (bars2 != null) bars2!, line],
        [barColor, if (bars2 != null) bar2Color, lineColor],
      ),
      barGroups: [
        for (var i = 0; i < n; i++)
          BarChartGroupData(
            x: i,
            barsSpace: 2,
            barRods: [
              BarChartRodData(
                toY: i < bars.values.length ? bars.values[i] : 0,
                color: barColor,
                width: bars2 == null ? 14 : 8,
                borderRadius: BorderRadius.circular(4),
              ),
              if (bars2 != null)
                BarChartRodData(
                  toY: i < bars2!.values.length ? bars2!.values[i] : 0,
                  color: bar2Color,
                  width: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
            ],
          ),
      ],
    ));

    // Line overlay shares the exact same plot rectangle: same reserved
    // axis sizes and x range centred on each bar group.
    final lineChart = LineChart(LineChartData(
      minX: -0.5,
      maxX: n - 0.5,
      minY: bottom,
      maxY: top,
      gridData: const FlGridData(show: false),
      borderData: FlBorderData(show: false),
      titlesData: titles(visible: false),
      lineTouchData: const LineTouchData(enabled: false),
      lineBarsData: [
        LineChartBarData(
          spots: [
            for (var i = 0; i < line.values.length; i++) FlSpot(i.toDouble(), line.values[i]),
          ],
          isCurved: true,
          curveSmoothness: 0.2,
          preventCurveOverShooting: true,
          barWidth: 2.5,
          color: lineColor,
          dotData: const FlDotData(show: true),
        ),
      ],
    ));

    return Stack(
      children: [
        Positioned.fill(child: barChart),
        Positioned.fill(child: IgnorePointer(child: lineChart)),
      ],
    );
  }
}

/// Pie / donut chart with a legend underneath (or beside on wide space).
class AppPieChart extends StatelessWidget {
  final Map<String, double> data;
  final Map<String, Color>? colors;
  final String? centerTitle;
  final String? centerValue;
  final String Function(double)? valueFormatter;
  final double size;

  const AppPieChart({
    super.key,
    required this.data,
    this.colors,
    this.centerTitle,
    this.centerValue,
    this.valueFormatter,
    this.size = 170,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppTheme.chartPalette(scheme);
    final entries = data.entries.where((e) => e.value > 0).toList();
    final total = entries.fold<double>(0, (s, e) => s + e.value);
    final fmt = valueFormatter ?? (v) => compactNumber(v);

    if (entries.isEmpty || total <= 0) {
      return SizedBox(height: size, child: const _EmptyChart());
    }

    Color colorFor(int i, String key) => colors?[key] ?? palette[i % palette.length];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(PieChartData(
                sectionsSpace: 2,
                centerSpaceRadius: size * 0.30,
                sections: [
                  for (var i = 0; i < entries.length; i++)
                    PieChartSectionData(
                      value: entries[i].value,
                      color: colorFor(i, entries[i].key),
                      radius: size * 0.17,
                      showTitle: false,
                    ),
                ],
              )),
              if (centerValue != null)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(centerValue!, style: AppTheme.number(fontSize: 18, color: scheme.onSurface)),
                    if (centerTitle != null)
                      Text(centerTitle!, style: AppTheme.body(fontSize: 11, color: scheme.onSurfaceVariant)),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < entries.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: colorFor(i, entries[i].key),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          entries[i].key,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.body(fontSize: 12.5, color: scheme.onSurface),
                        ),
                      ),
                      Text(
                        '${fmt(entries[i].value)}  ·  ${(entries[i].value / total * 100).toStringAsFixed(0)}%',
                        style: AppTheme.heading(fontSize: 12, fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tiny axis-less trend line for dashboard tiles.
class MiniSparkline extends StatelessWidget {
  final List<double> values;
  final Color? color;
  final double height;

  const MiniSparkline({super.key, required this.values, this.color, this.height = 34});

  @override
  Widget build(BuildContext context) {
    if (values.length < 2) return SizedBox(height: height);
    final c = color ?? Theme.of(context).colorScheme.primary;
    final maxV = values.reduce((a, b) => a > b ? a : b);
    final minV = values.reduce((a, b) => a < b ? a : b);
    final pad = (maxV - minV).abs() * 0.15 + 0.001;
    return SizedBox(
      height: height,
      child: LineChart(LineChartData(
        minY: minV - pad,
        maxY: maxV + pad,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i])],
            isCurved: true,
            preventCurveOverShooting: true,
            barWidth: 2,
            color: c,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: c.withValues(alpha: 0.14)),
          ),
        ],
      )),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Text('Not enough data to chart yet',
          style: AppTheme.body(fontSize: 12.5, color: scheme.onSurfaceVariant)),
    );
  }
}
