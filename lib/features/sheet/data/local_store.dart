import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sembast/sembast.dart';

import '../domain/sheet.dart';
import '../domain/sheet_repository.dart';

class EncryptedSheetStore implements SheetStore {
  EncryptedSheetStore(this._db, this._secret);

  final Database _db;
  final SecretKey _secret;
  static final _cipher = AesGcm.with256bits();
  static final _record = stringMapStoreFactory
      .store('sheet')
      .record('snapshot-v1');
  static final _context = utf8.encode('call-sheet.snapshot.v1');

  @override
  Future<Snapshot> read() async {
    final record = await _record.get(_db);
    if (record == null) return (sheet: null, draft: null, role: null);
    final String sealed = field(record, 'sealed');
    final box = SecretBox.fromConcatenation(
      base64Decode(sealed),
      nonceLength: 12,
      macLength: 16,
    );
    final bytes = await _cipher.decrypt(box, secretKey: _secret, aad: _context);
    final data = objectMap(jsonDecode(utf8.decode(bytes)));
    return (
      sheet: data['sheet'] == null
          ? null
          : Published.fromJson(objectMap(data['sheet'])),
      draft: data['draft'] == null
          ? null
          : Draft.fromJson(objectMap(data['draft'])),
      role: data['role'] == null
          ? null
          : Access.values.byName(field(data, 'role')),
    );
  }

  @override
  Future<void> write(Snapshot snapshot) async {
    if (snapshot.sheet == null &&
        snapshot.draft == null &&
        snapshot.role == null) {
      await _record.delete(_db);
      return;
    }
    final payload = utf8.encode(
      jsonEncode({
        'sheet': snapshot.sheet?.toJson(),
        'draft': snapshot.draft?.toJson(),
        'role': snapshot.role?.name,
      }),
    );
    final box = await _cipher.encrypt(
      payload,
      secretKey: _secret,
      aad: _context,
    );
    await _record.put(_db, {'sealed': base64Encode(box.concatenation())});
  }

  @override
  Future<void> close() => _db.close();
}

class SecureTokenStore implements TokenStore {
  const SecureTokenStore(this.vault, this.scope);

  final FlutterSecureStorage vault;
  final String scope;
  String get _entry => 'call_sheet.token.$scope';

  @override
  Future<String?> read() => vault.read(key: _entry);
  @override
  Future<void> write(String token) => vault.write(key: _entry, value: token);
  @override
  Future<void> clear() => vault.delete(key: _entry);
}
