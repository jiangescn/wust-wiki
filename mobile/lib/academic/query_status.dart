import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../foundation/progress.dart';
import 'models.dart';

String academicFailureMessage(Object error) {
  final code = error is AcademicApiException ? error.code : null;
  return switch (code) {
    'credentials_rejected' => '账号或密码错误，请修改后重新登录',
    'password_expired' => '统一认证密码已过期，请修改后重新登录',
    _ => error is FormatException ? error.message : '无法连接教务服务，请重试。',
  };
}

FoundationProgress academicPhase(
  FoundationProgress? previous,
  String label, {
  String? resource,
}) => FoundationProgress(
  message: label,
  startedAt: previous?.startedAt ?? DateTime.now(),
  activeCount: 1,
  resource: resource,
);

Widget academicMessage(String message, IconData icon) => ContentReveal.grouped(
  BlogPanel(
    Row(
      children: [
        BlogIcon(icon),
        const SizedBox(width: 12),
        Expanded(
          child: ArchivePart(travel: const Offset(-5, 0), child: Text(message)),
        ),
      ],
    ),
  ),
  revision: message,
);
