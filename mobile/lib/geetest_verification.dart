import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'blog_surface.dart';
import 'wiki_motion.dart';

enum GeeTestScene { dorm, courseGradeStats }

class GeeTestChallenge {
  GeeTestChallenge(this.captchaId, {this.scene = GeeTestScene.dorm}) {
    if (!RegExp(r'^[a-fA-F0-9]{32}$').hasMatch(captchaId)) {
      throw const FormatException('验证服务配置异常，请稍后重试');
    }
  }
  final String captchaId;
  final GeeTestScene scene;
}

class GeeTestProof {
  GeeTestProof.fromJson(Map<Object?, Object?> data) {
    for (final key in [
      'lot_number',
      'captcha_output',
      'pass_token',
      'gen_time',
    ]) {
      final value = data[key];
      if (value is! String || value.isEmpty || value.length > 16384) {
        throw const FormatException('验证结果无效，请重试');
      }
      _values[key] = value;
    }
    if (!RegExp(r'^\d{1,20}$').hasMatch(_values['gen_time']!)) {
      throw const FormatException('验证结果无效，请重试');
    }
  }
  final _values = <String, String>{};
  Map<String, String> toJson() => Map.of(_values);
}

Future<GeeTestProof?> showGeeTestVerification(
  BuildContext context,
  GeeTestChallenge challenge,
) => showWikiSheet<GeeTestProof>(
  context,
  (_) => FractionallySizedBox(
    heightFactor: .94,
    child: GeeTestVerification(challenge),
  ),
);

class GeeTestVerification extends StatefulWidget {
  const GeeTestVerification(this.challenge, {super.key});
  final GeeTestChallenge challenge;
  @override
  State<GeeTestVerification> createState() => _GeeTestVerificationState();
}

class _GeeTestVerificationState extends State<GeeTestVerification> {
  MethodChannel? _channel;
  Timer? _timeout, _delay;
  int _attempt = 0;
  bool _loading = true, _showLoading = false, _error = false, _finished = false;
  String _hint = '';

  @override
  void initState() {
    super.initState();
    _startTimers();
  }

  void _startTimers() {
    _delay = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _loading) setState(() => _showLoading = true);
    });
    _timeout = Timer(const Duration(seconds: 30), () {
      if (mounted && _loading) _fail('验证组件加载超时，请重试');
    });
  }

  void _fail(String message) {
    if (!mounted || _finished) return;
    _timeout?.cancel();
    setState(() {
      _error = true;
      _loading = false;
      _hint = message;
    });
  }

  void _finish() {
    _finished = true;
    _timeout?.cancel();
    _delay?.cancel();
  }

  void _connect(int id) {
    final attempt = _attempt;
    final channel = MethodChannel('wiki/human-verification/$id');
    _channel = channel;
    channel.setMethodCallHandler((call) async {
      if (!mounted ||
          _finished ||
          attempt != _attempt ||
          call.method != 'event')
        return;
      final data = call.arguments;
      if (data is! Map) return;
      switch (data['state']) {
        case 'ready':
          _timeout?.cancel();
          setState(() {
            _loading = false;
            _hint = '';
          });
        case 'failure':
          setState(() => _hint = '验证未通过，请重试');
        case 'error':
          _fail('验证组件加载失败，请重试');
        case 'cancelled':
          _finish();
          Navigator.of(context).pop();
        case 'verified':
          try {
            final values = data['validation'];
            if (values is! Map) throw const FormatException();
            final proof = GeeTestProof.fromJson(values);
            _finish();
            Navigator.of(context).pop(proof);
          } on FormatException {
            _fail('验证结果无效，请重试');
          }
      }
    });
    unawaited(
      channel.invokeMethod<void>('start').catchError((Object _) {
        if (mounted && attempt == _attempt) _fail('验证组件不可用，请重试');
      }),
    );
  }

  void _retry() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    _timeout?.cancel();
    _delay?.cancel();
    setState(() {
      _attempt++;
      _loading = true;
      _showLoading = false;
      _error = false;
      _hint = '';
    });
    _startTimers();
  }

  @override
  void dispose() {
    _finished = true;
    _channel?.setMethodCallHandler(null);
    _timeout?.cancel();
    _delay?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<GeeTestProof>(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _finish();
    },
    child: SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '安全验证',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  tooltip: '取消验证',
                  onPressed: () {
                    _finish();
                    Navigator.of(context).pop();
                  },
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: _error,
                    child: AndroidView(
                      key: ValueKey(_attempt),
                      viewType: 'wiki/human-verification',
                      creationParams: {
                        'captchaId': widget.challenge.captchaId,
                        'scene': widget.challenge.scene.name,
                        'dark': Theme.of(context).brightness == Brightness.dark,
                      },
                      creationParamsCodec: const StandardMessageCodec(),
                      gestureRecognizers: {
                        Factory<OneSequenceGestureRecognizer>(
                          EagerGestureRecognizer.new,
                        ),
                      },
                      onPlatformViewCreated: _connect,
                    ),
                  ),
                ),
                if (_loading && _showLoading)
                  const Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('正在加载安全验证'),
                    ),
                  ),
                if (_hint.isNotEmpty && !_error)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Semantics(liveRegion: true, child: Text(_hint)),
                    ),
                  ),
                if (_error)
                  Positioned.fill(
                    child: ColoredBox(
                      color: Theme.of(context).colorScheme.surface,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: BlogPanel(
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_hint),
                                const SizedBox(height: 16),
                                FilledButton(
                                  onPressed: _retry,
                                  child: const Text('重新加载'),
                                ),
                              ],
                            ),
                            quiet: true,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
