import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:call_sheet/features/sheet/data/remote_sheet.dart';
import 'package:call_sheet/features/sheet/domain/sheet.dart';

void main() {
  test('HTTP adapter sends a typed publish and reports conflict with the draft intact', () async {
    final plan = DemoRemote().current.plan;
    final draft = Draft.start('1-example', plan);
    final mock = MockClient((request) async {
      expect(request.headers['Authorization'], 'Bearer access-key');
      expect(request.url.path, '/sheet');
      if (request.method == 'GET') {
        return http.Response(jsonEncode(DemoRemote().current.toJson()), 200);
      }
      expect(jsonDecode(request.body), draft.toJson());
      expect(request.followRedirects, isFalse);
      return http.Response('{"error":"conflict"}', 409);
    });
    final remote = CouchSheetRemote(Uri.parse('https://example.test/'), mock);
    expect((await remote.refresh('access-key')).value.plan.title, plan.title);
    final failed = await remote.publish('access-key', draft);
    expect((failed as Failure<Published>).issue, SheetIssue.conflict);
    expect(draft.plan.title, plan.title);
  });

  test(
    'HTTP adapter reports denied access and parses the returned role',
    () async {
      final remote = CouchSheetRemote(
        Uri.parse('https://example.test/'),
        MockClient((request) async {
          return request.headers['Authorization'] == 'Bearer fixture'
              ? http.Response('{"role":"crew"}', 200)
              : http.Response('{}', 401);
        }),
      );
      expect((await remote.access('fixture')).value, Access.crew);
      expect(
        (await remote.access('invalid')) as Failure<Access>,
        isA<Failure<Access>>().having(
          (failure) => failure.issue,
          'issue',
          SheetIssue.denied,
        ),
      );
    },
  );
}
