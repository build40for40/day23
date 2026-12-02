import 'package:day23/list/day_list.dart';
import 'package:day23/list/uk_time.dart';
import 'package:day23/nfc/tap_decision.dart';
import 'package:flutter_test/flutter_test.dart';

/// A made-up day with medicine and food twice each.
List<Item> day({Set<String> done = const {}}) => [
  for (final (id, time, card) in const [
    ('morning-tablets', '08:00', 'medicine'),
    ('breakfast', '08:30', 'food'),
    ('lunch', '13:00', 'food'),
    ('evening-tablets', '20:00', 'medicine'),
  ])
    Item(
      id: id,
      title: id,
      card: card,
      kind: 'task',
      icon: '•',
      time: time,
      done: done.contains(id),
    ),
];

DateTime at(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 2, hour, minute);

String describe(TapDecision decision) => switch (decision) {
  TickNow(:final item) => 'tick ${item.id}',
  AskAbout(:final item) => 'ask ${item.id}',
  NothingToDo() => 'nothing',
  Repeat() => 'repeat',
};

void main() {
  setUpAll(initUkTime);

  test('ticks the one thing due, even with earlier things not done', () {
    expect(describe(decideTap(day(), 'food', at(13, 20))), 'tick lunch');
    expect(
      describe(decideTap(day(), 'medicine', at(19, 0))),
      'tick evening-tablets',
    );
  });

  test('due runs from an hour before to two hours after', () {
    expect(
      describe(decideTap(day(), 'medicine', at(7, 0))),
      'tick morning-tablets',
    );
    expect(
      describe(decideTap(day(), 'medicine', at(10, 0))),
      'tick morning-tablets',
    );
    expect(
      describe(decideTap(day(), 'medicine', at(6, 59))),
      'ask morning-tablets',
    );
    expect(
      describe(decideTap(day(), 'medicine', at(10, 1))),
      'ask morning-tablets',
    );
  });

  test('with nothing due, asks about the nearest in time', () {
    expect(
      describe(decideTap(day(), 'medicine', at(15, 0))),
      'ask evening-tablets',
    );
    expect(
      describe(decideTap(day(), 'medicine', at(13, 0))),
      'ask morning-tablets',
    );
  });

  test('with two due at once, asks about the nearest', () {
    expect(describe(decideTap(day(), 'food', at(8, 10))), 'tick breakfast');
    final close = [
      ...day(),
      const Item(
        id: 'snack',
        title: 'snack',
        card: 'food',
        kind: 'task',
        icon: '•',
        time: '09:00',
      ),
    ];
    expect(describe(decideTap(close, 'food', at(8, 50))), 'ask snack');
  });

  test('says so when there is nothing left with that card', () {
    expect(describe(decideTap(day(), 'walk', at(9))), 'nothing');
    final allFood = day(done: {'breakfast', 'lunch'});
    expect(describe(decideTap(allFood, 'food', at(13))), 'nothing');
  });

  test('ignores the same sticker read twice within two minutes of a tick', () {
    final ticked = (card: 'medicine', at: at(8, 0));
    final after = day(done: {'morning-tablets'});
    expect(
      describe(decideTap(after, 'medicine', at(8, 1), lastTick: ticked)),
      'repeat',
    );
    expect(
      describe(decideTap(after, 'food', at(8, 1), lastTick: ticked)),
      'tick breakfast',
    );
    expect(
      describe(decideTap(after, 'medicine', at(8, 3), lastTick: ticked)),
      'ask evening-tablets',
    );
  });
}
