import 'package:flutter/material.dart';

import '../academic/session.dart';
import '../archive_motion.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../wiki_style.dart';

class ProfileAccountCard extends StatelessWidget {
  const ProfileAccountCard({
    super.key,
    required this.store,
    required this.login,
  });
  final SchoolSession store;
  final VoidCallback login;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final classic = WikiStyle.classic(context);
    final design = context.design;
    final account = design.resolve(
      ColorZone.account,
      colors,
      fill: store.loggedIn
          ? colors.secondaryContainer
          : colors.primaryContainer,
      ink: store.loggedIn
          ? colors.onSecondaryContainer
          : colors.onPrimaryContainer,
    );
    final (title, detail) = store.token == 'local' && store.needsLogin
        ? (store.needsVerification ? '请完成学校验证' : '请重新登录学校账号', null)
        : store.token == 'local'
        ? store.unifiedVerified
              ? ('统一认证已登录', store.localVerified ? '教务已连接' : null)
              : store.localVerified
              ? ('教务已连接', '统一认证待验证')
              : ('学校账号已保存', null)
        : (store.loggedIn ? '学校网页登录已连接' : '未登录', null);
    Widget status(String label, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: classic ? Alignment.centerLeft : Alignment.center,
      child: ArchiveText(label, maxLines: 1, style: style),
    );
    final actions = <Widget>[
      if (store.localAvailable && store.loggedIn)
        TextButton.icon(
          onPressed: login,
          icon: const Icon(Icons.manage_accounts_outlined),
          label: ArchiveText(store.needsLogin ? '学校统一认证' : '登录设置'),
        ),
      const SizedBox(height: 16),
      ArchivePart.staggered(
        3,
        child: !store.loggedIn
            ? FilledButton.icon(
                onPressed: login,
                icon: const Icon(Icons.login),
                label: const ArchiveText('学校统一认证'),
              )
            : OutlinedButton(
                onPressed: () async {
                  try {
                    await store.logout();
                  } catch (_) {
                    if (context.mounted)
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('本机已退出，远端会话撤销未确认。')),
                      );
                  }
                },
                child: const ArchiveText('退出学校账号'),
              ),
      ),
    ];
    if (classic) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BlogPanel(
            ListTile(
              leading: BlogIcon(
                store.loggedIn
                    ? Icons.verified_user_outlined
                    : Icons.person_outline,
                hue: store.loggedIn ? 178 : 220,
              ),
              title: ArchivePart(
                travel: const Offset(-8, 0),
                child: status(title, null),
              ),
              subtitle: detail == null ? null : status(detail, null),
            ),
            hue: store.loggedIn ? 178 : 220,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
            zone: ColorZone.account,
          ),
          ...actions,
        ],
      );
    }
    return Material(
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.circular(design.corner(32)),
      color: account.fill,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          design.spacing(28),
          20,
          design.spacing(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: account.accentChanged
                  ? CircleAvatar(
                      radius: 42,
                      backgroundColor: account.accent,
                      child: Icon(
                        store.loggedIn
                            ? Icons.verified_user_rounded
                            : Icons.person_rounded,
                        size: 42,
                        color: account.onAccent,
                      ),
                    )
                  : ExpressiveBadge(
                      store.loggedIn
                          ? Icons.verified_user_rounded
                          : Icons.person_rounded,
                      hue: store.loggedIn ? 178 : 220,
                      size: 84,
                      lobes: 10,
                    ),
            ),
            const SizedBox(height: 14),
            ArchivePart(
              travel: const Offset(-8, 0),
              child: status(
                title,
                Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(color: account.ink),
              ),
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              status(
                detail,
                Theme.of(context).textTheme.titleMedium
                    ?.copyWith(color: account.ink),
              ),
            ],
            ...actions,
          ],
        ),
      ),
    );
  }
}
