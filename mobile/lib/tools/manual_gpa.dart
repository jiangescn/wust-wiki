import 'package:flutter/material.dart';

import '../archive_motion.dart';
import '../blog_surface.dart';
import '../responsive_layout.dart';
import 'controls.dart';

class ManualGpa extends StatefulWidget {
  const ManualGpa({super.key});

  @override
  State<ManualGpa> createState() => _ManualGpaState();
}

class _ManualGpaState extends State<ManualGpa> {
  final rows = [
    ['', ''],
  ];

  @override
  Widget build(BuildContext context) {
    double total = 0, weighted = 0;
    bool valid = true;
    const hint = '填课程绩点，如 3.5';
    String? error;
    for (final r in rows) {
      if (r.every((v) => v.trim().isEmpty)) continue;
      final nums = r
          .map(
            (v) => RegExp(r'^\d+(?:\.\d+)?$').hasMatch(v.trim())
                ? double.tryParse(v)
                : null,
          )
          .toList();
      final c = nums.first, p = nums.last;
      if (c == null ||
          p == null ||
          !c.isFinite ||
          !p.isFinite ||
          c <= 0 ||
          p >= 10) {
        // Catch percent marks without inventing a school conversion scale.
        if (p != null && p >= 10) {
          error = '请先把分数换成绩点';
        } else if (r.every((value) => value.trim().isNotEmpty)) {
          error ??= '请核对学分和绩点';
        }
        valid = false;
        continue;
      }
      total += c;
      weighted += c * p;
    }
    return toolList([
      WikiSections(
        firstFlex: 2,
        secondFlex: 3,
        compactGap: 16,
        first: ContentReveal.grouped(
          BlogPanel(
            ArchivePart(
              travel: const Offset(-5, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('加权平均绩点'),
                  const SizedBox(height: 6),
                  ArchiveText(
                    valid && total > 0 && weighted.isFinite && total.isFinite
                        ? (weighted / total).toStringAsFixed(2)
                        : '—',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: blogTint(context, 266),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  // All messages share a single measured slot, even at large text sizes.
                  IndexedStack(
                    index: error == null ? 0 : 1,
                    children: [
                      const ArchiveText(hint),
                      ArchiveText(
                        error ?? '请先把分数换成绩点',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            hue: 266,
          ),
          revision: rows.length,
        ),
        second: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ArchiveText(
              '手动录入',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            AnimatedSize(
              alignment: Alignment.topCenter,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 260),
              reverseDuration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: Column(
                children: [
                  for (final r in rows)
                    ContentReveal(
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Row(
                          children: [
                            for (int j = 0; j < 2; j++)
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: TextFormField(
                                    initialValue: r[j],
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: InputDecoration(
                                      labelText: j == 0 ? '学分' : '课程绩点',
                                      hintText: j == 0 ? '如 3' : '如 3.5',
                                    ),
                                    onChanged: (v) => setState(() => r[j] = v),
                                  ),
                                ),
                              ),
                            IconButton(
                              tooltip: '移除课程',
                              onPressed: () => setState(() => rows.remove(r)),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                          ],
                        ),
                      ),
                      key: ObjectKey(r),
                    ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => rows.add(['', ''])),
              icon: const Icon(Icons.add),
              label: const ArchiveText('添加课程'),
            ),
          ],
        ),
      ),
    ]);
  }
}
