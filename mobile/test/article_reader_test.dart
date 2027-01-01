import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/article_reader.dart';
import 'package:wust_wiki/dorm.dart';
import 'package:wust_wiki/expressive.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/wiki_motion.dart';
import 'package:wust_wiki/wiki_page.dart';

// Drive Flutter's half of the reader protocol without a real Android WebView.
// The packaged HTML and its actual animations are checked by qa-offline-reader.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <int, List<MethodCall>>{};

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') {
        expect(call.arguments['viewType'], 'wiki/article');
        final id = call.arguments['id'] as int;
        calls[id] = [];
        messenger.setMockMethodCallHandler(MethodChannel('wiki/article/$id'), (
          event,
        ) async {
          calls[id]!.add(event);
          return null;
        });
        return id + 1;
      }
      if (call.method == 'resize') {
        return {
          'width': call.arguments['width'],
          'height': call.arguments['height'],
        };
      }
      return null;
    });
  });

  tearDown(() {
    for (final id in calls.keys) {
      messenger.setMockMethodCallHandler(
        MethodChannel('wiki/article/$id'),
        null,
      );
    }
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
  });

  Future<void> receive(int id, String method, [String? argument]) =>
      messenger.handlePlatformMessage(
        'wiki/article/$id',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, argument),
        ),
        null,
      );

  // A pushed link creates a second platform view. Complete that view's
  // handshake too, just as the Android reader would before settling.
  Future<void> finishLinkedReader(WidgetTester tester, int previous) async {
    for (var frame = 0; frame < 12 && calls.keys.last == previous; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    final next = calls.keys.last;
    expect(next, isNot(previous));
    expect(calls[next]!.single.method, 'start');
    await receive(next, 'prepared');
    await receive(next, 'ready');
  }

  Future<int> openPage(WidgetTester tester, String path) async {
    final store = AcademicStore();
    addTearDown(store.dispose);
    await tester.runAsync(() async => await nativeData);
    await tester.pumpWidget(
      MaterialApp(
        home: NativePage(
          store,
          path,
          '测试文章',
          selectTab: (_) => fail('不应离开文章栈'),
        ),
      ),
    );
    // Stop before either native lifecycle callback.
    final previous = calls.length;
    for (var i = 0; i < 6 && calls.length == previous; i++) {
      await tester.pump();
    }
    await tester.pump();
    final id = calls.keys.last;
    expect(calls[id]!.single.method, 'start');
    return id;
  }

  testWidgets('逐篇核对随包阅读入口，横屏、窄窗与放大字号共用同一个原生视图', (t) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final data = await t.runAsync(() => nativeData);
    // Dedicated pages and tabs are driven through their own route tests.
    const dedicated = {
      '/study/curriculum',
      '/study/grades',
      '/study/course-grade-stats',
      '/study/status',
      '/study/contest',
      '/life/nearby',
      '/navigation',
    };
    final paths = (data!['articles'] as Map).keys
        .cast<String>()
        .toSet()
        .difference(dedicated);
    expect(paths, isNotEmpty);
    for (final path in paths) {
      t.view.physicalSize = const Size(1280, 800);
      t.platformDispatcher.textScaleFactorTestValue = 1;
      final before = calls.length;
      final id = await openPage(t, path);
      await receive(id, 'prepared');
      await receive(id, 'ready');
      await t.pumpAndSettle();
      final reader = find.byType(ArticleReader);
      expect(t.widget<ArticleReader>(reader).path, path);
      final state = t.state(reader);
      for (final (size, scale) in [
        (const Size(900, 620), 1.0),
        (const Size(600, 960), 1.0),
        (const Size(1280, 800), 2.0),
        (const Size(1280, 800), 1.0),
      ]) {
        t.view.physicalSize = size;
        t.platformDispatcher.textScaleFactorTestValue = scale;
        await t.pumpAndSettle();
        expect(t.takeException(), isNull, reason: path);
        expect(
          t.getSize(find.byType(AndroidView)).width,
          inInclusiveRange(500, 864),
          reason: path,
        );
        expect(t.state(reader), same(state), reason: path);
      }
      expect(calls.length, before + 1, reason: path);
      expect(calls[id]!.map((c) => c.method), [
        'start',
        'playText',
      ], reason: path);
      await t.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('横屏阅读旁显示同栏文章，缩窄和还原只创建一次阅读器', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(1280, 800);
    addTearDown(t.view.resetDevicePixelRatio);
    addTearDown(t.view.resetPhysicalSize);
    final id = await openPage(t, '/campus/anti-fraud');
    await receive(id, 'prepared');
    await receive(id, 'ready');
    await t.pumpAndSettle();
    final article = find.byType(AndroidView);
    final link = find.text('学校简介');
    expect(t.getRect(article).right, lessThan(t.getRect(link).left));
    expect(t.getSize(article).width, lessThanOrEqualTo(864));
    t.view.physicalSize = const Size(600, 960);
    await t.pumpAndSettle();
    expect(link, findsNothing);
    t.view.physicalSize = const Size(1280, 800);
    await t.pumpAndSettle();
    expect(link, findsOneWidget);
    expect(calls.keys, [id]);
    expect(calls[id]!.where((c) => c.method == 'start'), hasLength(1));
    await t.tap(link);
    await finishLinkedReader(t, id);
    await t.pumpAndSettle();
    expect(t.widget<ArticleReader>(find.byType(ArticleReader)).path, '/campus');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(
      t.widget<ArticleReader>(find.byType(ArticleReader)).path,
      '/campus/anti-fraud',
    );
  });

  testWidgets('首帧沿用页面底色，不闪骨架屏，重复回调只揭示一次', (tester) async {
    final id = await openPage(tester, '/campus/anti-fraud');
    final reader = find.byType(ArticleReader);
    final view = find.byType(AndroidView);
    final cover = find.descendant(
      of: reader,
      matching: find.byType(ColoredBox),
    );
    expect(tester.getRect(cover.first), tester.getRect(view));
    final gate = find
        .ancestor(of: view, matching: find.byType(IgnorePointer))
        .first;
    expect(tester.widget<IgnorePointer>(gate).ignoring, isTrue);
    await receive(id, 'ready'); // Premature draw before layout is ignored.
    await receive(id, 'prepared');
    await receive(id, 'prepared');
    await tester.pump(const Duration(milliseconds: 510));
    expect(tester.getRect(cover.first), tester.getRect(view));
    expect(tester.widget<IgnorePointer>(gate).ignoring, isTrue);
    expect(find.byType(WikiSkeleton), findsNothing);
    expect(find.byType(ExpressiveLoader), findsNothing);
    expect(
      tester.widget<ColoredBox>(cover.first).color,
      Theme.of(tester.element(reader)).scaffoldBackgroundColor,
    );
    await receive(id, 'ready');
    await receive(id, 'ready');
    expect(calls[id]!.length, 2);
    await tester.pumpAndSettle();
    expect(tester.widget<IgnorePointer>(gate).ignoring, isFalse);
    expect(cover, findsNothing);
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ExpressiveLoader), findsNothing);
    expect(calls[id]!.map((call) => call.method), ['start', 'playText']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('连续切换文章没有骨架闪现，长等待才显示提示，正文出现后不再闪回', (t) async {
    final first = await openPage(t, '/campus/accommodation');
    await receive(first, 'prepared');
    await receive(first, 'ready');
    await t.pumpAndSettle();
    await t.pumpWidget(const SizedBox.shrink());
    final next = await openPage(t, '/campus/apps');
    final view = t.element(find.byType(AndroidView));
    for (final elapsed in [0, 150, 320, 70, 450]) {
      await t.pump(Duration(milliseconds: elapsed));
      expect(find.byType(WikiSkeleton), findsNothing);
      expect(find.byType(ExpressiveLoader), findsNothing);
      expect(t.element(find.byType(AndroidView)), same(view));
    }
    await t.pump(const Duration(milliseconds: 20));
    expect(find.byType(ExpressiveLoader), findsOneWidget);
    await receive(next, 'prepared');
    await receive(next, 'ready');
    await t.pumpAndSettle();
    expect(find.byType(WikiSkeleton), findsNothing);
    expect(find.byType(ExpressiveLoader), findsNothing);
    expect(calls[next]!.map((item) => item.method), ['start', 'playText']);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('滑入期间就开始排版，正文就绪后只播一次，转场结束才可点击', (t) async {
    await t.runAsync(() async => await nativeData);
    final navigator = GlobalKey<NavigatorState>();
    final links = <String>[];
    await t.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Scaffold()),
    );
    navigator.currentState!.push(
      WikiRoute(
        Scaffold(
          body: ArticleReader(path: '/campus/accommodation', open: links.add),
        ),
        false,
        hasSticker: true,
      ),
    );
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 16));
    }
    final id = calls.keys.single;
    expect(find.byType(WikiSkeleton), findsNothing);
    expect(find.byType(ExpressiveLoader), findsNothing);
    expect(calls[id]!.single.method, 'start');
    final view = find.byType(AndroidView);
    final pointer = find
        .ancestor(of: view, matching: find.byType(IgnorePointer))
        .first;
    expect(t.widget<IgnorePointer>(pointer).ignoring, isTrue);
    await receive(id, 'prepared');
    await receive(id, 'ready');
    await t.pump(const Duration(milliseconds: 90));
    expect(t.widget<IgnorePointer>(pointer).ignoring, isTrue);
    await receive(id, 'open', 'https://wiki.wustacm.com/tools/dorm');
    expect(links, isEmpty);
    await receive(id, 'ready');
    await t.pumpAndSettle();
    expect(t.widget<IgnorePointer>(pointer).ignoring, isFalse);
    expect(calls[id]!.map((item) => item.method), ['start', 'playText']);
    await receive(id, 'open', 'https://wiki.wustacm.com/tools/dorm');
    expect(links, hasLength(1));
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('加载失败后忽略迟到的就绪消息，保留原地重试', (tester) async {
    final id = await openPage(tester, '/campus/anti-fraud');
    await receive(id, 'prepared');
    await receive(id, 'error');
    await receive(id, 'ready');
    await tester.pumpAndSettle();
    await tester.tap(find.text('重新加载正文'));
    await tester.pumpAndSettle();
    expect(calls[id]!.last.method, 'retry');
    await receive(id, 'ready');
    await tester.pump(const Duration(milliseconds: 510));
    expect(find.byType(WikiSkeleton), findsNothing);
    expect(find.byType(ExpressiveLoader), findsNothing);
    await receive(id, 'prepared');
    await receive(id, 'ready');
    await tester.pumpAndSettle();
    expect(calls[id]!.map((call) => call.method), [
      'start',
      'playText',
      'retry',
      'playText',
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  for (final (source, link, destination) in [
    ('/campus/accommodation', '/tools/dorm', '/tools/dorm'),
    (
      '/campus/major',
      '/images/campus/huangjiahu-campus-map.jpg',
      '/images/campus/huangjiahu-campus-map.jpg',
    ),
    ('/changelog', '/study/labs', '/coder'),
  ]) {
    testWidgets('从 $source 打开 $link 并返回同一个阅读器', (tester) async {
      final id = await openPage(tester, source);
      await receive(id, 'prepared');
      await receive(id, 'ready');
      await tester.pumpAndSettle();
      final original = tester.state(find.byType(ArticleReader));
      await receive(id, 'open', 'https://wiki.wustacm.com$link');
      if (destination != '/tools/dorm') await finishLinkedReader(tester, id);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NativePage>(find.byType(NativePage)).path,
        destination,
      );
      if (destination == '/tools/dorm') {
        expect(find.byType(DormPage), findsOneWidget);
        expect(calls.length, 1);
      } else {
        expect(
          tester.widget<ArticleReader>(find.byType(ArticleReader)).path,
          destination,
        );
        expect(calls.length, 2);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(ArticleReader)), same(original));
      expect(calls[id]!.map((call) => call.method), ['start', 'playText']);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
