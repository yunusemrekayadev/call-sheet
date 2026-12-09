import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_io.dart';
import 'package:call_sheet/features/sheet/data/local_store.dart';
import 'package:call_sheet/features/sheet/data/remote_sheet.dart';
import 'package:call_sheet/features/sheet/domain/sheet.dart';
import 'package:call_sheet/features/sheet/presentation/sheet_cubit.dart';

void main() {
  test(
    'validation rejects malformed calendar dates and reordered activities',
    () {
      final fixture = DemoRemote().current.plan;
      expect(CallPlan.fromJson(fixture.toJson()).valid, isTrue);
      expect(
        () => CallPlan.fromJson({...fixture.toJson(), 'date': '2027-02-29'}),
        throwsA(isA<SheetException>()),
      );
      expect(
        () => CallPlan.fromJson({...fixture.toJson(), 'callTime': '10:00'}),
        throwsA(isA<SheetException>()),
      );
      expect(validToken('short'), isFalse);
      expect(validTime('24:00'), isFalse);
    },
  );

  test('Sembast persists both records across a reopen without storing venue text in plaintext', () async {
    final directory = await Directory.systemTemp.createTemp('call_sheet_test_');
    addTearDown(() => directory.delete(recursive: true));
    final file = '${directory.path}/test.db';
    final key = await AesGcm.with256bits().newSecretKey();
    final published = DemoRemote().current;
    final draft = Draft.start(published.revision, published.plan);
    final first = EncryptedSheetStore(
      await databaseFactoryIo.openDatabase(file),
      key,
    );
    await first.write((sheet: published, draft: draft, role: Access.editor));
    await first.close();
    expect(
      await File(file).readAsString(),
      isNot(contains(published.plan.address)),
    );

    final next = EncryptedSheetStore(
      await databaseFactoryIo.openDatabase(file),
      key,
    );
    final restored = await next.read();
    expect(restored.sheet!.revision, published.revision);
    expect(restored.draft!.operation, draft.operation);
    expect(restored.role, Access.editor);
    await next.close();
  });

  test('offline cache and draft survive a restart and stale publication needs explicit review', () async {
    final directory = await Directory.systemTemp.createTemp(
      'call_sheet_cubit_',
    );
    addTearDown(() => directory.delete(recursive: true));
    final key = await AesGcm.with256bits().newSecretKey();
    final store = EncryptedSheetStore(
      await databaseFactoryIo.openDatabase('${directory.path}/test.db'),
      key,
    );
    final remote = DemoRemote();
    final first = SheetCubit(remote, store, DemoTokenStore());
    await first.start();
    final base = first.state.snapshot.sheet!;
    await first.save(base.plan);
    await first.close();
    remote.online = false;
    final next = SheetCubit(remote, store, DemoTokenStore());
    addTearDown(next.close);
    addTearDown(store.close);
    await next.start();
    expect(next.state.fresh, isFalse);
    expect(next.state.snapshot.sheet!.plan.address, base.plan.address);
    expect(next.state.snapshot.draft, isNotNull);
    await next.publish();
    expect(next.state.issue, SheetIssue.offline);

    remote.online = true;
    remote.advanceExternally();
    await next.refresh();
    expect(next.state.needsReview, isTrue);
    await next.publish();
    expect(next.state.issue, SheetIssue.conflict);
    expect(next.state.snapshot.draft!.baseRevision, base.revision);
    await next.rebase();
    expect(next.state.needsReview, isFalse);
    await next.publish();
    expect(next.state.notice, SheetNotice.published);
    expect(next.state.snapshot.draft, isNull);
  });
}
