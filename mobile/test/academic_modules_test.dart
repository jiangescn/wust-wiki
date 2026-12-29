import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic/exam_cache.dart';
import 'package:wust_wiki/academic/laundry_preferences.dart';
import 'package:wust_wiki/academic/models.dart';
import 'package:wust_wiki/laundry_follow.dart';

void main() {
  test('默认考试并发只请求一次，过期或时钟回拨后不再命中', () async {
    var now = DateTime.utc(2026, 12, 29);
    final cache = ExamCache(() => now);
    final pending = Completer<Json>();
    var calls = 0;
    final completions = <bool>[];
    Future<Json> load() => cache.load(() {
      calls++;
      return pending.future;
    }, onComplete: completions.add);
    final requests = List.generate(20, (_) => load());
    expect(calls, 1);
    expect(requests.toSet(), hasLength(1));
    expect(cache.current, isNull);
    final data = <String, dynamic>{'rows': <Json>[]};
    pending.complete(data);
    await Future.wait(requests);
    expect(completions, [false]);
    expect(cache.current, same(data));
    final start = now;
    now = start.add(const Duration(minutes: 15));
    expect(cache.current, isNull);
    now = start.subtract(const Duration(seconds: 1));
    expect(cache.current, isNull);
  });

  test('切换账号后旧考试先返回，不会覆盖或提前结束新请求', () async {
    final cache = ExamCache(DateTime.now);
    final old = Completer<Json>(), current = Completer<Json>();
    final completions = <bool>[];
    final earlier = cache.load(() => old.future, onComplete: completions.add);
    cache.clear();
    final newer = cache.load(() => current.future, onComplete: completions.add);
    old.complete({'rows': <Json>[]});
    await earlier;
    expect(cache.loading, isTrue);
    expect(cache.schedule, isNull);
    expect(completions, isEmpty);
    current.complete({'rows': <Json>[]});
    await newer;
    expect(cache.loading, isFalse);
    expect(cache.schedule, isEmpty);
    expect(completions, [false]);
  });

  test('洗衣关注串行保存，失败不污染下一次写入，旧格式仍可恢复', () async {
    final writes = <Json>[];
    final first = Completer<void>();
    var notifications = 0;
    final prefs = LaundryPreferences((data) async {
      writes.add(data);
      if (writes.length == 1) await first.future;
    }, () => notifications++);
    const existing = LaundryFollow(shopId: 'a', shopName: '洗衣点甲');
    const added = LaundryFollow(shopId: 'b', shopName: '洗衣点乙');
    prefs.restore({
      'laundryFollows': jsonEncode([existing.toJson(), existing.toJson()]),
      'laundryInventory': '{',
      'laundryShopId': 'a',
      'laundryShopName': '洗衣点甲',
    });
    expect(prefs.follows, hasLength(1));
    expect(prefs.shop?.filter, '');
    final removal = prefs.removeLaundryFollow(existing.id);
    final failure = expectLater(removal, throwsA(isA<Exception>()));
    final addition = prefs.addLaundryFollow(added);
    await Future<void>.delayed(Duration.zero);
    expect(writes, hasLength(1));
    first.completeError(Exception('模拟写入失败'));
    await failure;
    await addition;
    expect(writes, hasLength(2));
    expect(jsonDecode(writes.last['laundryFollows']), [
      existing.toJson(),
      added.toJson(),
    ]);
    expect(notifications, 1);
  });
}
