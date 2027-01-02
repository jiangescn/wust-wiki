import 'package:flutter/material.dart';

import '../wiki_select.dart';

Widget toolList(List<Widget> children) =>
    ListView(padding: const EdgeInsets.all(16), children: children);
Widget toolSelect(
  BuildContext context,
  String value,
  Map<String, String> items,
  ValueChanged<String> change,
) => WikiSelect<String>(
  value: value,
  options: items,
  onChanged: (v) {
    if (v != null) change(v);
  },
);
