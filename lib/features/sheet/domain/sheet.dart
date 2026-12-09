import 'dart:math';

enum SheetIssue { offline, denied, invalid, conflict, storage }

enum Access { crew, editor }

class SheetException implements Exception {
  const SheetException(this.issue);
  final SheetIssue issue;
}

sealed class Result<T> {
  const Result();

  T get value => switch (this) {
    Success(:final data) => data,
    Failure(:final issue) => throw SheetException(issue),
  };
}

final class Success<T> extends Result<T> {
  const Success(this.data);
  final T data;
}

final class Failure<T> extends Result<T> {
  const Failure(this.issue);
  final SheetIssue issue;
}

typedef Block = ({String time, String task});

class CallPlan {
  const CallPlan({
    required this.title,
    required this.date,
    required this.venue,
    required this.address,
    required this.callTime,
    required this.notes,
    required this.blocks,
  });

  factory CallPlan.fromJson(Map<String, Object?> json) {
    final Object? raw = json['blocks'];
    if (raw is! List<Object?>) throw const SheetException(SheetIssue.invalid);
    final plan = CallPlan(
      title: field(json, 'title'),
      date: field(json, 'date'),
      venue: field(json, 'venue'),
      address: field(json, 'address'),
      callTime: field(json, 'callTime'),
      notes: field(json, 'notes'),
      blocks: raw
          .map((item) {
            final map = objectMap(item);
            return (time: field(map, 'time'), task: field(map, 'task'));
          })
          .toList(growable: false),
    );
    if (!plan.valid) throw const SheetException(SheetIssue.invalid);
    return plan;
  }

  final String title;
  final String date;
  final String venue;
  final String address;
  final String callTime;
  final String notes;
  final List<Block> blocks;

  bool get valid {
    final parsed = DateTime.tryParse(date);
    if (!RegExp(r'^20\d{2}-\d{2}-\d{2}$').hasMatch(date) ||
        parsed == null ||
        parsed.toIso8601String().substring(0, 10) != date ||
        !validText(title, 100) ||
        !validText(venue, 100) ||
        !validText(address, 180) ||
        notes.length > 500 ||
        !validTime(callTime) ||
        blocks.isEmpty ||
        blocks.length > 12) {
      return false;
    }
    var previous = callTime;
    for (final block in blocks) {
      if (!validTime(block.time) ||
          block.time.compareTo(previous) < 0 ||
          !validText(block.task, 100)) {
        return false;
      }
      previous = block.time;
    }
    return true;
  }

  Map<String, Object?> toJson() => {
    'title': title,
    'date': date,
    'venue': venue,
    'address': address,
    'callTime': callTime,
    'notes': notes,
    'blocks': blocks
        .map((item) => {'time': item.time, 'task': item.task})
        .toList(),
  };
}

class Published {
  const Published(this.revision, this.publishedAt, this.operation, this.plan);

  factory Published.fromJson(Map<String, Object?> json) => Published(
    field(json, 'revision'),
    field(json, 'publishedAt'),
    field(json, 'operation'),
    CallPlan.fromJson(objectMap(json['plan'])),
  );

  final String revision;
  final String publishedAt;
  final String operation;
  final CallPlan plan;

  Map<String, Object?> toJson() => {
    'revision': revision,
    'publishedAt': publishedAt,
    'operation': operation,
    'plan': plan.toJson(),
  };
}

class Draft {
  const Draft(this.baseRevision, this.operation, this.plan);

  factory Draft.fromJson(Map<String, Object?> json) => Draft(
    field(json, 'baseRevision'),
    field(json, 'operation'),
    CallPlan.fromJson(objectMap(json['plan'])),
  );

  factory Draft.start(String revision, CallPlan plan) {
    final random = Random.secure();
    return Draft(
      revision,
      List.generate(
        16,
        (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ).join(),
      plan,
    );
  }

  final String baseRevision;
  final String operation;
  final CallPlan plan;

  Map<String, Object?> toJson() => {
    'baseRevision': baseRevision,
    'operation': operation,
    'plan': plan.toJson(),
  };
}

Map<String, Object?> objectMap(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const SheetException(SheetIssue.invalid);
}

String field(Map<String, Object?> value, String key) {
  if (value[key] case final String text) return text;
  throw const SheetException(SheetIssue.invalid);
}

bool validText(String value, int max) =>
    value.trim().isNotEmpty && value.trim().length <= max;
bool validTime(String value) =>
    RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(value);
bool validToken(String value) =>
    RegExp(r'^[A-Za-z0-9_-]{24,128}$').hasMatch(value);
