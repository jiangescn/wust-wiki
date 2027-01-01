import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../json_types.dart';
import '../native_channel.dart';
import '../wiki_page.dart';

/// Only the system can confirm a completed export or a hand-off to a reader.
Future<String?> serviceFileError(Json file, String operation) async {
  final name = file['name'];
  const cancelled = '操作已取消，未确认文件已保存或打开。';
  try {
    if (name is! String ||
        name.isEmpty ||
        file['mime'] is! String ||
        file['base64'] is! String) {
      throw const FormatException('文件数据不完整。');
    }
    final response = await platform.invokeMapMethod<String, dynamic>(
      'foundationCapability',
      {
        'operation': operation,
        'name': name,
        'mime': file['mime'],
        'base64': file['base64'],
      },
    );

    if (response?['cancelled'] == true) return cancelled;
    return response?['ok'] == true ? null : '未确认文件操作完成，请重试。';
  } on PlatformException catch (e) {
    if (e.code == 'cancelled') return cancelled;
  } on FormatException catch (e) {
    return e.message;
  } catch (_) {
    return '文件操作未完成，请重试。';
  }
  return '文件操作未完成，请重试。';
}

void openServicePortal(
  BuildContext context,
  String title,
  Object entry,
  String address,
) {
  Navigator.of(context).push(
    WikiRoute(
      Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              tooltip: '用系统浏览器打开',
              onPressed: () => _openSchoolInBrowser(context, address),
              icon: const Icon(Icons.open_in_browser),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: AndroidView(
            viewType: 'wiki/school-service',
            creationParams: entry,
            creationParamsCodec: const StandardMessageCodec(),
          ),
        ),
      ),
      MediaQuery.disableAnimationsOf(context),
    ),
  );
}

Future<void> _openSchoolInBrowser(BuildContext context, String address) async {
  bool? opened;
  try {
    opened = await platform.invokeMethod<bool>('external', address);
  } on PlatformException {
    opened = false;
  }
  if (context.mounted && opened != true) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('无法打开学校服务')));
  }
}
