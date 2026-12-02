import 'package:day23/list/day_list.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  test('reads what the Worker sends, and writes it back the same', () {
    final today = Today.fromJson({
      'date': '2026-12-02',
      'now': null,
      'items': [
        {
          'id': 'a1',
          'title': 'Breakfast',
          'card': 'food',
          'kind': 'meal',
          'icon': '🍽️',
          'time': '08:30',
          'note': null,
          'done': true,
          'doneAt': '2026-12-02T08:41:00.000Z',
          'doneBy': 'tap',
        },
      ],
    });
    final item = today.items.single;
    expect((item.hour, item.minute, item.done), (8, 30, true));
    expect(item.doneAt, DateTime.utc(2026, 12, 2, 8, 41));
    expect(Today.fromJson(today.toJson()).toJson(), today.toJson());
  });

  test('next is the first thing not done, however late it is', () {
    expect(fakeDay().next?.id, 'tablets');
    expect(fakeDay(done: {'breakfast'}).next?.id, 'tablets');
    expect(fakeDay(done: {'tablets', 'breakfast'}).next?.id, 'walk');
    expect(fakeDay(done: {'tablets', 'breakfast', 'walk'}).next, isNull);
  });

  test('a new day starts with nothing ticked', () {
    final yesterday = fakeDay(done: {'tablets', 'breakfast'});
    expect(yesterday.onDate('2026-12-02'), same(yesterday));
    final today = yesterday.onDate('2026-12-03');
    expect(today.date, '2026-12-03');
    expect(today.items.any((item) => item.done || item.doneAt != null), false);
  });
}
