import 'package:flutter/material.dart';

import '../academic/dashboard_source.dart';
import '../academic/login.dart' show AcademicLoginPage;
import '../app_update.dart';
import '../archive_motion.dart';
import '../balanced_text.dart';
import '../blog_surface.dart';
import '../dashboard/section.dart';
import '../design_editor.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../school_key_page.dart';
import '../school_operation_status.dart';
import '../wiki_motion.dart';
import '../wiki_page.dart';
import '../wiki_settings.dart';
import '../wiki_style.dart';
import 'account_card.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({
    super.key,
    required this.store,
    required this.updater,
    required this.appearance,
    required this.loggingIn,
    required this.login,
    required this.closeLogin,
    required this.open,
    required this.openSettings,
    required this.mark,
    required this.controller,
    required this.bottomSpace,
  });
  final ProfileSource store;
  final WikiUpdater updater;
  final WikiAppearance? appearance;
  final bool loggingIn;
  final VoidCallback login, closeLogin, openSettings;
  final ValueChanged<Entry> open;
  final WikiPageMark Function(Entry) mark;
  final ScrollController controller;
  final double bottomSpace;
  Future<void> _editDesign(
    BuildContext context,
    WikiAppearance appearance,
  ) async {
    final original = appearance.design;
    final courses =
        store.displayedLessons
            .map((l) => l.name)
            .where((n) => n.trim().isNotEmpty)
            .toSet()
            .toList()
          ..sort();
    final result = await Navigator.of(context).push<WikiDesign>(
      MaterialPageRoute(
        builder: (context) => DesignEditor(
          initial: original,
          lowPerformance: appearance.lowPerformance,
          layout: store.homeLayout,
          systemSeed: appearance.seed,
          systemColor:
              !appearance.classicStyle &&
              appearance.systemColor &&
              appearance.hasSystemColor,
          courses: courses,
        ),
      ),
    );
    if (!context.mounted || result == null) return;
    await appearance.change(
      design: result,
      systemColor: result.seed != original.seed ? false : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final classic = WikiStyle.classic(context);
    final profileSettings = WikiPageWidth.tablet(context) ? appearance : null;
    final children = <Widget>[
      ContentReveal.grouped(
        ProfileAccountCard(store: store, login: login),
        revision: store.loggedIn,
      ),
      const SizedBox(height: 16),
      ContentReveal.grouped(
        ExpressiveList(
          children: [
            if (store.loggedIn) ...[
              WikiMenuTile(
                leading: mark(_studentEntry),
                label: '学籍信息',
                onTap: () => open(_studentEntry),
              ),
            ],
            if (const bool.fromEnvironment('WIKI_UX_PREVIEW'))
              const ListTile(
                title: ArchiveText('Wiki 体验版'),
                subtitle: ArchiveText('独立安装，不接收正式版更新'),
              )
            else
              AppUpdateTile(updater),
            if (store.localAvailable && store.token == 'local') ...[
              ListTile(
                leading: const BlogIcon(Icons.key_outlined),
                title: const BalancedText('本机免密登录'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  WikiRoute(SchoolKeyPage(store), WikiMotion.reduced(context)),
                ),
              ),
            ],
            if (this.appearance case final appearance?) ...[
              if (profileSettings == null) ...[
                WikiMenuTile(
                  key: const ValueKey('open-design'),
                  leading: const BlogIcon(Icons.palette_outlined, hue: 266),
                  label: '配色与样式',
                  onTap: () => _editDesign(context, appearance),
                ),
                WikiMenuTile(
                  leading: mark(settingsEntry),
                  label: '设置',
                  onTap: openSettings,
                ),
              ] else
                ListTile(
                  key: const ValueKey('open-design'),
                  leading: const BlogIcon(Icons.palette_outlined, hue: 266),
                  title: const BalancedText('配色与样式'),
                  subtitle: WikiDesignSummary(appearance),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _editDesign(context, appearance),
                ),
            ],
          ],
        ),
      ),
    ];
    final content = DashboardSection(
      appBar: dashboardBar(
        context,
        zone: ColorZone.profileBar,
        title: WikiTab.profile.title,
      ),
      status: SchoolOperationStatus(store.foundation),
      maxWidth: WikiPageWidth.split(context)
          ? WikiPageWidth.dashboard
          : WikiPageWidth.reading,
      child: ListView(
        controller: controller,
        padding: classic
            ? const EdgeInsets.fromLTRB(16, 12, 16, 22)
            : EdgeInsets.fromLTRB(16, 4, 16, 24 + bottomSpace),
        children: WikiPageWidth.split(context)
            ? [
                WikiColumns(
                  key: const ValueKey('profile-columns'),
                  leadingFlex: 2,
                  trailingFlex: 3,
                  children: profileSettings == null
                      ? [children.first, children.last]
                      : [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: children,
                          ),
                          ContentReveal.grouped(
                            WikiSettingsPanel(
                              profileSettings,
                              embedded: true,
                              key: const ValueKey('profile-settings'),
                            ),
                          ),
                        ],
                ),
              ]
            : children,
      ),
    );
    return WikiSlidingPanes(
      showSecond: loggingIn,
      keepSecond: false,
      first: content,
      second: AcademicLoginPage(store, onClose: closeLogin),
    );
  }
}

const _studentEntry = (
  label: '学籍信息',
  path: '/study/student',
  icon: Icons.badge_outlined,
);
