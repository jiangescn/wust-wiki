import 'package:flutter/material.dart';

import 'area_picker.dart';
import 'home_layout.dart';
import 'style_example.dart';
import 'wiki_style.dart';

export 'rgb_picker.dart';

Future<AreaStyle?> pickAreaStyle(
  BuildContext context,
  String title,
  AreaStyle original, {
  required ColorScheme scheme,
  required Object area,
  required WikiDesign design,
  required HomeLayout layout,
  bool accentOnly = false,
}) => pickAreaColors(
  context,
  title,
  original,
  scheme: scheme,
  area: area,
  design: design,
  accentOnly: accentOnly,
  preview: (draft, theme) => StyleExample(
    design: draft,
    layout: layout,
    area: area,
    title: title,
    theme: theme,
  ),
);
