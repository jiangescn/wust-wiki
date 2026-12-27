import 'dart:convert';

import 'package:flutter/services.dart';

import 'client.dart';
import 'models.dart';

/// The only shared infrastructure is the application's existing secure-storage
/// channel. All card HTTP, state, parsing and errors live in this package.
class AndroidCardPlatform implements CardPlatform {
  const AndroidCardPlatform();
  static const _channel = MethodChannel('wiki/native');
  Future<Map<String, dynamic>> _call(
    String operation,
    Map<String, dynamic> args,
  ) async {
    try {
      return await _channel.invokeMapMethod<String, dynamic>(
            'foundationCapability',
            {'operation': operation, ...args},
          ) ??
          {};
    } on PlatformException {
      throw const CardFailure('platform_failed', '一卡通本机识别或安全存储暂不可用。');
    }
  }

  @override
  Future<String> recognize(Uint8List image) async =>
      (await _call('cardRecognize', {'image': base64Encode(image)}))['code']
          as String;
  @override
  Future<String> seal(String json, String publicKey) async =>
      (await _call('cardSeal', {
            'payload': json,
            'publicKey': publicKey,
          }))['params']
          as String;
  @override
  Future<String> unwrap(String data) async =>
      (await _call('cardUnwrap', {'data': data}))['text'] as String;
  @override
  Future<String?> load(String key) async =>
      (await _call('load', {'key': key}))['value'] as String?;
  @override
  Future<void> save(String key, String value) async {
    await _call('save', {'key': key, 'value': value});
  }

  @override
  Future<void> clear(String key) async {
    await _call('clear', {'key': key});
  }
}
