import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'meeting_hours_stats.dart';
import 'meetings_prefs.dart';
import 'pair_sync.dart';

const List<String> _monthShort = <String>[
  '',
  'gen',
  'feb',
  'mar',
  'apr',
  'mag',
  'giu',
  'lug',
  'ago',
  'set',
  'ott',
  'nov',
  'dic',
];

String _monthLabel(String yyyymm) {
  final List<String> p = yyyymm.split('-');
  final int mi = int.parse(p[1]);
  return '${_monthShort[mi]}\n${p[0]}';
}

class _HoursPerMonthBarChart extends StatelessWidget {
  const _HoursPerMonthBarChart({
    required this.entries,
    required this.barColor,
    required this.labelColor,
  });

  final List<(String key, double hours)> entries;
  final Color barColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    final double maxH =
        entries.map((e) => e.$2).reduce(math.max);
    final double maxY = math.max(maxH * 1.15, 1);
    final int n = entries.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(
          height: 200,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxY,
              minY: 0,
              barTouchData: BarTouchData(
                enabled: true,
                touchTooltipData: BarTouchTooltipData(
                  getTooltipColor: (BarChartGroupData g) => Colors.black87,
                  getTooltipItem:
                      (BarChartGroupData g, int gi, BarChartRodData rod, int ri) {
                    if (gi < 0 || gi >= entries.length) {
                      return null;
                    }
                    final double h = entries[gi].$2;
                    return BarTooltipItem(
                      '${h.toStringAsFixed(1)} h',
                      const TextStyle(color: Colors.white, fontSize: 12),
                    );
                  },
                ),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                bottomTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 36,
                    interval: maxY <= 4 ? 1 : null,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      if (value < 0 || value > maxY + 0.01) {
                        return const SizedBox();
                      }
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          value == value.roundToDouble()
                              ? '${value.toInt()}'
                              : '',
                          style: TextStyle(fontSize: 10, color: labelColor),
                        ),
                      );
                    },
                  ),
                ),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                horizontalInterval: maxY <= 4 ? 1 : null,
                getDrawingHorizontalLine: (double v) => FlLine(
                  color: labelColor.withValues(alpha: 0.15),
                  strokeWidth: 1,
                ),
              ),
              borderData: FlBorderData(show: false),
              barGroups: List<BarChartGroupData>.generate(
                n,
                (int i) => BarChartGroupData(
                  x: i,
                  barRods: <BarChartRodData>[
                    BarChartRodData(
                      toY: entries[i].$2,
                      color: barColor,
                      width: n > 14 ? 10 : 16,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(left: 32, top: 4),
          child: Row(
            children: List<Widget>.generate(
              n,
              (int i) => Expanded(
                child: Text(
                  _monthLabel(entries[i].$1),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    fontSize: 9,
                    color: labelColor,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  bool _loading = true;
  List<(String key, double hours)> _chartEntries =
      <(String, double)>[];

  @override
  void initState() {
    super.initState();
    _load();
    PairSync.instance.addListener(_onPairSync);
  }

  void _onPairSync() {
    _load();
  }

  @override
  void dispose() {
    PairSync.instance.removeListener(_onPairSync);
    super.dispose();
  }

  Future<void> _load() async {
    final ({DateTime? from, DateTime? to}) r = await loadMeetingWindow();
    final DateTime now = DateTime.now();
    final List<({DateTime from, DateTime to})> intervals =
        intervalsForChart(<({DateTime from, DateTime to})>[], r.from, r.to, now);
    final Map<String, double> perMonth = hoursPerMonth(intervals);
    final List<(String, double)> filled =
        chartTwelveMonthBars(perMonth, now, r.from);
    if (!mounted) {
      return;
    }
    setState(() {
      _chartEntries = filled;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: <Widget>[
        _HoursPerMonthBarChart(
          entries: _chartEntries,
          barColor: scheme.primary,
          labelColor: scheme.onSurface.withValues(alpha: 0.7),
        ),
      ],
    );
  }
}
