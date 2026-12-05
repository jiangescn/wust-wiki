import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/foundation/school_key_reminder_time.dart';
import 'auth_test.dart' show MemoryPlatform;

void main() {
  test('短信成功后至少三分钟提醒，重建对象后保持原时间', () async {
    final platform = MemoryPlatform();
    var now = DateTime(2026, 12, 5, 12);
    final timing = SchoolKeyReminderTime(platform, 'one', now: () => now);
    await timing.smsSent(60);
    final expected = now.add(const Duration(minutes: 3)).millisecondsSinceEpoch;
    now = now.add(const Duration(minutes: 1));
    expect(
      await SchoolKeyReminderTime(platform, 'one', now: () => now).read(),
      expected,
    );
  });

  test('学校返回更长冷却时延长提醒，再次成功发短信重新计时', () async {
    final platform = MemoryPlatform();
    var now = DateTime(2026, 12, 5, 12);
    final timing = SchoolKeyReminderTime(platform, 'one', now: () => now);
    await timing.smsSent(600);
    expect(
      await timing.read(),
      now.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
    );
    now = now.add(const Duration(minutes: 11));
    await timing.smsSent(120);
    expect(
      await timing.read(),
      now.add(const Duration(minutes: 3)).millisecondsSinceEpoch,
    );
  });

  test('按账号隔离，无旧记录时从当前使用开始等待三分钟', () async {
    final platform = MemoryPlatform();
    var now = DateTime(2026, 12, 5, 12);
    final first = await SchoolKeyReminderTime(
      platform,
      'one',
      now: () => now,
    ).read();
    now = now.add(const Duration(minutes: 1));
    final second = await SchoolKeyReminderTime(
      platform,
      'two',
      now: () => now,
    ).read();
    expect(second - first, const Duration(minutes: 1).inMilliseconds);
    expect(
      await SchoolKeyReminderTime(platform, 'one', now: () => now).read(),
      first,
    );
  });
}
