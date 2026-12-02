import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../list/day_list.dart';

/// A call to the Worker that didn't work. [status] is null when the Worker
/// couldn't be reached at all.
class ApiException implements Exception {
  const ApiException(this.code, {this.status});

  final String code;
  final int? status;

  bool get offline => status == null;

  @override
  String toString() => 'ApiException($code, $status)';
}

/// The list routes of the Worker.
class ApiClient {
  ApiClient({required this.base, http.Client? client})
    : _client = client ?? http.Client();

  static const timeout = Duration(seconds: 10);

  final Uri base;
  final http.Client _client;

  Uri _url(String path) => base.replace(path: '${base.path}$path');

  /// Starts a new list with a made-up day.
  Future<({String id, Today today})> createList() async {
    final json = await _send('POST', '/lists');
    return (id: json['id']! as String, today: Today.fromJson(json));
  }

  Future<Today> today(String listId) async =>
      Today.fromJson(await _send('GET', '/lists/$listId/today'));

  /// Ticks [itemId], or without it the first thing still to do with
  /// [card]. [by] is `button` for Done and `tap` for a sticker, both the
  /// person.
  Future<void> tap(
    String listId,
    String card, {
    String? itemId,
    String by = 'button',
  }) => _send('POST', '/lists/$listId/tap', {
    'card': card,
    'by': by,
    'id': ?itemId,
  });

  /// The family replacing the day. Each item is `{id?, title, time, card,
  /// note}`, and one sent with its `id` keeps today's tick.
  Future<Today> replace(
    String listId,
    List<Map<String, Object?>> items,
  ) async =>
      Today.fromJson(await _send('PUT', '/lists/$listId', {'items': items}));

  /// The family ticking or unticking one item.
  Future<Today> setDone(
    String listId,
    String itemId, {
    required bool done,
  }) async => Today.fromJson(
    await _send('PATCH', '/lists/$listId/items/$itemId', {
      'done': done,
      'by': 'family',
    }),
  );

  Future<Map<String, Object?>> _send(
    String method,
    String path, [
    Map<String, Object?>? body,
  ]) async {
    final request = http.Request(method, _url(path));
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }
    final http.Response response;
    try {
      response = await http.Response.fromStream(
        await _client.send(request).timeout(timeout),
      );
    } on TimeoutException {
      throw const ApiException('network');
    } on SocketException {
      throw const ApiException('network');
    } on http.ClientException {
      throw const ApiException('network');
    }
    Object? json;
    try {
      json = jsonDecode(response.body);
    } on FormatException {
      json = null;
    }
    final map = json is Map<String, Object?> ? json : null;
    if (response.statusCode >= 400 || map == null) {
      throw ApiException(
        map?['error'] as String? ?? 'http_${response.statusCode}',
        status: response.statusCode,
      );
    }
    return map;
  }
}
