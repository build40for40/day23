import 'package:day23/list/list_store.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

void main() {
  test('keeps the list, its pending Done presses and the test clock', () async {
    final file = MemoryJsonFile();
    final store = ListStore(file);
    await store.load();
    expect((store.listId, store.today), (null, null));
    expect(store.pending, isEmpty);

    await store.useList('fake-list-0123456789', fakeDay(done: {'tablets'}));
    await store.addPending(const PendingTap('food', '2026-12-02'));
    await store.setClockSkew(const Duration(minutes: 5));

    final again = ListStore(file);
    await again.load();
    expect(again.listId, 'fake-list-0123456789');
    expect(again.today?.next?.id, 'breakfast');
    expect(again.pending.single.card, 'food');
    expect(again.clockSkew, const Duration(minutes: 5));

    await again.dropPending();
    expect(again.pending, isEmpty);
  });

  test(
    'keeps which item a tick was for and who ticked, and reads older ticks',
    () async {
      final file = MemoryJsonFile(
        '{"list_id":"fake-list-0123456789",'
        '"pending":[{"card":"food","date":"2026-12-02"}]}',
      );
      final store = ListStore(file);
      await store.load();
      final old = store.pending.single;
      expect((old.card, old.itemId, old.by), ('food', null, 'button'));

      await store.addPending(
        const PendingTap(
          'medicine',
          '2026-12-02',
          itemId: 'tablets',
          by: 'tap',
        ),
      );
      final again = ListStore(file);
      await again.load();
      final latest = again.pending.last;
      expect((latest.itemId, latest.by), ('tablets', 'tap'));
    },
  );

  test('starts empty from a file it cannot read', () async {
    for (final contents in ['not json', '{"list_id":"x","today":{"date":1}}']) {
      final store = ListStore(MemoryJsonFile(contents));
      await store.load();
      expect(store.today, isNull);
      expect(store.pending, isEmpty);
    }
  });
}
