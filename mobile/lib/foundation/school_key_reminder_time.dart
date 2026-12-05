import 'platform.dart';

class SchoolKeyReminderTime {
  SchoolKeyReminderTime(this.platform, this.account, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final FoundationPlatform platform;
  final String account;
  final DateTime Function() _now;
  String get storage => 'school-key-reminder:$account';

  Future<void> smsSent(int retryAfter) async {
    try {
      await platform.save(
        storage,
        _now()
            .add(Duration(seconds: retryAfter > 180 ? retryAfter : 180))
            .millisecondsSinceEpoch
            .toString(),
      );
    } on Exception catch (_) {}
  }

  Future<int> read() async {
    final saved = int.tryParse(await platform.load(storage) ?? '');
    if (saved != null && saved > 0) return saved;
    final next = _now().add(const Duration(minutes: 3)).millisecondsSinceEpoch;
    await platform.save(storage, next.toString());
    return next;
  }
}
