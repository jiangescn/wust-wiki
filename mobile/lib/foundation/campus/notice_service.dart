import 'dart:convert';

import '../platform.dart';
import '../transport.dart';
import 'data.dart';
import 'notice_parser.dart';
import 'response.dart';

class NoticeService {
  NoticeService(this.http, this.platform);

  final SchoolTransport http;
  final FoundationPlatform platform;

  static CampusNoticePolicy _noticePolicy(Map<String, dynamic> options) {
    final excluded = options['excludedDates'];
    if (excluded != null &&
        (excluded is! List || excluded.any((v) => v is! String)))
      campusFail('invalid_date_policy', '通知日期过滤配置无效。');
    return CampusNoticePolicy(
      excluded: excluded == null
          ? const ['1980-01-01']
          : List<String>.from(excluded as List),
      earliest: options['earliestDate'] == null
          ? null
          : stringOption(options, 'earliestDate'),
      latest: options['latestDate'] == null
          ? null
          : stringOption(options, 'latestDate'),
    );
  }

  static Map<String, dynamic> _policyOptions(Map<String, dynamic> options) => {
    for (final key in ['excludedDates', 'earliestDate', 'latestDate'])
      if (options.containsKey(key)) key: options[key],
  };

  Future<SchoolResponse> _noticeHTML(Uri uri) async {
    if (!isUniversityURL(uri)) campusFail('unsupported_url', '通知地址不在学校网站范围内。');
    final response = await http.send(uri);
    checkStatus(response);
    if (!isUniversityURL(response.uri))
      campusFail('unexpected_redirect', '通知跳转到非学校网站。');
    return response;
  }

  Future<String> _noticeText(SchoolResponse response) async {
    try {
      return utf8.decode(response.bytes);
    } on FormatException {
      final match = RegExp(
        r'''charset\s*=\s*["']?([a-z0-9_-]+)''',
        caseSensitive: false,
      ).firstMatch(response.headers['content-type'] ?? '');
      if (match == null ||
          !['gbk', 'gb2312', 'gb18030'].contains(match[1]!.toLowerCase())) {
        campusFail('invalid_encoding', '通知页面编码无法识别。');
      }
      Map<String, dynamic> decoded;
      try {
        decoded = await platform.invoke('decodeText', {
          'data': base64Encode(response.bytes),
          'charset': 'GB18030',
        });
      } on FoundationException catch (error) {
        if (error.code == 'cancelled') rethrow;
        campusFail('invalid_encoding', '通知页面编码转换失败。');
      }
      if (decoded['text'] is! String)
        campusFail('invalid_encoding', '通知页面编码转换失败。');
      return decoded['text'] as String;
    }
  }

  Future<Map<String, dynamic>> list(Map<String, dynamic> options) async {
    final source = stringOption(options, 'source', 'campus');
    if (!noticeSources.containsKey(source))
      campusFail('invalid_query', '通知来源无效。');
    final requestedURL = stringOption(options, 'url');
    final uri = serviceUri(
      requestedURL.isEmpty ? noticeSources[source]!['url']! : requestedURL,
    );
    if (!isNoticeList(uri, source))
      campusFail('unsupported_url', '通知列表地址不在支持范围内。');
    final policy = _noticePolicy(options);
    final response = await _noticeHTML(uri);
    if (!isNoticeList(response.uri, source))
      campusFail('unexpected_redirect', '通知列表跳转到非预期页面。');
    final page = parseNoticeList(
      source,
      response.uri,
      await _noticeText(response),
      policy: policy,
    );
    final policyOptions = _policyOptions(options);
    return {
      'title': noticeSources[source]!['name'],
      'message':
          '第 ${page['currentPage'] ?? '未知'} / ${page['totalPages'] ?? '未知'} 页。日期规则排除 ${page['filteredItemCount']} 条。',
      'rows': [
        for (final item in campusRecords(page['items']))
          campusRow(
            item['title'] as String,
            {'发布日期': item['publishedDate'], '原文': item['url']},
            resource: 'notice-detail',
            options: {...item, ...policyOptions},
          ),
      ],
      'controls': [
        selectControl('source', '通知来源', source, {
          for (final entry in noticeSources.entries)
            entry.key: entry.value['name']!,
        }),
      ],
      'actions': [
        campusAction('查询来源首页', 'notices', {'url': '', ...policyOptions}),
        if (page['previousPageURL'] != null)
          campusAction('上一页', 'notices', {
            'source': source,
            'url': page['previousPageURL'],
            ...policyOptions,
          }),
        if (page['nextPageURL'] != null)
          campusAction('下一页', 'notices', {
            'source': source,
            'url': page['nextPageURL'],
            ...policyOptions,
          }),
      ],
      'page': page,
    };
  }

  Future<Map<String, dynamic>> detail(Map<String, dynamic> options) async {
    final uri = serviceUri(stringOption(options, 'url'));
    if (!isUniversityURL(uri) || !isNoticeArticle(uri))
      campusFail('unsupported_url', '通知正文地址不在支持范围内。');
    final date = noticeDate(
      stringOption(options, 'publishedDate'),
      exact: true,
    );
    if (date == null) campusFail('missing_publication_date', '通知没有有效发布日期。');
    final policy = _noticePolicy(options);
    if (!policy.allows(date))
      campusFail('filtered_publication_date', '通知日期被当前规则排除。');
    final response = await _noticeHTML(uri);
    if (!isNoticeArticle(response.uri))
      campusFail('unexpected_redirect', '通知正文跳转到非预期页面。');
    final detail = parseNoticeDetail(
      await _noticeText(response),
      {
        'title': stringOption(options, 'title'),
        'source': stringOption(options, 'source', 'campus'),
        'publishedDate': date,
      },
      response.uri,
      policy: policy,
    );
    final summary = campusMap(detail['summary']);
    return {
      'title': summary['title'],
      'message': detail['text'].toString().isEmpty
          ? '网页没有纯文本正文，请查看 PDF、图片或附件。'
          : null,
      'rows': [
        campusRow('通知正文', {
          '发布日期': summary['publishedDate'],
          '原文': summary['url'],
          '正文': detail['text'],
        }),
        for (final image in campusRecords(detail['images']))
          campusRow('图片', {'说明': image['alt'], '地址': image['url']}),
        for (final link in [
          ...campusRecords(detail['attachments']),
          ...campusRecords(detail['links']),
        ])
          campusRow(
            link['title'] as String,
            {'地址': link['url']},
            resource:
                isUniversityURL(Uri.parse(link['url'] as String)) &&
                    (link['url'] as String)
                        .split('?')
                        .first
                        .toLowerCase()
                        .endsWith('.pdf')
                ? 'notice-file'
                : null,
            options: {
              'url': link['url'],
              'sourceURL': '${response.uri}',
              'name': link['title'],
            },
          ),
      ],
      'actions': [
        for (final doc in campusRecords(detail['documents']))
          campusAction('下载原始 PDF', 'notice-file', doc),
      ],
      'detail': detail,
    };
  }

  Future<Map<String, dynamic>> file(Map<String, dynamic> options) async {
    final uri = serviceUri(stringOption(options, 'url')),
        source = serviceUri(stringOption(options, 'sourceURL'));
    if (!isUniversityURL(uri) ||
        !uri.path.toLowerCase().endsWith('.pdf') ||
        !isUniversityURL(source) ||
        !isNoticeArticle(source))
      campusFail('unsupported_url', 'PDF 地址不在支持范围内。');
    final response = await http.send(uri, headers: {'Referer': '$source'});
    checkStatus(response);
    if (!isUniversityURL(response.uri))
      campusFail('unexpected_redirect', 'PDF 跳转到非学校网站。');
    validateNoticePDF(uri, source, response.bytes);
    final name = stringOption(
      options,
      'name',
      uri.pathSegments.last,
    ).replaceAll(RegExp(r'[/\\\x00-\x1f]'), '_');
    return {
      'title': '通知 PDF',
      'rows': [
        campusRow(name, {'大小': '${response.bytes.length} 字节', '来源': '$source'}),
      ],
      'files': [
        {
          'name': name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf',
          'mime': 'application/pdf',
          'base64': base64Encode(response.bytes),
        },
      ],
    };
  }
}
