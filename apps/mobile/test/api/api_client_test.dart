import 'dart:convert';

import 'package:day23/api/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/fakes.dart';

void main() {
  test('starts a list, fetches it and taps as the person', () async {
    final worker = FakeWorker();
    final api = worker.api;
    final created = await api.createList();
    expect(created.id, worker.listId);
    expect(created.today.next?.id, 'tablets');

    await api.tap(created.id, 'medicine');
    expect((await api.today(created.id)).next?.id, 'breakfast');
    expect(worker.requests, [
      'POST /lists',
      'POST /lists/${worker.listId}/tap',
      'GET /lists/${worker.listId}/today',
    ]);
  });

  test('sends the card, which item and who ticked', () async {
    late http.Request sent;
    final api = ApiClient(
      base: Uri.parse('https://build40for40.com/day23/api/v1'),
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"ticked":null,"next":null}', 200);
      }),
    );
    await api.tap('fake-list-0123456789', 'food');
    expect(sent.url.path, '/day23/api/v1/lists/fake-list-0123456789/tap');
    expect(jsonDecode(sent.body), {'card': 'food', 'by': 'button'});

    await api.tap('fake-list-0123456789', 'food', itemId: 'lunch', by: 'tap');
    expect(jsonDecode(sent.body), {'card': 'food', 'by': 'tap', 'id': 'lunch'});
  });

  test('tells no signal apart from an answer it did not like', () async {
    final worker = FakeWorker();
    await expectLater(
      worker.api.today('some-other-list-000'),
      throwsA(
        isA<ApiException>()
            .having((e) => e.status, 'status', 404)
            .having((e) => e.code, 'code', 'not_found')
            .having((e) => e.offline, 'offline', false),
      ),
    );
    worker.down = true;
    await expectLater(
      worker.api.today(worker.listId),
      throwsA(isA<ApiException>().having((e) => e.offline, 'offline', true)),
    );
  });
}
