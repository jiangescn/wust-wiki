import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'json_types.dart';

Future<Json>? _loading;
Json _decodeData(String s) => jsonDecode(s) as Json;
Future<Json> get nativeData => _loading ??= rootBundle
    .loadString('assets/native.json')
    .then((s) => compute(_decodeData, s))
    .then((value) {
      _loading = SynchronousFuture(value);
      return value;
    });
