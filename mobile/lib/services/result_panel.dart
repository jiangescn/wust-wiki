import 'package:flutter/material.dart';

import '../blog_surface.dart';

Widget servicePanel(List<Widget> children) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: BlogPanel(
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    quiet: true,
  ),
);
