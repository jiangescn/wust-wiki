import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/archive_motion.dart';
import 'package:wust_wiki/balanced_text.dart';
import 'package:wust_wiki/blog_surface.dart';
import 'package:wust_wiki/navigation_catalog.dart';
import 'package:wust_wiki/tab_deck.dart';
import 'package:wust_wiki/wiki_style.dart';

Finder clipOf(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(ArchiveReveal));

ArchiveRevealRender reveal(WidgetTester tester, String label) =>
    tester.renderObject<ArchiveRevealRender>(clipOf(label));

void expectPartial(ArchiveRevealRender r) {
  expect(r.viewport.left, 0);
  expect(r.viewport.height, r.size.height);
  expect(r.viewport.width, inExclusiveRange(0, r.size.width));
}

void main() {
  for (final look in WikiLook.values) {
    testWidgets('$look 底栏首次进入、回到已缓存标签都从左向右显示文字', (t) async {
      final tab = ValueNotifier(WikiTab.home);
      final deck = GlobalKey<WikiTabDeckState>();
      addTearDown(tab.dispose);
      await t.pumpWidget(
        MaterialApp(
          home: WikiStyle(
            look: look,
            child: Scaffold(
              body: ValueListenableBuilder(
                valueListenable: tab,
                builder: (_, selected, _) => WikiTabDeck(
                  key: deck,
                  selected: selected,
                  page: (page) => ContentReveal.sequence(
                    ArchivePart.staggered(
                      0,
                      child: Center(child: BalancedText('${page.title}的内容')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      final home = reveal(t, '首页的内容');
      for (final next in [WikiTab.campus, WikiTab.home, WikiTab.campus]) {
        tab.value = next;
        await t.pump();
        await t.pump(const Duration(milliseconds: 62));
        final r = reveal(t, '${next.title}的内容');
        if (next == WikiTab.home) expect(r, same(home));
        expectPartial(r);
        final width = r.viewport.width;
        final layouts = r.debugLayoutCount;
        await t.pump(const Duration(milliseconds: 55));
        expect(r.viewport.width, greaterThan(width));
        expect(r.debugLayoutCount, layouts);
        await t.pumpAndSettle();
        expect(r.progress, 1);
      }
      // Scrubbing to a retained pane must expose its existing painted
      // content, including after release. It is not a new tap.
      deck.currentState!.scrub(2.4);
      await t.pump();
      expect(reveal(t, '课表的内容').progress, 1);
      deck.currentState!.finish(2, 0);
      tab.value = WikiTab.schedule;
      await t.pump();
      await t.pump(const Duration(milliseconds: 80));
      expect(reveal(t, '课表的内容').progress, 1);
      await t.pumpAndSettle();
    });
  }

  testWidgets('延迟结果到达后独立展开，文字第一帧可点并且不按整行宽度裁切', (t) async {
    var taps = 0;
    Future<void> show(bool ready) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ArchiveBatch(
            child: ready
                ? ArchiveBatch(
                    playOnMount: true,
                    child: SizedBox(
                      width: 760,
                      child: GestureDetector(
                        onTap: () => taps++,
                        child: const ArchiveText('查询'),
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await show(false);
    await t.pumpAndSettle();
    await show(true);
    final title = reveal(t, '查询');
    expect(title.progress, 0);
    expect(title.size.width, lessThan(200));
    expect(find.text('查询').hitTestable(), findsOneWidget);
    await t.tap(find.text('查询'));
    expect(taps, 1);
    await t.pump(const Duration(milliseconds: 90));
    expectPartial(title);
    await t.pumpAndSettle();
  });

  testWidgets('一次刷新共用时钟，滚动、输入和相同数据重建不重播', (t) async {
    final scroll = ScrollController();
    final search = TextEditingController();
    addTearDown(scroll.dispose);
    addTearDown(search.dispose);
    Future<void> show(int version) => t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ContentReveal.sequence(
            Column(
              children: [
                TextField(controller: search),
                Expanded(
                  child: ListView.builder(
                    controller: scroll,
                    itemCount: 200,
                    itemExtent: 56,
                    itemBuilder: (_, i) => ArchivePart.staggered(
                      i,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ArchiveText('第 $i 条记录'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            revision: version,
          ),
        ),
      ),
    );
    await show(1);
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '课程内容');
    final field = t.state<EditableTextState>(find.byType(EditableText));
    scroll.jumpTo(56 * 40);
    await t.pump();
    expect(reveal(t, '第 40 条记录').progress, 1);
    await show(1);
    await t.pump(const Duration(milliseconds: 60));
    expect(reveal(t, '第 40 条记录').progress, 1);
    await show(2);
    await t.pump(const Duration(milliseconds: 150));
    final first = reveal(t, '第 40 条记录');
    expectPartial(first);
    expect(reveal(t, '第 41 条记录').animation, same(first.animation));
    expect(field, same(t.state<EditableTextState>(find.byType(EditableText))));
    expect(field.widget.focusNode.hasFocus, isTrue);
    expect(search.text, '课程内容');
    expect(scroll.offset, 56 * 40);
    await t.pumpAndSettle();
    expect(first.progress, 1);
  });

  testWidgets('系统减少动态、应用关闭和分场景关闭时直接显示结果', (t) async {
    for (final (disabled, design) in [
      (true, const WikiDesign()),
      (false, const WikiDesign(motion: MotionChoice.off)),
      (
        false,
        const WikiDesign(
          transitions: MotionPreferences(
            scenes: {MotionScene.pages: PageEffect.none},
          ),
        ),
      ),
    ]) {
      for (final revision in [1, 2]) {
        await t.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: disabled),
              child: WikiStyle(
                look: WikiLook.liquid,
                design: design,
                child: ContentReveal.sequence(
                  const BalancedText('本周课程'),
                  revision: revision,
                ),
              ),
            ),
          ),
        );
        expect(find.text('本周课程'), findsOneWidget);
        expect(clipOf('本周课程'), findsNothing);
      }
    }
  });
}
