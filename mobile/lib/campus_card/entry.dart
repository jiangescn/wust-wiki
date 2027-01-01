import 'package:flutter/material.dart';

import '../balanced_text.dart';
import '../blog_surface.dart';
import '../expressive.dart';
import '../responsive_layout.dart';
import '../wiki_glass.dart';
import '../wiki_style.dart';
import 'access.dart';
import 'card_components.dart';
import 'card_pin.dart';

Widget cardEntry(
  BuildContext context,
  CardAccess? client, {
  required bool loggedIn,
  required bool localAccess,
  required bool schoolRequired,
  required AreaColors tones,
  required EdgeInsets insets,
  required String? message,
  required TextEditingController password,
  required bool busy,
  required bool remember,
  required VoidCallback onSchoolLogin,
  required VoidCallback onRetry,
  required VoidCallback onSubmit,
  required ValueChanged<bool> onRemember,
}) {
  final remote = client != null && !client.canRemember;
  final id = client?.account;
  final student = id != null && RegExp(r'^\d{7,}$').hasMatch(id)
      ? '${id.substring(0, 3)}••••${id.substring(id.length - 3)}'
      : id;
  final accountMissing = client == null && !loggedIn;
  final loginNeeded = schoolRequired && (accountMissing || !localAccess);
  final classic = WikiStyle.classic(context);
  final compact =
      MediaQuery.sizeOf(context).height < 510 ||
      MediaQuery.viewInsetsOf(context).bottom > 0;
  final colors = Theme.of(context).colorScheme;
  return WikiFormList(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: classic ? const EdgeInsets.all(20) : insets,
    children: [
      if (!classic && !compact && client == null)
        Padding(
          padding: EdgeInsets.symmetric(vertical: context.design.spacing(18)),
          child: Center(
            child: AreaContent(
              tones,
              child: const ExpressiveBadge(
                Icons.credit_card_rounded,
                size: 72,
                lobes: 10,
              ),
            ),
          ),
        )
      else
        const SizedBox.shrink(),
      BlogPanel(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                student == null ? '校园一卡通' : '学号 $student',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 6),
            BalancedText(
              client == null
                  ? '登录学校账号后，查询一卡通余额、交易记录和宿舍电量。'
                  : '一卡通与教务处使用不同密码。初始密码为身份证号后六位。',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            if (remote) ...[
              const SizedBox(height: 6),
              const BalancedText('学号已自动填入。密码将通过 Wiki 教务服务提交给学校。'),
            ],
            if (message case final error?) CardWarning(error),
            SizedBox(height: context.design.spacing(client == null ? 20 : 6)),
            if (client == null) ...[
              FilledButton.icon(
                onPressed: loginNeeded ? onSchoolLogin : onRetry,
                icon: Icon(loginNeeded ? Icons.school_outlined : Icons.refresh),
                label: BalancedText(
                  loginNeeded
                      ? accountMissing
                            ? '登录学校账号'
                            : '使用本机学校登录'
                      : '重新读取学校身份',
                ),
              ),
              if (!accountMissing && !localAccess)
                TextButton(
                  onPressed: schoolRequired ? onRetry : onSchoolLogin,
                  child: BalancedText(schoolRequired ? '重试网页登录' : '使用本机学校登录'),
                ),
            ],
            if (client != null) ...[
              CardPinInput(
                controller: password,
                enabled: !busy,
                tones: tones,
                onSubmit: onSubmit,
              ),
              if (client.canRemember)
                wikiSwitchTile(
                  context,
                  key: const ValueKey('campus-card-remember'),
                  value: remember,
                  contentPadding: EdgeInsets.zero,
                  onChanged: busy ? null : onRemember,
                  title: const BalancedText('在本机记住密码'),
                ),
              SizedBox(height: context.design.spacing(12)),
              ValueListenableBuilder(
                valueListenable: password,
                builder: (context, value, _) => FilledButton.icon(
                  onPressed: busy || value.text.length != cardPinLength
                      ? null
                      : onSubmit,
                  style: FilledButton.styleFrom(
                    backgroundColor: tones.accentChanged ? tones.accent : null,
                    foregroundColor: tones.accentChanged
                        ? tones.onAccent
                        : null,
                    minimumSize: const Size(0, 50),
                  ),
                  icon: const Icon(Icons.login_rounded),
                  label: const BalancedText(
                    '登录并查询',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ],
        ),
        quiet: true,
        padding: EdgeInsets.all(context.design.spacing(18).clamp(14.0, 22.0)),
      ),
    ],
  );
}
