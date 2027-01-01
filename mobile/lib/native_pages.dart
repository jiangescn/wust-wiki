import 'package:flutter/material.dart';

import 'academic/controller.dart' show AcademicController;
import 'academic/login.dart' show requestAcademicLogin;
import 'academic/query_page.dart';
import 'archive_motion.dart';
import 'article_reader.dart';
import 'blog_surface.dart';
import 'campus_card/page.dart';
import 'campus_directory.dart';
import 'countdown.dart';
import 'course_grade_stats_page.dart';
import 'delayed_loading.dart';
import 'dorm.dart';
import 'expressive.dart';
import 'foundation/api.dart';
import 'foundation_resource_page.dart';
import 'foundation_service_page.dart';
import 'json_types.dart';
import 'native_channel.dart';
import 'native_data.dart';
import 'navigation/keys.dart' show currentToolPath;
import 'navigation_directory.dart';
import 'responsive_layout.dart';
import 'tools/campus_times.dart';
import 'tools/manual_gpa.dart';
import 'tools/nearby.dart';
import 'tools/study_directory.dart';
import 'wiki_page.dart';

Future<void> openNative(
  BuildContext context,
  AcademicController store,
  String path,
  String title, {
  required ValueChanged<WikiTab> selectTab,
  WikiPageMark? mark,
  CardViewMemory? cardMemory,
}) async {
  final uri = Uri.parse(path);
  if (uri.hasScheme && uri.scheme != 'https' && uri.scheme != 'http') return;
  if ((uri.hasScheme && uri.host != 'wiki.wustacm.com') ||
      uri.path.startsWith('/files/')) {
    final url = Uri.parse('https://wiki.wustacm.com')
        .resolveUri(uri)
        .toString();
    final ok = await platform.invokeMethod<bool>('external', url);
    if (ok != true && context.mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('手机上没有能打开此链接的应用。')));
    return;
  }
  final route = uri.path.replaceFirst(RegExp(r'/$'), '');
  final p = switch (route) {
    '/study/clubs' || '/study/labs' => '/coder',
    _ => currentToolPath(route),
  };
  if (p == '/tools/countdown' && ModalRoute.of(context)?.isCurrent == false)
    return;
  final tab = const {
    '': WikiTab.home,
    '/study/curriculum': WikiTab.schedule,
    '/study/calendar': WikiTab.schedule,
    '/articles': WikiTab.campus,
  }[p];
  if (tab != null) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    selectTab(tab);
    return;
  }
  final resource = schoolResourceFor(p);
  final localOnly =
      resource != null && SchoolResources.requiresSchoolLogin(resource);
  if (localOnly || p == '/study/grades') {
    await store.init();
    if (!context.mounted) return;
    if (store.localAvailable &&
        !store.canRecoverLocal &&
        (localOnly ? !store.hasLocalAccess : store.needsLogin)) {
      if (!await requestAcademicLogin(context, store, localOnly: localOnly) ||
          !context.mounted ||
          ModalRoute.of(context)?.isCurrent == false)
        return;
    }
  }
  final page = p == '/study/status' || p == '/services/training-plan'
      ? FoundationServicePage(
          store: store,
          resource: 'training-plan',
          title: '我的培养方案',
          mark: mark,
          allPlans: (_) => NativePage(
            store,
            '/study/status',
            '所有培养方案',
            selectTab: selectTab,
          ),
        )
      : p == '/services/campus-card'
      ? CampusCardQueryPage(store: store, mark: mark, memory: cardMemory)
      : resource != null
      ? FoundationResourcePage(store, resource, title, mark: mark)
      : p == '/study/grades'
      ? AcademicQuery(store, 'grades', mark: mark)
      : p == '/study/course-grade-stats'
      ? CourseGradeStatsPage(store: store, mark: mark)
      : p == '/tools/gpa' || p == '/study/gpa'
      ? AcademicQuery(
          store,
          'gpa',
          mark: mark,
          manualGpa: (_) =>
              NativePage(store, p, '从零开始计算', selectTab: selectTab),
        )
      : p == '/tools/countdown'
      ? CountdownPage(mark: mark, store: store)
      : NativePage(store, p, title, selectTab: selectTab, mark: mark);
  if (context.mounted)
    await Navigator.of(context).push(
      WikiRoute(
        page,
        MediaQuery.disableAnimationsOf(context),
        hasSticker: mark != null,
      ),
    );
}

class NativePage extends StatefulWidget {
  final AcademicController store;
  final String path, title;
  final WikiPageMark? mark;
  final ValueChanged<WikiTab> selectTab;
  const NativePage(
    this.store,
    this.path,
    this.title, {
    required this.selectTab,
    this.mark,
    super.key,
  });
  @override
  State<NativePage> createState() => _NativeState();
}

class _NativeState extends State<NativePage> {
  final searchText = TextEditingController();
  @override
  void dispose() {
    searchText.dispose();
    super.dispose();
  }

  void open(String path, String title) => openNative(
    context,
    widget.store,
    path,
    title,
    selectTab: widget.selectTab,
  );
  Widget body(Json d) {
    switch (widget.path) {
      case '/tools/dorm':
        return const DormPage();
      case '/tools/times':
        return ListenableBuilder(
          listenable: widget.store,
          builder: (_, _) => CampusTimes(
            d,
            campus: widget.store.campus,
            saveCampus: widget.store.saveCampus,
          ),
        );
      case '/tools/gpa':
      case '/study/gpa':
        return const ManualGpa();
      case '/tools/contests':
      case '/study/contest':
      case '/study/status':
        return StudyDirectory(d, widget.path, open: open);
      case '/navigation':
        return WikiNavigationDirectory(
          data: d,
          controller: searchText,
          onOpen: open,
        );
      case '/life/nearby':
        return NearbyPlaces(d);
    }
    final path = widget.path == '/previews/example'
        ? '/blog-components'
        : widget.path;
    if (!path.startsWith('/images/') && !d['articles'].containsKey(path))
      return const Center(child: ArchiveText('此条目暂无内容'));
    final reader = ArticleReader(
      path: path,
      open: (url) {
        final uri = Uri.parse(url);
        final title = switch (uri.path) {
          '/tools/dorm' => '查宿舍',
          '/study/labs' || '/study/clubs' => '武科大俱乐部',
          final path when path.startsWith('/images/') => '查看原图',
          _ => d['articles'][uri.path]?['title'] ?? widget.title,
        };
        open(url, title);
      },
    );
    if (path.startsWith('/images/')) return reader;
    return CampusArticleLayout(
      path: path,
      articles: d['articles'] as Json,
      onOpen: open,
      reader: reader,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: WikiPageTitle(widget.title, mark: widget.mark)),
    body: SafeArea(
      child: FutureBuilder<Json>(
        future: nativeData,
        builder: (context, s) => s.hasData
            ? WikiPageWidth(
                maxWidth:
                    widget.path == '/life/nearby' ||
                        widget.path.startsWith('/images/')
                    ? double.infinity
                    : widget.path == '/tools/dorm' &&
                          WikiPageWidth.tablet(context)
                    ? 980
                    : WikiPageWidth.results(context),
                child: ArchiveBatch(revision: s.data, child: body(s.data!)),
              )
            : s.hasError
            ? const Center(child: ArchiveText('随包数据读取失败'))
            : const DelayedLoading(child: Center(child: ExpressiveLoader())),
      ),
    ),
  );
}
