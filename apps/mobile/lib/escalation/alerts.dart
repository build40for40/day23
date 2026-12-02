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
    this.fullScreen = false,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
  final AlertPayload payload;

  /// Lights the phone and shows the app over the lock, rather than only a
  /// notification.
  final bool fullScreen;

  @override
  String toString() => 'PlannedAlert($id, $at, $title)';
}

/// iOS holds 64 pending notifications for an app.
const maxAlerts = 60;

/// The list repeats every day, so a phone that stays offline keeps
/// reminding from the last list it fetched for this many days.
const daysAhead = 7;

/// The kinds whose reminder takes over the screen. Everything else arrives
/// as an ordinary alarm, so a full day doesn't become nagging.
const takesOverScreen = {'medicine', 'meal', 'appointment'};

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
          fullScreen: takesOverScreen.contains(item.kind),
        ),
      );
      if (alerts.length == maxAlerts) return alerts;
    }
  }
  return alerts;
}

/// The id of the quiet notification that stays up with what's next.
const nextUpId = 9000;

/// What the notification that stays up says: the next thing and when.
/// Null when the day is done.
PlannedAlert? nextUpFor(Today today, DateTime now) {
  final item = today.next;
  if (item == null) return null;
  return PlannedAlert(
    id: nextUpId,
    at: ukTimeOn(now, item.hour, item.minute),
    title: '${item.icon} ${item.title}',
    body: item.note == null
        ? 'At ${item.time}'
        : 'At ${item.time}. ${item.note}',
    payload: AlertPayload(item.id),
  );
}
