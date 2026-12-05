import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/dorm.dart';
import 'package:wust_wiki/dorm_service.dart';
import 'package:wust_wiki/geetest_verification.dart';

const proofData = {
  'lot_number': 'synthetic-lot',
  'captcha_output': 'synthetic-output',
  'pass_token': 'synthetic-token',
  'gen_time': '1234567890',
};

class FakeDormService extends DormService {
  bool enabled = true, closed = false;
  int queries = 0;
  GeeTestProof? received;
  Completer<DormResult>? pending;
  @override
  Future<GeeTestChallenge?> challenge() async =>
      enabled ? GeeTestChallenge('00000000000000000000000000000000') : null;
  @override
  Future<DormResult> query(
    String area,
    String room, {
    GeeTestProof? proof,
  }) async {
    queries++;
    received = proof;
    return pending?.future ??
        Future.value(DormResult(area, room, 'standard_4', 4));
  }

  @override
  void close() {
    closed = true;
    super.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  var viewId = -1;
  setUp(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      if (call.method == 'create') {
        viewId = (call.arguments as Map)['id'] as int;
        messenger.setMockMethodCallHandler(
          MethodChannel('wiki/human-verification/$viewId'),
          (_) async => null,
        );
        return 1;
      }
      if (call.method == 'resize') {
        final args = call.arguments as Map;
        return {'width': args['width'], 'height': args['height']};
      }
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    if (viewId >= 0)
      messenger.setMockMethodCallHandler(
        MethodChannel('wiki/human-verification/$viewId'),
        null,
      );
  });

  Future<void> submit(
    WidgetTester tester,
    FakeDormService service, {
    DormVerifier? verify,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DormPage(serviceFactory: () => service, verify: verify),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '301');
    await tester.tap(find.text('查询寝室'));
    await tester.pumpAndSettle();
  }

  Future<void> event(WidgetTester tester, Map<String, dynamic> data) async {
    tester.binding.channelBuffers.push(
      'wiki/human-verification/$viewId',
      const StandardMethodCodec().encodeMethodCall(MethodCall('event', data)),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  testWidgets('验证区域独立展示并使用手机可用高度', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 740);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await submit(tester, FakeDormService());
    expect(tester.getSize(find.byType(AndroidView)).height, greaterThan(450));
    expect(find.text('安全验证'), findsOneWidget);
    final params =
        tester.widget<AndroidView>(find.byType(AndroidView)).creationParams
            as Map;
    expect(params.keys, containsAll(['captchaId', 'dark']));
    expect(params.containsKey('room'), false);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('验证失败保留组件继续操作，成功凭据只提交一次', (tester) async {
    final service = FakeDormService();
    await submit(tester, service);
    await event(tester, {'state': 'ready'});
    await event(tester, {'state': 'failure'});
    expect(find.byType(AndroidView), findsOneWidget);
    expect(find.text('验证未通过，请重试'), findsOneWidget);
    expect(service.queries, 0);
    await event(tester, {'state': 'verified', 'validation': proofData});
    expect(find.byType(AndroidView), findsNothing);
    expect(service.queries, 1);
    expect(service.received?.toJson(), proofData);
    expect(find.textContaining('标准四人寝'), findsOneWidget);
    expect(service.closed, true);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('取消验证不发查询，保留寝室输入', (tester) async {
    final service = FakeDormService();
    await submit(tester, service);
    await tester.tap(find.byTooltip('取消验证'));
    await tester.pumpAndSettle();
    expect(service.queries, 0);
    expect(service.closed, true);
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      '301',
    );
    expect(find.text('查询寝室'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final systemBack in [false, true]) {
    testWidgets('${systemBack ? '系统返回' : '关闭按钮'}退场期间忽略迟到的验证成功', (tester) async {
      final service = FakeDormService();
      await submit(tester, service);
      if (systemBack) {
        await tester.binding.handlePopRoute();
      } else {
        await tester.tap(find.byTooltip('取消验证'));
      }
      await tester.pump();
      await event(tester, {'state': 'verified', 'validation': proofData});
      expect(service.queries, 0);
      expect(find.text('查询寝室'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('组件加载失败可独立重载，输入和查询目标保持不变', (tester) async {
    final service = FakeDormService();
    await submit(tester, service);
    final first = viewId;
    await event(tester, {'state': 'error'});
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(viewId, isNot(first));
    expect(service.queries, 0);
    await event(tester, {'state': 'ready'});
    await event(tester, {'state': 'verified', 'validation': proofData});
    expect(service.queries, 1);
    expect(find.textContaining('A 区 · 301'), findsOneWidget);
    messenger.setMockMethodCallHandler(
      MethodChannel('wiki/human-verification/$first'),
      null,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('关闭查询后迟到的验证结果不提交', (tester) async {
    final service = FakeDormService();
    final pending = Completer<GeeTestProof?>();
    await submit(tester, service, verify: (_, _) => pending.future);
    await tester.tap(find.text('取消查询'));
    await tester.pumpAndSettle();
    pending.complete(GeeTestProof.fromJson(proofData));
    await tester.pumpAndSettle();
    expect(service.queries, 0);
    expect(service.closed, true);
    expect(find.textContaining('标准四人寝'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('服务未开启验证时直接查询，取消在途请求不显示迟到结果', (tester) async {
    final service = FakeDormService()
      ..enabled = false
      ..pending = Completer<DormResult>();
    await submit(
      tester,
      service,
      verify: (_, _) => throw StateError('Should not open verification'),
    );
    expect(find.byType(AndroidView), findsNothing);
    expect(service.queries, 1);
    await tester.tap(find.text('取消查询'));
    service.pending!.complete(const DormResult('A', '301', 'standard_4', 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('标准四人寝'), findsNothing);
    expect(service.closed, true);
    await tester.pumpWidget(const SizedBox());
  });
}
