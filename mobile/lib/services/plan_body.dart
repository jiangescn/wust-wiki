import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../json_types.dart';
import '../school_service_result.dart' as service;
import '../training_plan.dart';
import '../training_plan_view.dart';
import 'form.dart';
import 'result_panel.dart';

Widget planBody(
  TrainingPlan plan, {
  required Key readerKey,
  required service.ServiceResult? view,
  required ServiceControls buttons,
  required void Function(Json file, String operation) onFile,
  String? fileError,
}) {
  final controls = view?.controls ?? const <Json>[];
  final actions = view?.actions ?? const <Json>[];
  final files = view?.files ?? const <Json>[];
  final result = view?.data;
  return SafeArea(
    top: false,
    child: ContentReveal.sequence(
      revision: plan,
      TrainingPlanReader(
        plan,
        key: readerKey,
        extras: [
          if (controls.any(
                (c) => !const {'courseName', 'termID'}.contains(c['key']),
              ) ||
              actions.isNotEmpty)
            servicePanel([
              for (final control in controls) buttons.field(control),
              if (controls.isNotEmpty)
                FilledButton(
                  onPressed: buttons.locked ? null : buttons.refresh,
                  child: const Text('查询'),
                ),
              for (final action in actions)
                OutlinedButton(
                  onPressed: buttons.locked ? null : () => buttons.act(action),
                  child: Text(service.text(action['label'])),
                ),
            ]),
          if (result != null && service.text(result['message']).isNotEmpty)
            servicePanel([
              ArchiveLabel(
                child: SelectableText(service.text(result['message'])),
              ),
            ]),
          for (final file in files)
            ListTile(
              title: ArchiveText(service.text(file['name'])),
              trailing: const Icon(Icons.file_download_outlined),
              onTap: buttons.locked ? null : () => onFile(file, 'exportFile'),
            ),
          if (fileError != null) servicePanel([Text(fileError)]),
        ],
      ),
    ),
  );
}
