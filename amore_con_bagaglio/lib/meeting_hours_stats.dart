Map<String, double> hoursPerMonth(
  List<({DateTime from, DateTime to})> intervals,
) {
  final Map<String, double> map = <String, double>{};
  for (final ({DateTime from, DateTime to}) i in intervals) {
    DateTime start = i.from;
    final DateTime end = i.to;
    if (!end.isAfter(start)) {
      continue;
    }
    while (start.isBefore(end)) {
      final int y = start.year;
      final int m = start.month;
      final DateTime nextBoundary = DateTime(y, m + 1, 1);
      final DateTime chunkEnd =
          nextBoundary.isBefore(end) ? nextBoundary : end;
      final double hours =
          chunkEnd.difference(start).inMicroseconds / 3600000000.0;
      final String key = '$y-${m.toString().padLeft(2, '0')}';
      map[key] = (map[key] ?? 0) + hours;
      start = chunkEnd;
    }
  }
  return map;
}

List<(String key, double hours)> twelveLastMonthsZero(DateTime now) {
  final List<(String, double)> out = <(String, double)>[];
  for (int i = 11; i >= 0; i--) {
    final DateTime d = DateTime(now.year, now.month - i, 1);
    final String key = '${d.year}-${d.month.toString().padLeft(2, '0')}';
    out.add((key, 0.0));
  }
  return out;
}

List<(String key, double hours)> chartTwelveMonthBars(
  Map<String, double> perMonth,
  DateTime now,
  DateTime? meetingFrom,
) {
  DateTime? startAnchor;
  if (meetingFrom != null) {
    startAnchor = DateTime(meetingFrom.year, meetingFrom.month, 1);
  } else if (perMonth.isNotEmpty) {
    final List<String> keys = perMonth.keys.toList()..sort();
    final List<String> p = keys.first.split('-');
    startAnchor = DateTime(int.parse(p[0]), int.parse(p[1]), 1);
  }
  if (startAnchor != null) {
    final List<(String, double)> out = <(String, double)>[];
    int y = startAnchor.year;
    int m = startAnchor.month;
    for (int i = 0; i < 12; i++) {
      final String key = '$y-${m.toString().padLeft(2, '0')}';
      out.add((key, perMonth[key] ?? 0.0));
      if (m == 12) {
        y++;
        m = 1;
      } else {
        m++;
      }
    }
    return out;
  }
  return twelveLastMonthsZero(now);
}

List<({DateTime from, DateTime to})> intervalsForChart(
  List<({DateTime from, DateTime to})> history,
  DateTime? curFrom,
  DateTime? curTo,
  DateTime now,
) {
  final List<({DateTime from, DateTime to})> out =
      List<({DateTime from, DateTime to})>.from(history);
  if (curFrom != null && curTo != null && curTo.isAfter(curFrom)) {
    final DateTime segmentEnd;
    if (now.isBefore(curFrom)) {
      segmentEnd = curTo;
    } else if (now.isBefore(curTo)) {
      segmentEnd = now;
    } else {
      segmentEnd = curTo;
    }
    if (segmentEnd.isAfter(curFrom)) {
      out.add((from: curFrom, to: segmentEnd));
    }
  }
  return out;
}
