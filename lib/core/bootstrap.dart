import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';

import '../features/sheet/data/local_store.dart';
import '../features/sheet/data/remote_sheet.dart';
import '../features/sheet/domain/sheet.dart';
import '../features/sheet/domain/sheet_repository.dart';
import 'preferences.dart';

GetIt sheetServices(
  SheetRemote remote,
  SheetStore store,
  TokenStore token,
  Preferences preferences,
) => GetIt.asNewInstance()
  ..registerSingleton<SheetRemote>(remote)
  ..registerSingleton<SheetStore>(store, dispose: (store) => store.close())
  ..registerSingleton<TokenStore>(token)
  ..registerSingleton<Preferences>(preferences);

Future<GetIt> bootstrapSheet(Preferences preferences) async {
  const mode = String.fromEnvironment(
    'CALL_SHEET_BACKEND',
    defaultValue: 'demo',
  );
  const configured = String.fromEnvironment('CALL_SHEET_API_URL');
  final endpoint = Uri.tryParse(
    configured.endsWith('/') ? configured : '$configured/',
  );
  const local = {'10.0.2.2', 'localhost', '127.0.0.1'};
  if (mode != 'demo' &&
      (mode != 'couchdb' ||
          endpoint == null ||
          endpoint.host.isEmpty ||
          endpoint.hasQuery ||
          endpoint.hasFragment ||
          endpoint.userInfo.isNotEmpty ||
          (endpoint.scheme != 'https' &&
              !(kDebugMode &&
                  endpoint.scheme == 'http' &&
                  local.contains(endpoint.host))))) {
    throw const SheetException(SheetIssue.invalid);
  }

  const vault = FlutterSecureStorage();
  final scope = mode == 'demo'
      ? 'demo'
      : (await Sha256().hash(utf8.encode(endpoint.toString()))).bytes
            .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
            .join();
  final keyName = 'call_sheet.encryption.$scope';
  final saved = await vault.read(key: keyName);
  final SecretKey key;
  if (saved == null) {
    key = await AesGcm.with256bits().newSecretKey();
    await vault.write(
      key: keyName,
      value: base64Encode(await key.extractBytes()),
    );
  } else {
    key = SecretKey(base64Decode(saved));
  }
  final directory = await getApplicationSupportDirectory();
  final db = await databaseFactoryIo.openDatabase(
    path.join(directory.path, 'call_sheet_$scope.db'),
  );
  final store = EncryptedSheetStore(db, key);
  if (mode == 'demo') {
    return sheetServices(DemoRemote(), store, DemoTokenStore(), preferences);
  }
  final client = http.Client();
  return sheetServices(
    CouchSheetRemote(endpoint!, client),
    store,
    SecureTokenStore(vault, scope),
    preferences,
  )..registerSingleton<http.Client>(
    client,
    dispose: (client) => client.close(),
  );
}
