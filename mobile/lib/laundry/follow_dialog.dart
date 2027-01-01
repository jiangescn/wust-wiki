import 'package:flutter/material.dart';

import '../academic/campus_source.dart';
import '../delayed_loading.dart';
import '../json_types.dart';
import '../laundry_categories.dart';
import 'devices.dart';

class FollowLocationDialog extends StatefulWidget {
  const FollowLocationDialog(this.store, this.shop);
  final LaundrySource store;
  final Json shop;
  @override
  State<FollowLocationDialog> createState() => _FollowLocationState();
}

class _FollowLocationState extends State<FollowLocationDialog> {
  String _area = '', _building = '';
  List<LaundryArea> _areas = [];
  bool _loading = true, _failed = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final result = await readLaundryDevices(widget.store, widget.shop);
      final areas = laundryAreas(laundryText(widget.shop['shopId']), [
        ...laundryRows(result['displayDevices']),
        ...laundryRows(result['allDevices']),
        ...laundryRows(result['availableDevices']),
      ]);
      if (mounted) setState(() => _areas = areas);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('添加关注'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(laundryText(widget.shop['shopName'])),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: SizedBox.square(
                  dimension: 36,
                  child: DelayedLoading(child: CircularProgressIndicator()),
                ),
              ),
            )
          else if (_failed) ...[
            const Text('楼栋加载失败'),
            TextButton(onPressed: _load, child: const Text('重新加载')),
          ] else ...[
            DropdownButtonFormField<String>(
              key: const ValueKey('laundry-follow-area'),
              initialValue: _area,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '区域'),
              items: [
                const DropdownMenuItem(value: '', child: Text('全部区域')),
                for (final area in _areas)
                  DropdownMenuItem(value: area.key, child: Text(area.label)),
              ],
              onChanged: (value) => setState(() {
                _area = value ?? '';
                _building = '';
              }),
            ),
            if (_areas.where((item) => item.key == _area).firstOrNull
                case final area?)
              if (area.buildings.isNotEmpty) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  key: ValueKey('laundry-follow-building-$_area'),
                  initialValue: _building,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '楼栋'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('全部楼栋')),
                    for (final building in area.buildings)
                      DropdownMenuItem(
                        value: '$building',
                        child: Text('${area.key}$building楼'),
                      ),
                  ],
                  onChanged: (value) => setState(() => _building = value ?? ''),
                ),
              ],
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('取消'),
      ),
      FilledButton(
        onPressed: _loading || _failed
            ? null
            : () => Navigator.pop(
                context,
                _building.isEmpty ? _area : '$_area$_building-',
              ),
        child: const Text('添加关注'),
      ),
    ],
  );
}
