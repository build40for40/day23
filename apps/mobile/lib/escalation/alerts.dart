import '../list/day_list.dart';
import '../list/uk_time.dart';

/// What a tapped reminder points at: the item it was for.
class AlertPayload {
  const AlertPayload(this.itemId);

  /// Reads `item:<id>`. Null if it isn't ours.
  static AlertPayload? parse(String? payload) =>
      payload != null && payload.startsWith(_prefix)
      ? AlertPayload(payload.substring(_prefix.length))
      : null;

  static const _prefix = 'item:';

  final String itemId;

  String encode() => '$_prefix$itemId';
}

/// One local notification to schedule.
class PlannedAlert {
  const PlannedAlert({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final AlertPayload payload;

  @override
  String toString() => 'PlannedAlert($id, $at, $title)';
}

/// iOS holds 64 pending notifications for an app.
const maxAlerts = 60;

/// The list repeats every day, so a phone that stays offline keeps
/// reminding from the last list it fetched for this many days.
const daysAhead = 7;

/// A reminder at each item's time: what's left of [today] after [now], then
/// every item on the days that follow, soonest first.
List<PlannedAlert> alertsFor(Today today, DateTime now) {
  final alerts = <PlannedAlert>[];
  for (var day = 0; day < daysAhead; day++) {
    for (final (i, item) in today.items.indexed) {
      if (day == 0 && item.done) continue;
      final at = ukTimeOn(now, item.hour, item.minute, daysLater: day);
      if (!at.isAfter(now)) continue;
      alerts.add(
        PlannedAlert(
          id: day * 100 + i,
          at: at,
          title: '${item.icon} ${item.title}',
          body: item.note ?? "It's ${item.time}. Open to tick it off.",
          payload: AlertPayload(item.id),
        ),
      );
      if (alerts.length == maxAlerts) return alerts;
    }
  }
  return alerts;
}
