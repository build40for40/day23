import 'package:day23/list/list_store.dart';
import 'package:day23/list/uk_time.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(initUkTime);

  test(
    'a first launch starts a list, asks once for alarms and books them',
    () async {
      final worker = FakeWorker();
      final escalation = FakeEscalation();
      final c = await fakeController(worker: worker, escalation: escalation);
      await c.refresh();
      await c.refresh();

      expect(c.listId, worker.listId);
      expect(c.next?.title, 'Morning tablets');
      expect(escalation.permissionsAsked, 1);
      expect(escalation.scheduled.first.at, DateTime.utc(2026, 12, 2, 8));
      expect(worker.requests.where((r) => r == 'POST /lists'), hasLength(1));
    },
  );

  test('Done ticks it on the Worker, moves on and cancels its alarm', () async {
    final worker = FakeWorker();
    final escalation = FakeEscalation();
    final c = await fakeController(worker: worker, escalation: escalation);
    await c.refresh();

    await c.done();

    expect(worker.day.items.first.done, true);
    expect(worker.taps.single, {
      'card': 'medicine',
      'by': 'button',
      'id': 'tablets',
    });
    expect(c.next?.title, 'Breakfast');
    expect(
      escalation.scheduled.where(
        (a) => a.payload.itemId == 'tablets' && a.at.day == 2,
      ),
      isEmpty,
    );
    expect(escalation.scheduled.first.payload.itemId, 'breakfast');
  });

  test('Done on what\'s next ticks that item, medicine included', () async {
    final worker = FakeWorker();
    final escalation = FakeEscalation();
    final c = await fakeController(
      worker: worker,
      escalation: escalation,
      askPermissions: false,
    );
    await c.refresh();
    expect(escalation.nextUp?.payload.itemId, 'tablets');

    await c.done(itemId: 'tablets');
    await c.done(itemId: 'tablets');

    expect(worker.day.items.first.done, true);
    expect(worker.requests.where((r) => r.endsWith('/tap')), hasLength(1));
    expect(worker.taps.single, {
      'card': 'medicine',
      'by': 'button',
      'id': 'tablets',
    });
    expect(escalation.nextUp?.payload.itemId, 'breakfast');
    expect(escalation.permissionsAsked, 0);
  });

  test('a change the family makes rebooks the alarms', () async {
    final worker = FakeWorker();
    final escalation = FakeEscalation();
    final c = await fakeController(worker: worker, escalation: escalation);
    await c.refresh();

    worker.day = fakeDay(done: {'tablets', 'breakfast'});
    await c.refresh();

    expect(c.next?.title, 'Short walk');
    expect(escalation.scheduled.first.at, DateTime.utc(2026, 12, 2, 15));
  });

  test(
    'offline, Done still counts and is sent when the signal is back',
    () async {
      final worker = FakeWorker();
      final escalation = FakeEscalation();
      final file = MemoryJsonFile();
      final c = await fakeController(
        worker: worker,
        escalation: escalation,
        file: file,
      );
      await c.refresh();

      worker.down = true;
      await c.done();
      expect(c.offline, true);
      expect(c.next?.title, 'Breakfast');
      expect(escalation.scheduled.first.payload.itemId, 'breakfast');
      expect(worker.day.items.first.done, false);

      final reopened = await fakeController(worker: worker, file: file);
      expect(reopened.next?.title, 'Breakfast');

      worker.down = false;
      await reopened.refresh();
      expect(reopened.offline, false);
      expect(worker.day.items.first.done, true);
      expect(reopened.next?.title, 'Breakfast');
    },
  );

  test(
    'offline over midnight, the last list starts again with its alarms',
    () async {
      final worker = FakeWorker();
      final escalation = FakeEscalation();
      var now = DateTime.utc(2026, 12, 2, 7);
      final c = await fakeController(
        worker: worker,
        escalation: escalation,
        clock: () => now,
      );
      await c.refresh();
      await c.done();

      worker.down = true;
      now = DateTime.utc(2026, 12, 3, 7);
      await c.refresh();

      expect(c.today?.date, '2026-12-03');
      expect(c.next?.title, 'Morning tablets');
      expect(escalation.scheduled.first.at, DateTime.utc(2026, 12, 3, 8));
    },
  );

  test('a list the Worker has lost is missing, not offline', () async {
    final file = MemoryJsonFile('{"list_id":"gone-list-0123456789"}');
    final c = await fakeController(file: file);
    await c.refresh();
    expect((c.missing, c.offline, c.today), (true, false, null));
  });

  test('the family can point the phone at another list', () async {
    final worker = FakeWorker();
    final c = await fakeController(worker: worker);
    await c.refresh();

    expect(await c.useList('not-a-real-list-0000'), false);
    expect(c.listId, worker.listId);

    final other = FakeWorker(
      listId: 'other-list-0123456789',
      day: fakeDay(done: {'tablets'}),
    );
    final c2 = await fakeController(worker: other);
    expect(await c2.useList(other.listId), true);
    expect(c2.next?.title, 'Breakfast');
  });

  test('a family undo after an offline tick stays undone', () async {
    final worker = FakeWorker();
    final c = await fakeController(worker: worker);
    await c.refresh();

    worker.down = true;
    await c.done();
    worker.down = false;
    expect(await c.setDone('tablets', done: false), isNull);
    await c.refresh();

    expect(worker.taps.single['id'], 'tablets');
    expect(worker.day.items.first.done, false);
    expect(c.next?.title, 'Morning tablets');
  });

  test('family add, tick, undo and remove, and the alarms follow', () async {
    final worker = FakeWorker();
    final escalation = FakeEscalation();
    final c = await fakeController(worker: worker, escalation: escalation);
    await c.refresh();

    expect(
      await c.addItem(title: 'Cup of tea', time: '10:15', card: 'water'),
      isNull,
    );
    expect([for (final i in c.today!.items) i.title], contains('Cup of tea'));
    expect(
      escalation.scheduled.any(
        (a) => a.at.isAtSameMomentAs(DateTime.utc(2026, 12, 2, 10, 15)),
      ),
      true,
    );

    expect(await c.setDone('tablets', done: true), 'medicine_needs_tap');
    expect(await c.setDone('breakfast', done: true), isNull);
    expect(c.today!.items[1].doneBy, 'family');
    expect(await c.setDone('breakfast', done: false), isNull);
    expect(c.today!.items[1].done, false);

    expect(await c.removeItem('walk'), isNull);
    expect([for (final i in c.today!.items) i.id], isNot(contains('walk')));
    expect(escalation.scheduled.any((a) => a.payload.itemId == 'walk'), false);

    worker.down = true;
    expect(await c.removeItem('breakfast'), 'network');
    expect(c.today!.items, hasLength(3));
  });

  test('the test clock books the alarms that much sooner', () async {
    final escalation = FakeEscalation();
    final c = await fakeController(escalation: escalation);
    await c.refresh();

    await c.jumpTo(
      escalation.scheduled.first.at,
      lead: const Duration(seconds: 10),
    );

    expect(c.clockSkew, const Duration(minutes: 59, seconds: 50));
    expect(escalation.skew, c.clockSkew);
    expect(escalation.scheduled.first.at.difference(c.now).inSeconds, 10);
  });

  test(
    'a sticker ticks the thing due as the person, offline too, by its id',
    () async {
      final worker = FakeWorker();
      final file = MemoryJsonFile();
      final c = await fakeController(
        worker: worker,
        file: file,
        now: DateTime.utc(2026, 12, 2, 8, 20),
      );
      await c.refresh();

      worker.down = true;
      await c.sticker('food');
      expect(c.next?.title, 'Morning tablets');
      expect(c.today?.items[1].doneBy, 'tap');
      expect(c.notice, '✓ Breakfast');
      expect(c.asking, isNull);

      worker.down = false;
      final reopened = await fakeController(worker: worker, file: file);
      await reopened.refresh();
      expect(worker.taps.single, {
        'card': 'food',
        'by': 'tap',
        'id': 'breakfast',
      });
      expect(worker.day.items[1].doneBy, 'tap');
      c.dispose();
    },
  );

  test('a sticker that is not sure asks, and only Yes ticks', () async {
    final worker = FakeWorker();
    final c = await fakeController(
      worker: worker,
      now: DateTime.utc(2026, 12, 2, 11),
    );
    await c.refresh();

    await c.sticker('walk');
    expect(c.asking?.id, 'walk');
    c.notYet();
    expect(c.asking, isNull);
    expect(worker.taps, isEmpty);

    await c.sticker('walk');
    await c.yes();
    expect(c.asking, isNull);
    expect(worker.taps.single, {'card': 'walk', 'by': 'tap', 'id': 'walk'});
    c.dispose();
  });

  test(
    'a double read ticks once, and a card with nothing left says so',
    () async {
      final worker = FakeWorker();
      final c = await fakeController(
        worker: worker,
        now: DateTime.utc(2026, 12, 2, 8),
      );
      await c.refresh();

      await c.sticker('medicine');
      await c.sticker('medicine');
      expect(worker.taps, hasLength(1));
      expect(c.asking, isNull);

      await c.sticker('wash');
      expect(c.notice, 'Nothing to tick for that one.');
      expect(worker.taps, hasLength(1));
      c.dispose();
    },
  );
}
