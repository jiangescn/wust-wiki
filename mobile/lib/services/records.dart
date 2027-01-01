import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../balanced_text.dart';
import '../json_types.dart';
import '../responsive_layout.dart';
import '../school_service_privacy.dart' as privacy;
import '../school_service_result.dart' as service;
import 'form.dart';
import 'issue.dart';
import 'notice_list.dart';
import 'result_panel.dart';
import 'shuttle_schedule.dart';

List<Widget> resultRecords(
  BuildContext context,
  service.ServiceResult view, {
  required String title,
  required String resource,
  required ServiceControls buttons,
  required void Function(Object entry, String address) onPortal,
  required void Function(Json file, String operation) onFile,
}) {
  final result = view.data;
  final rows = view.rows;
  final controls = view.controls;
  final actions = view.actions;
  final notices = resource == 'notices';
  final body = view.body;
  final shuttle = resource == 'shuttle'
      ? service.record(result['schedule'])
      : const <String, dynamic>{};
  final departures = service.records(shuttle['departures']);
  final shuttleText = service.text(shuttle['sourceText']);
  final shuttleTitle = service.text(shuttle['title']);
  final files = view.files;
  final bodyInRows =
      body.isNotEmpty &&
      rows.any(
        (row) => service
            .records(row['fields'])
            .any((field) => service.text(field['value']) == body),
      );
  Widget rowWidget(Json row) => servicePanel([
    ArchiveText(
      service.text(row['title']).isEmpty ? title : service.text(row['title']),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
    ),
    for (final field in service.records(row['fields']))
      if (!privacy.sensitive(service.text(field['name'])) &&
          service.text(field['value']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: ArchiveLabel(
            child: SelectableText(
              '${service.text(field['name'])}：${service.text(field['value'])}',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(height: 1.4),
            ),
          ),
        ),
    if (view.rowBody(row) case final String body when body.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: ArchiveLabel(child: SelectableText(body)),
      ),
    if (row['action'] is Map)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: buttons.locked
              ? null
              : () => buttons.act(
                  service.record(row['action']),
                  row: true,
                  title: service.text(row['title']),
                ),
          icon: const Icon(Icons.chevron_right),
          label: ArchiveText(
            service.text(service.record(row['action'])['label']).isEmpty
                ? '查看详情'
                : service.text(service.record(row['action'])['label']),
          ),
        ),
      ),
  ]);

  return [
    if (departures.isNotEmpty &&
        shuttleTitle.isNotEmpty &&
        shuttleTitle != '校车时刻表')
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: BalancedText(
          shuttleTitle,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    if (!notices && service.text(result['message']).isNotEmpty)
      servicePanel([
        ArchiveLabel(child: SelectableText(service.text(result['message']))),
      ]),
    if (body.isNotEmpty && !bodyInRows)
      servicePanel([ArchiveLabel(child: SelectableText(body))]),
    if (notices)
      ...noticeList(
        context,
        view,
        locked: buttons.locked,
        onAction: buttons.act,
        fallback: rowWidget,
      )
    else if (shuttleText.isNotEmpty)
      servicePanel([
        ArchiveText('学校原文', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        ArchiveLabel(child: SelectableText(shuttleText)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: buttons.locked
              ? null
              : () => onPortal(
                  SchoolPortal.shuttle.key,
                  SchoolPortal.shuttle.url,
                ),
          icon: const Icon(Icons.open_in_new_rounded),
          label: Text(SchoolPortal.shuttle.button),
        ),
      ])
    else if (departures.isNotEmpty)
      buildShuttleSchedule(context, departures)
    else
      ...WikiResultRows.group(context, [
        for (final (index, row) in rows.indexed)
          ArchivePart.staggered(index, child: rowWidget(row)),
      ]),
    if (rows.isEmpty &&
        !notices &&
        departures.isEmpty &&
        shuttleText.isEmpty &&
        body.isEmpty &&
        controls.isEmpty &&
        actions.isEmpty &&
        files.isEmpty &&
        service.text(result['message']).isEmpty)
      servicePanel([const ArchiveText('当前没有相关记录。')]),
    for (final file in files)
      servicePanel([
        ArchiveText(
          service.text(file['name']),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: buttons.locked
                  ? null
                  : () => onFile(file, 'exportFile'),
              icon: const Icon(Icons.download_outlined),
              label: const Text('导出文件'),
            ),
            if (service
                    .text(file['mime'])
                    .split(';')
                    .first
                    .trim()
                    .toLowerCase() ==
                'application/pdf')
              FilledButton.icon(
                onPressed: buttons.locked
                    ? null
                    : () => onFile(file, 'openPdf'),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('打开 PDF'),
              ),
          ],
        ),
      ]),
  ];
}
