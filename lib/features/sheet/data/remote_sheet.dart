import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/sheet.dart';
import '../domain/sheet_repository.dart';

class CouchSheetRemote implements SheetRemote {
  CouchSheetRemote(this._endpoint, this._client);

  final Uri _endpoint;
  final http.Client _client;

  @override
  Future<Result<Access>> access(String token) => _call(
    'GET',
    'access',
    token,
    (map) => Access.values.byName(field(map, 'role')),
  );

  @override
  Future<Result<Published>> refresh(String token) =>
      _call('GET', 'sheet', token, Published.fromJson);

  @override
  Future<Result<Published>> publish(String token, Draft draft) =>
      _call('PUT', 'sheet', token, Published.fromJson, body: draft.toJson());

  Future<Result<T>> _call<T>(
    String method,
    String path,
    String token,
    T Function(Map<String, Object?>) decode, {
    Map<String, Object?>? body,
  }) async {
    try {
      final request = http.Request(method, _endpoint.resolve(path))
        ..followRedirects = false
        ..headers['Authorization'] = 'Bearer $token';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        return Success(decode(objectMap(jsonDecode(response.body))));
      }
      return Failure(switch (response.statusCode) {
        401 || 403 => SheetIssue.denied,
        409 => SheetIssue.conflict,
        400 || 413 => SheetIssue.invalid,
        _ => SheetIssue.offline,
      });
    } on FormatException {
      return const Failure(SheetIssue.invalid);
    } on SheetException catch (error) {
      return Failure(error.issue);
    } on ArgumentError {
      return const Failure(SheetIssue.invalid);
    } on Exception {
      return const Failure(SheetIssue.offline);
    }
  }
}

class DemoRemote implements SheetRemote {
  bool online = true;
  var _version = 1;
  Published current = const Published(
    'demo-1',
    '2027-03-15T12:00:00Z',
    'demo',
    CallPlan(
      title: 'The Quiet Hours',
      date: '2027-03-16',
      venue: 'Studio B',
      address: '18 Harbor Lane',
      callTime: '07:00',
      notes: 'Use the north entrance. Check in with production before going to set.',
      blocks: [
        (time: '07:00', task: 'Crew check-in'),
        (time: '07:30', task: 'Camera and lighting prep'),
        (time: '08:15', task: 'First shot'),
        (time: '12:30', task: 'Meal break'),
      ],
    ),
  );

  @override
  Future<Result<Access>> access(String token) async =>
      online ? const Success(Access.editor) : const Failure(SheetIssue.offline);

  @override
  Future<Result<Published>> refresh(String token) async =>
      online ? Success(current) : const Failure(SheetIssue.offline);

  @override
  Future<Result<Published>> publish(String token, Draft draft) async {
    if (!online) return const Failure(SheetIssue.offline);
    if (current.operation == draft.operation) return Success(current);
    if (draft.baseRevision != current.revision) {
      return const Failure(SheetIssue.conflict);
    }
    current = Published(
      'demo-${++_version}',
      DateTime.now().toUtc().toIso8601String(),
      draft.operation,
      draft.plan,
    );
    return Success(current);
  }

  void advanceExternally() {
    current = Published(
      'demo-${++_version}',
      DateTime.now().toUtc().toIso8601String(),
      'other',
      current.plan,
    );
  }

  void resume(Published cached) {
    _version = int.tryParse(cached.revision.split('-').last) ?? 1;
    current = cached;
  }
}

class DemoTokenStore implements TokenStore {
  @override
  Future<String?> read() async => 'local-demo-session';
  @override
  Future<void> write(String token) async {}
  @override
  Future<void> clear() async {}
}
