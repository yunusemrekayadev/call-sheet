import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/remote_sheet.dart';
import '../domain/sheet.dart';
import '../domain/sheet_repository.dart';

enum SheetNotice { saved, published }

class SheetState {
  const SheetState({
    this.snapshot = (sheet: null, draft: null, role: null),
    this.busy = false,
    this.fresh = false,
    this.issue,
    this.notice,
  });

  final Snapshot snapshot;
  final bool busy;
  final bool fresh;
  final SheetIssue? issue;
  final SheetNotice? notice;

  bool get canEdit => snapshot.role == Access.editor;
  bool get needsReview =>
      snapshot.draft != null &&
      snapshot.sheet != null &&
      snapshot.draft!.baseRevision != snapshot.sheet!.revision;

  SheetState copy({
    Snapshot? snapshot,
    bool? busy,
    bool? fresh,
    SheetIssue? issue,
    SheetNotice? notice,
  }) => SheetState(
    snapshot: snapshot ?? this.snapshot,
    busy: busy ?? this.busy,
    fresh: fresh ?? this.fresh,
    issue: issue,
    notice: notice,
  );
}

class SheetCubit extends Cubit<SheetState> {
  SheetCubit(this._remote, this._store, this._vault)
    : super(const SheetState(busy: true));

  final SheetRemote _remote;
  final SheetStore _store;
  final TokenStore _vault;
  String? _token;

  bool get isDemo => _remote is DemoRemote;
  bool get demoOffline => switch (_remote) {
    DemoRemote(online: false) => true,
    _ => false,
  };

  Future<void> start() async {
    try {
      final snapshot = await _store.read();
      if (isClosed) return;
      if (_remote case final DemoRemote demo) {
        final cached = snapshot.sheet;
        if (cached != null) demo.resume(cached);
      }
      _token = await _vault.read();
      _emit(state.copy(snapshot: snapshot, busy: false));
      if (_token != null) await refresh();
    } on Exception {
      _emit(state.copy(busy: false, issue: SheetIssue.storage));
    }
  }

  Future<void> connect(String token) async {
    if (state.busy || !validToken(token)) return;
    _emit(state.copy(busy: true));
    final result = await _remote.access(token);
    if (isClosed) return;
    if (result case Failure(:final issue)) {
      _emit(state.copy(busy: false, issue: issue));
      return;
    }
    try {
      await _vault.write(token);
      _token = token;
      await _persist((
        sheet: state.snapshot.sheet,
        draft: state.snapshot.draft,
        role: result.value,
      ), fresh: false);
      if (state.issue == null) await refresh();
    } on Exception {
      _emit(state.copy(busy: false, issue: SheetIssue.storage));
    }
  }

  Future<void> refresh() async {
    final token = _token;
    if (state.busy || token == null) return;
    _emit(state.copy(busy: true));
    final role = await _remote.access(token);
    if (isClosed) return;
    if (role case Failure(:final issue)) {
      _emit(state.copy(busy: false, fresh: false, issue: issue));
      return;
    }
    final result = await _remote.refresh(token);
    if (isClosed) return;
    switch (result) {
      case Failure(:final issue):
        _emit(state.copy(busy: false, fresh: false, issue: issue));
      case Success(:final data):
        final draft = state.snapshot.draft;
        await _persist((
          sheet: data,
          draft: draft?.operation == data.operation ? null : draft,
          role: role.value,
        ), fresh: true);
    }
  }

  Future<void> save(CallPlan plan) async {
    final current = state.snapshot;
    final sheet = current.sheet;
    if (state.busy || !state.canEdit || sheet == null) return;
    if (!plan.valid) {
      _emit(state.copy(issue: SheetIssue.invalid));
      return;
    }
    _emit(state.copy(busy: true));
    await _persist((
      sheet: sheet,
      draft: Draft.start(current.draft?.baseRevision ?? sheet.revision, plan),
      role: current.role,
    ), notice: SheetNotice.saved);
  }

  Future<void> publish() async {
    final draft = state.snapshot.draft;
    final token = _token;
    if (state.busy || !state.canEdit || draft == null || token == null) return;
    if (state.needsReview) {
      _emit(state.copy(issue: SheetIssue.conflict));
      return;
    }
    _emit(state.copy(busy: true));
    final result = await _remote.publish(token, draft);
    if (isClosed) return;
    switch (result) {
      case Failure(:final issue):
        _emit(state.copy(busy: false, fresh: false, issue: issue));
        if (issue == SheetIssue.conflict) await refresh();
      case Success(:final data):
        await _persist(
          (sheet: data, draft: null, role: state.snapshot.role),
          fresh: true,
          notice: SheetNotice.published,
        );
    }
  }

  Future<void> rebase() async {
    final snapshot = state.snapshot;
    if (state.busy || !state.canEdit || !state.needsReview || !state.fresh) {
      return;
    }
    _emit(state.copy(busy: true));
    await _persist((
      sheet: snapshot.sheet,
      draft: Draft.start(snapshot.sheet!.revision, snapshot.draft!.plan),
      role: snapshot.role,
    ));
  }

  Future<void> forget() async {
    if (state.busy || isDemo) return;
    _emit(state.copy(busy: true));
    try {
      await _store.write((sheet: null, draft: null, role: null));
      _token = null;
      await _vault.clear();
      _emit(const SheetState());
    } on Exception {
      _emit(const SheetState(issue: SheetIssue.storage));
    }
  }

  Future<void> setOffline(bool offline) async {
    if (state.busy) return;
    if (_remote case final DemoRemote demo) {
      demo.online = !offline;
      await refresh();
    }
  }

  Future<void> simulatePublish() async {
    if (state.busy || demoOffline) return;
    if (_remote case final DemoRemote demo) {
      demo.advanceExternally();
      await refresh();
    }
  }

  Future<void> _persist(
    Snapshot snapshot, {
    bool? fresh,
    SheetNotice? notice,
  }) async {
    try {
      await _store.write(snapshot);
      _emit(
        state.copy(
          snapshot: snapshot,
          busy: false,
          fresh: fresh,
          notice: notice,
        ),
      );
    } on Exception {
      _emit(state.copy(busy: false, issue: SheetIssue.storage));
    }
  }

  void _emit(SheetState next) {
    if (!isClosed) emit(next);
  }
}
