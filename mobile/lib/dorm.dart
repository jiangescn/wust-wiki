import 'responsive_layout.dart';
import 'wiki_style.dart';
import 'blog_surface.dart';
import 'archive_motion.dart';
import 'dorm_service.dart';
import 'geetest_verification.dart';

import 'package:flutter/material.dart';

typedef DormVerifier = Future<GeeTestProof?> Function(
  BuildContext,
  GeeTestChallenge,
);

class DormPage extends StatefulWidget {
  const DormPage({this.serviceFactory, this.verify, super.key});
  final DormService Function()? serviceFactory;
  final DormVerifier? verify;
  @override
  State<DormPage> createState() => _DormState();
}

class _DormState extends State<DormPage> {
  String area = 'A', room = '', message = '', phase = '';
  bool active = false;
  bool invalidRoom = false, failed = false;
  DormService? _service;
  int _request = 0;

  Future<void> submit() async {
    if (active) return;
    if (!RegExp(r'^[0-9]{3,16}$').hasMatch(room)) {
      setState(() {
        invalidRoom = true;
        message = '';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    final request = ++_request;
    final service = (widget.serviceFactory ?? DormService.new)();
    _service = service;
    final queryArea = area, queryRoom = room;
    setState(() {
      invalidRoom = false;
      failed = false;
      active = true;
      message = '';
      phase = '正在准备验证';
    });
    try {
      final challenge = await service.challenge();
      if (!mounted || request != _request) return;
      GeeTestProof? proof;
      if (challenge != null) {
        setState(() => phase = '等待验证');
        proof = await (widget.verify ?? showGeeTestVerification)(
          context,
          challenge,
        );
        if (!mounted || request != _request || proof == null) return;
      }
      setState(() => phase = '正在查询寝室');
      final found = await service.query(queryArea, queryRoom, proof: proof);
      if (!mounted || request != _request) return;
      setState(() {
        message = [
          found.area + ' 区 · ' + found.room,
          found.label,
          if (found.people != null) found.people.toString() + ' 人',
        ].join('\n');
      });
    } catch (error) {
      if (mounted && request == _request)
        setState(() {
          failed = true;
          message = error is FormatException
              ? error.message.toString()
              : '查询未完成，请重试';
        });
    } finally {
      service.close();
      if (identical(_service, service)) _service = null;
      if (mounted && request == _request) setState(() => active = false);
    }
  }

  void cancel() {
    _request++;
    _service?.close();
    _service = null;
    setState(() {
      active = false;
      message = '';
    });
  }

  @override
  void dispose() {
    _request++;
    _service?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => WikiFormList(
    padding: const EdgeInsets.all(16),
    children: [
      ContentReveal.grouped(
        BlogPanel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WikiSections(
                first: ArchivePart.staggered(
                  0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ArchiveText(
                        '宿舍区域',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final option in ['A', 'B', 'C', 'D'])
                            ChoiceChip(
                              label: ArchiveText('$option 区'),
                              showCheckmark: WikiStyle.classic(context),
                              selected: area == option,
                              shape: WikiStyle.classic(context)
                                  ? null
                                  : RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        area == option ? 24 : 10,
                                      ),
                                    ),
                              onSelected: active
                                  ? null
                                  : (_) => setState(() {
                                      area = option;
                                      message = '';
                                    }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                second: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ArchivePart.staggered(
                      1,
                      child: TextField(
                        enabled: !active,
                        keyboardType: TextInputType.number,
                        maxLength: 16,
                        decoration: InputDecoration(
                          labelText: '完整寝室号',
                          counterText: '',
                          prefixIcon: const Icon(Icons.meeting_room_outlined),
                          errorText: invalidRoom ? '请输入 3 至 16 位数字寝室号。' : null,
                        ),
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => submit(),
                        onChanged: (v) {
                          room = v.trim();
                          if (invalidRoom || message.isNotEmpty)
                            setState(() {
                              invalidRoom = false;
                              message = '';
                            });
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    ArchivePart.staggered(
                      2,
                      child: FilledButton.icon(
                        onPressed: active ? null : submit,
                        icon: Icon(
                          active ? Icons.verified_user_outlined : Icons.search,
                        ),
                        label: Text(active ? phase : '查询寝室'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          hue: 178,
          quiet: true,
        ),
      ),
      if (message.isNotEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: ContentReveal.grouped(
            Semantics(
              liveRegion: true,
              child: BlogPanel(
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    BlogIcon(
                      failed
                          ? Icons.info_outline
                          : active
                          ? Icons.verified_user_outlined
                          : Icons.apartment_outlined,
                      hue: failed ? 28 : 178,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ArchivePart(
                        travel: const Offset(-4, 0),
                        child: SelectableText(message),
                      ),
                    ),
                  ],
                ),
                hue: failed ? 28 : 178,
              ),
            ),
            revision: message,
          ),
        ),
      if (active) TextButton(onPressed: cancel, child: const Text('取消查询')),
    ],
  );
}
