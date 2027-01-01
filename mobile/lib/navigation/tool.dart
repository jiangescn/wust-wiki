import 'package:flutter/material.dart' show IconData;

typedef Entry = ({String label, String path, IconData icon});

/// The path is the persistent identity across the home page, dock and themes.
class ToolDefinition {
  const ToolDefinition(
    this.entry, {
    this.shortLabel,
    this.hue = 220,
    this.resource,
  });
  final Entry entry;
  final String? shortLabel;
  final double hue;
  final String? resource;
}
