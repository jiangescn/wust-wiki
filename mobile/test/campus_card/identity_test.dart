import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/academic.dart';
import 'package:wust_wiki/campus_card/identity_adapter.dart';
import 'package:wust_wiki/campus_card/page.dart';
import 'package:wust_wiki/foundation/academic_parsers.dart';
import 'package:wust_wiki/home_layout.dart';
import 'package:wust_wiki/native_pages.dart';
import 'package:wust_wiki/navigation_catalog.dart';

import 'client_test.dart' show failure;

class StudentStore extends AcademicStore {
  StudentStore({String session = 'local'}) {
    token = session;
  }
  String owner = 'school-owner-hash';
  @override
  String get courseOwner => owner;
  bool pending = false;
  int reads = 0, recoveries = 0;
  @override
  bool get canRecoverLocal => pending;
  @override
  Future<void> init() async {
    initialized = true;
  }

  @override
  Future<void> recoverSavedLogin() async {
    recoveries++;
    pending = false;
    token = 'local';
  }

  void changeOwner() {
    owner = 'new-school-owner';
    notifyListeners();
  }

  Future<Json> Function() read = () async => student();
  @override
  Future<Json> queryService(String resource, {Json options = const {}}) async {
    expect(resource, 'student');
    expect(options, isEmpty);
    reads++;
    return read();
  }
}

Json student([String id = '0000123456']) {
  final cells = List.generate(50, (_) => List.filled(5, '示例'));
  cells[2] = ['院系：测试学院', '专业：某专业', '年级', '班级：测试班', '学号：$id'];
  final rows = cells
      .map((row) => '<tr><td>${row.join('</td><td>')}</td></tr>')
      .join();
  return parseAcademicStudent('<table id="xjkpTable">$rows</table>');
}

void main() {
  test('学号来自真实学籍表解析结果，保留前导零，不使用本机所有者哈希', () async {
    final store = StudentStore(session: '')..pending = true;
    addTearDown(store.dispose);
    expect(await campusCardIdentity(store), '0000123456');
    expect(store.recoveries, 1);
    expect(store.reads, 1);
  });
  test('无学校会话、身份缺失或重复时不推测学号', () async {
    final store = StudentStore(session: '');
    addTearDown(store.dispose);
    await expectLater(
      campusCardIdentity(store),
      throwsA(failure('identity_required')),
    );
    expect(store.reads, 0);
    store.token = 'local';
    for (final response in <Json>[
      {'username': '00123', 'rows': []},
      {
        'rows': [...student()['rows'], ...student()['rows']],
      },
      student('123 456'),
    ]) {
      store.read = () async => response;
      await expectLater(
        campusCardIdentity(store),
        throwsA(failure('identity_required')),
      );
    }
  });
  test('读取学籍期间切换同为 local 的账号会终止旧请求', () async {
    final store = StudentStore();
    addTearDown(store.dispose);
    store.read = () async {
      store.changeOwner();
      return student();
    };
    await expectLater(campusCardIdentity(store), throwsA(failure('cancelled')));
  });
  testWidgets('生产入口无会话时只读取学籍对应的一卡通凭据，不读取学校密码或路由账号', (t) async {
    final store = StudentStore();
    addTearDown(store.dispose);
    final messenger = t.binding.defaultBinaryMessenger;
    final keys = <String>[];
    messenger.setMockMethodCallHandler(platform, (call) async {
      expect(call.method, 'foundationCapability');
      final args = call.arguments as Map;
      expect(args['operation'], 'load');
      keys.add(args['key']);
      return <String, dynamic>{};
    });
    addTearDown(() => messenger.setMockMethodCallHandler(platform, null));
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(home: Scaffold(key: key)));
    final route = openNative(
      key.currentContext!,
      store,
      '/services/campus-card?studentId=other',
      '一卡通',
      selectTab: (_) {},
    );
    await t.pumpAndSettle();
    expect(store.reads, 1);
    expect(keys, [
      'campus-card:remember:0000123456',
      'campus-card:blocked:0000123456',
      'campus-card:session:0000123456',
      'campus-card:password:0000123456',
    ]);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('学号 000••••456'), findsOneWidget);
    expect(find.textContaining('other'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    await route;
  });
  testWidgets('生活工具、新旧路径与自定义底栏共用一个入口，未登录不允许填卡密码', (t) async {
    final card = homeTools[HomePanel.life]!.singleWhere(
      (e) => e.label == '一卡通',
    );
    expect(card.path, '/services/campus-card');
    expect(
      DockOrder.restore(['home', '/services/electricity', card.path]).ids,
      ['home', card.path],
    );
    final store = StudentStore(session: '');
    addTearDown(store.dispose);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(home: Scaffold(key: key)));
    for (final path in [card.path, '/services/electricity']) {
      final route = openNative(
        key.currentContext!,
        store,
        '$path?studentId=other',
        card.label,
        selectTab: (_) => fail('unrelated page'),
      );
      await t.pumpAndSettle();
      expect(find.byType(CampusCardQueryPage), findsOneWidget);
      expect(find.text('登录学校账号'), findsOneWidget);
      expect(find.textContaining('other'), findsNothing);
      expect(find.byType(TextField), findsNothing);
      await t.pageBack();
      await t.pumpAndSettle();
      await route;
    }
    expect(store.reads, 0);
  });
}
