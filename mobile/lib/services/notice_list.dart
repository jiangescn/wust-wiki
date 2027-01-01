import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../json_types.dart';
import '../responsive_layout.dart';
import '../school_service_result.dart' as service;
import 'form.dart';

List<Widget> noticeList(
  BuildContext context,
  service.ServiceResult view, {
  required bool locked,
  required ServiceAction onAction,
  required Widget Function(Json) fallback,
}) {
  final rows = view.rows;
  final noticeRows = WikiResultRows(context, rows.length);
  final page = service.record(view.data['page']);
  final currentPage = page['currentPage'];
  final totalPages = page['totalPages'];
  final pageActions = view.actions.where(
    (a) => pagingLabels.contains(a['label']),
  );
  Widget noticeRow(Json row) {
    final action = service.record(row['action']);
    if (service.text(action['resource']) != 'notice-detail')
      return fallback(row);
    final title = service.text(row['title']);
    final date = service.text(
      service.record(action['options'])['publishedDate'],
    );
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: ArchiveText(title, style: theme.textTheme.titleMedium),
      subtitle: date.isEmpty ? null : ArchiveText(date),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: locked ? null : () => onAction(action, row: true, title: title),
    );
  }

  return [
    if (rows.isEmpty) const ListTile(title: ArchiveText('暂无通知')),
    Column(
      children: [
        for (int i = 0; i < noticeRows.length; i++) ...[
          if (i > 0) const Divider(height: 1),
          noticeRows.row(
            i,
            (index) =>
                ArchivePart.staggered(index, child: noticeRow(rows[index])),
          ),
        ],
      ],
    ),
    if (pageActions.isNotEmpty || (currentPage is int && totalPages is int))
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            if (currentPage is int && totalPages is int)
              ArchiveText('第 $currentPage / $totalPages 页'),
            for (final action in pageActions)
              TextButton(
                onPressed: locked ? null : () => onAction(action),
                child: ArchiveText(service.text(action['label'])),
              ),
          ],
        ),
      ),
  ];
}
