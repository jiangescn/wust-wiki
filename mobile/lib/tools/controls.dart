import 'package:flutter/material.dart';

import '../expressive.dart';

Widget toolList(List<Widget> children) =>
    ListView(padding: const EdgeInsets.all(16), children: children);
Widget toolSelect(
  BuildContext context,
  String value,
  Map<String, String> items,
  ValueChanged<String> change,
) => Material(
  clipBehavior: Clip.antiAlias,
  color: Theme.of(context).colorScheme.panel,
  borderRadius: BorderRadius.circular(20),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isExpanded: true,
        borderRadius: BorderRadius.circular(14),
        icon: Icon(
          Icons.expand_more_rounded,
          color: Theme.of(context).colorScheme.primary,
        ),
        selectedItemBuilder: (_) => [
          for (final label in items.values)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        items: [
          for (final e in items.entries)
            DropdownMenuItem(
              value: e.key,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      e.value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (e.key == value) ...[
                    const SizedBox(width: 4),
                    Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ],
                ],
              ),
            ),
        ],
        onChanged: (v) {
          if (v != null) change(v);
        },
      ),
    ),
  ),
);
