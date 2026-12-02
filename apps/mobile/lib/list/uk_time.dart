import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

var _ready = false;

/// Loads the time zone database once and pins the app to UK time.
void initUkTime() {
  if (_ready) return;
  tz_data.initializeTimeZones();
  tz.setLocalLocation(tz.getLocation('Europe/London'));
  _ready = true;
}

tz.Location get london {
  initUkTime();
  return tz.getLocation('Europe/London');
}

/// [time] on a UK clock.
tz.TZDateTime inUk(DateTime time) => tz.TZDateTime.from(time, london);

/// The instant a UK clock shows [hour]:[minute], [daysLater] days after
/// [day]'s UK date.
DateTime ukTimeOn(DateTime day, int hour, int minute, {int daysLater = 0}) {
  final d = inUk(day);
  return tz.TZDateTime(
    london,
    d.year,
    d.month,
    d.day + daysLater,
    hour,
    minute,
  ).toUtc();
}

String _two(int n) => n.toString().padLeft(2, '0');

/// "2026-12-02", the UK date at [time].
String ukDate(DateTime time) {
  final t = inUk(time);
  return '${t.year}-${_two(t.month)}-${_two(t.day)}';
}

/// "16:05", in UK time.
String ukClock(DateTime time) {
  final t = inUk(time);
  return '${_two(t.hour)}:${_two(t.minute)}';
}

/// "2 hours 5 minutes".
String spokenDuration(Duration d) {
  final minutes = d.inMinutes;
  if (minutes < 1) return 'under a minute';
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return [
    if (h > 0) '$h hour${h == 1 ? '' : 's'}',
    if (m > 0) '$m minute${m == 1 ? '' : 's'}',
  ].join(' ');
}
