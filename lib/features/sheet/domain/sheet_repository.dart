import 'sheet.dart';

typedef Snapshot = ({Published? sheet, Draft? draft, Access? role});

abstract interface class SheetStore {
  Future<Snapshot> read();
  Future<void> write(Snapshot snapshot);
  Future<void> close();
}

abstract interface class TokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

abstract interface class SheetRemote {
  Future<Result<Access>> access(String token);
  Future<Result<Published>> refresh(String token);
  Future<Result<Published>> publish(String token, Draft draft);
}
