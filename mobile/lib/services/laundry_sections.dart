import 'package:flutter/material.dart';

import '../academic/laundry_preferences.dart';
import '../archive_motion.dart';
import '../json_types.dart';
import '../responsive_layout.dart';
import '../school_service_result.dart' as service;
import 'form.dart';
import 'laundry.dart';
import 'result_panel.dart';

List<Widget>? laundrySections(
  BuildContext context,
  String resource,
  Json result,
  List<Json> rows, {
  required Json options,
  required ServiceControls controls,
  required LaundryPreferences preferences,
  required bool isHome,
  required bool showLogin,
  required Future<void> Function(String, Json) query,
  required void Function(String, Json) openShop,
  String? error,
  Widget? pagination,
  ValueChanged<Json>? onShopSelected,
}) {
  if (resource == 'laundry-shops') {
    if (result['shops'] is! List) return [const ArchiveText('洗衣点加载失败')];
    return [
      if (service.text(result['shopQueryArea']).isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ArchiveText(
            service.text(result['shopQueryArea']),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
      LaundryShops(
        service.records(result['shops']),
        onOpen: (index) {
          if (controls.locked || index >= rows.length) return;
          final options = service.record(
            service.record(rows[index]['action'])['options'],
          );
          final id = service.text(options['shopId']);
          final name = service.text(options['shopName']);
          if (id.isEmpty || name.isEmpty) return;
          if (onShopSelected != null) {
            onShopSelected(options);
            return;
          }
          final last = preferences.shop;
          preferences.rememberLaundryShop(
            id,
            name,
            filter: last != null && last.id == id ? last.filter : '',
          );
          openShop('laundry-devices', options);
        },
      ),
      if (pagination != null) pagination,
    ];
  }
  if (resource == 'laundry-devices') {
    if (result['availableDevices'] is! List)
      return [const ArchiveText('设备加载失败')];
    final shop = preferences.shop;
    final saved = isHome && shop?.id == options['shopId'] ? shop : null;
    return [
      LaundryMachines(
        service.records(result['availableDevices']),
        shopId: service.text(options['shopId']),
        shopName: service.text(result['title']),
        inventory: service.records(result['allDevices']),
        filter: saved?.filter ?? '',
        onFilterChanged: saved != null
            ? (filter) => preferences.rememberLaundryShop(
                saved.id,
                saved.name,
                filter: filter,
              )
            : null,
      ),
    ];
  }
  if (resource == 'laundry-orders') {
    final running = options['running'] == true || options['running'] == 'true';
    return [
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: ArchiveText('全部订单')),
          ButtonSegment(value: true, label: ArchiveText('进行中')),
        ],
        selected: {running},
        onSelectionChanged: controls.locked
            ? null
            : (value) =>
                  query('laundry-orders', {if (value.single) 'running': true}),
      ),
      const SizedBox(height: 12),
      if (rows.isEmpty)
        servicePanel([ArchiveText(running ? '暂无进行中的订单' : '暂无洗衣订单')]),
      ...WikiResultRows.group(context, [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: LaundryOrderCard(
              title: service.text(row['title']),
              fields: service.namedFields(row),
              onOpen: controls.locked || row['action'] is! Map
                  ? null
                  : () => controls.act(
                      service.record(row['action']),
                      row: true,
                      title: '洗衣订单详情',
                    ),
            ),
          ),
      ]),
      if (pagination != null) pagination,
    ];
  }
  if (resource == 'laundry-order') {
    final row = rows.firstOrNull;
    return [
      if (row == null)
        servicePanel([const ArchiveText('订单详情加载失败')])
      else
        LaundryOrderCard(
          title: service.text(row['title']),
          fields: service.namedFields(row),
          detail: true,
        ),
    ];
  }
  if (showLogin) {
    return [
      servicePanel([
        for (final control in service.records(result['controls']))
          controls.field(control),
        if (resource == 'laundry-sms' &&
            error == null &&
            service.text(result['message']).isNotEmpty)
          const ArchiveText('验证码已发送'),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: controls.locked
                    ? null
                    : () => query(
                        'laundry-sms',
                        controls.form.withInputs({'action': 'send'}),
                      ),
                child: const ArchiveText('发送验证码'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: controls.locked
                    ? null
                    : () => query(
                        'laundry-login',
                        controls.form.withInputs({'action': 'login'}),
                      ),
                child: const ArchiveText('登录'),
              ),
            ),
          ],
        ),
      ]),
    ];
  }
  return null;
}
