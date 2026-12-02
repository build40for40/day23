import 'package:day23/escalation/alerts.dart';
import 'package:day23/list/day_list.dart';
import 'package:day23/list/uk_time.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  setUpAll(initUkTime);

  final morning = DateTime.utc(2026, 12, 2, 7);

  test('books each item at its time, today and on the days that follow', () {
    final alerts = alertsFor(fakeDay(), morning);
    expect(alerts, hasLength(3 * daysAhead));
    expect(
      [for (final a in alerts.take(4)) (a.at, a.payload.itemId)],
      [
        (DateTime.utc(2026, 12, 2, 8), 'tablets'),
        (DateTime.utc(2026, 12, 2, 8, 30), 'breakfast'),
        (DateTime.utc(2026, 12, 2, 15), 'walk'),
        (DateTime.utc(2026, 12, 3, 8), 'tablets'),
      ],
    );
    expect(alerts.first.title, contains('Morning tablets'));
    expect(alerts.first.body, 'The blue box by the kettle');
    expect(alerts[1].body, "It's 08:30. Open to tick it off.");
    expect({for (final a in alerts) a.id}, hasLength(alerts.length));
  });

  test('medicine and meals take over the screen, the rest stay alarms', () {
    final alerts = alertsFor(fakeDay(), morning).take(3);
    expect(
      [for (final a in alerts) (a.payload.itemId, a.fullScreen)],
      [('tablets', true), ('breakfast', true), ('walk', false)],
    );
  });

  test('leaves out what is ticked today and what has gone by', () {
    final afterBreakfast = DateTime.utc(2026, 12, 2, 9);
    final alerts = alertsFor(fakeDay(done: {'walk'}), afterBreakfast);
    expect(alerts.first.at, DateTime.utc(2026, 12, 3, 8));
    expect(
      alerts.where((a) => a.payload.itemId == 'walk').first.at,
      DateTime.utc(2026, 12, 3, 15),
    );
  });

  test('stops at what a phone will hold', () {
    final busy = Today(
      date: '2026-12-02',
      items: [
        for (var i = 0; i < 40; i++)
          Item(
            id: 'i$i',
            title: 'Glass of water $i',
            card: 'water',
            kind: 'task',
            icon: '•',
            time: '${(8 + i ~/ 4).toString().padLeft(2, '0')}:${i % 4 * 15}0'
                .substring(0, 5),
          ),
      ],
    );
    expect(alertsFor(busy, morning), hasLength(maxAlerts));
  });

  test('what stays up is the next thing and when, until the day is done', () {
    final next = nextUpFor(fakeDay(done: {'tablets'}), morning)!;
    expect(next.payload.itemId, 'breakfast');
    expect(next.title, contains('Breakfast'));
    expect(next.body, 'At 08:30');
    expect(
      nextUpFor(fakeDay(done: {'tablets', 'breakfast', 'walk'}), morning),
      isNull,
    );
  });

  test('reads its own payload and nobody else\'s', () {
    expect(AlertPayload.parse(const AlertPayload('a1').encode())?.itemId, 'a1');
    expect(AlertPayload.parse('call:1:final'), isNull);
    expect(AlertPayload.parse(null), isNull);
  });
}
