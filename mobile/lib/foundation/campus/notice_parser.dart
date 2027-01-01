import 'dart:convert';
import 'dart:math' as math;

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'data.dart';
import 'html_text.dart';

const noticeSources = <String, Map<String, String>>{
  'campus': {'name': '校园通知', 'url': 'https://www.wust.edu.cn/index/tzgg.htm'},
  'academicAffairs': {
    'name': '教务通知',
    'url': 'https://jwc.wust.edu.cn/tzgg.htm',
  },
  'studentAffairs': {'name': '学工通知', 'url': 'https://xgc.wust.edu.cn/tzgg.htm'},
  'research': {'name': '科研通知', 'url': 'https://kjc.wust.edu.cn/tzgg.htm'},
  'graduateSchool': {
    'name': '研究生院通知',
    'url': 'https://ysxy.wust.edu.cn/tzgg.htm',
  },
};

Uri? resolveNoticeURL(String value, Uri base) {
  if (value.trim().isEmpty) return null;
  if (campusURLHasUserInfo(value)) return null;
  final parsed = Uri.tryParse(value.trim());
  if (parsed == null) return null;
  final uri = base.resolveUri(parsed);
  return ['http', 'https'].contains(uri.scheme) &&
          uri.host.isNotEmpty &&
          uri.userInfo.isEmpty &&
          !uri.authority.contains('@')
      ? uri
      : null;
}

bool isUniversityURL(Uri uri) =>
    ['http', 'https'].contains(uri.scheme) &&
    uri.userInfo.isEmpty &&
    !uri.authority.contains('@') &&
    [80, 443].contains(uri.port) &&
    (uri.host == 'wust.edu.cn' || uri.host.endsWith('.wust.edu.cn'));

bool isNoticeArticle(Uri uri) =>
    RegExp(r'/info/[0-9]+/[0-9]+\.htm$').hasMatch(uri.path) ||
    (uri.path.endsWith('/info.jsp') &&
        uri.queryParametersAll['urltype']?.contains('news.NewsContentUrl') ==
            true);

bool isNoticeList(Uri uri, String source) {
  final definition = noticeSources[source];
  if (definition == null) return false;
  final base = Uri.parse(definition['url']!);
  final prefix = '${base.path.substring(0, base.path.length - 4)}/';
  return isUniversityURL(uri) &&
      uri.host == base.host &&
      !uri.hasQuery &&
      (uri.path == base.path ||
          (uri.path.startsWith(prefix) &&
              RegExp(r'^[0-9]+\.htm$')
                  .hasMatch(uri.path.substring(prefix.length))));
}

String? noticeDate(String text, {bool exact = false}) =>
    campusDate(text, exact: exact);

class CampusNoticePolicy {
  CampusNoticePolicy({
    this.excluded = const ['1980-01-01'],
    this.earliest,
    this.latest,
  }) {
    if ([
          ...excluded,
          if (earliest != null) earliest!,
          if (latest != null) latest!,
        ].any((value) => noticeDate(value, exact: true) == null) ||
        (earliest != null &&
            latest != null &&
            earliest!.compareTo(latest!) > 0)) {
      campusFail('invalid_date_policy', '通知日期过滤配置无效。');
    }
  }
  final List<String> excluded;
  final String? earliest;
  final String? latest;
  bool allows(String value) =>
      !excluded.contains(value) &&
      (earliest == null || value.compareTo(earliest!) >= 0) &&
      (latest == null || value.compareTo(latest!) <= 0);
}

String _ownText(Element node) =>
    node.nodes.whereType<Text>().map((n) => n.text).join().trim();

String? _rowDate(Element row) {
  final year = row.querySelector('.news_date_yy');
  final monthDay = row.querySelector('.news_date_md');
  if (year != null && monthDay != null)
    return noticeDate(
      '${campusElementText(year)}-${campusElementText(monthDay)}',
    );
  for (final node in row.querySelectorAll('time, .time, .date')) {
    return noticeDate(
      node.attributes['datetime']?.isNotEmpty == true
          ? node.attributes['datetime']!
          : campusElementText(node),
    );
  }
  for (final node in row.querySelectorAll('span')) {
    final text = campusElementText(node);
    if (RegExp(
      r'^[\[【(]?\s*[0-9]{4}\s*[-年/.]\s*[0-9]{1,2}\s*[-月/.]\s*[0-9]{1,2}日?\s*[\]】)]?$',
    ).hasMatch(text)) {
      return noticeDate(text);
    }
  }
  return noticeDate(_ownText(row));
}

Map<String, dynamic> parseNoticeList(
  String source,
  Uri uri,
  String input, {
  CampusNoticePolicy? policy,
}) {
  if (!isNoticeList(uri, source))
    campusFail('unsupported_url', '通知列表地址不在支持范围内。');
  policy ??= CampusNoticePolicy();
  final document = html.parse(input);
  var rows = document.querySelectorAll(
    '.news_list_date li, .new_list .liebiao li',
  );
  if (rows.isEmpty) rows = document.querySelectorAll('li');
  final items = <Map<String, dynamic>>[];
  final seen = <String>{};
  var recognized = 0;
  var filtered = 0;
  for (final row in rows) {
    for (final link in row.querySelectorAll('a[href]')) {
      final url = resolveNoticeURL(link.attributes['href']!, uri);
      if (url == null || !isNoticeArticle(url)) continue;
      recognized++;
      final date = _rowDate(row);
      if (date == null || !policy.allows(date)) {
        filtered++;
        break;
      }
      if (!seen.add('$url')) break;
      final nested = link.querySelector('.news_title, .title, h3');
      final title = [
        link.attributes['title']?.trim() ?? '',
        _ownText(link),
        if (nested != null) campusElementText(nested),
        campusElementText(link),
      ].firstWhere((s) => s.isNotEmpty, orElse: () => '');
      if (title.isEmpty) campusFail('title_not_found', '没有识别到通知标题。');
      items.add({
        'source': source,
        'title': title,
        'url': '$url',
        'publishedDate': date,
      });
      break;
    }
  }
  if (recognized == 0) campusFail('list_not_found', '没有识别到通知列表，无法确认是空列表。');
  final pages = document.querySelector('.p_pages');
  final numbers =
      pages
          ?.querySelectorAll('.p_no, .p_no_d')
          .map((n) => int.tryParse(campusElementText(n)))
          .whereType<int>()
          .where((n) => n > 0)
          .toList() ??
      <int>[];
  final current = pages?.querySelector('.p_no_d');
  String? previous;
  String? next;
  for (final link in pages?.querySelectorAll('a[href]') ?? <Element>[]) {
    final url = resolveNoticeURL(link.attributes['href']!, uri);
    if (url == null || url == uri || !isNoticeList(url, source)) continue;
    if (['上页', '上一页'].contains(campusElementText(link))) previous = '$url';
    if (['下页', '下一页'].contains(campusElementText(link))) next = '$url';
  }
  return {
    'source': source,
    'url': '$uri',
    'items': items,
    'previousPageURL': previous,
    'nextPageURL': next,
    'currentPage': current != null
        ? int.tryParse(campusElementText(current))
        : (uri.path == Uri.parse(noticeSources[source]!['url']!).path
              ? 1
              : null),
    'totalPages': numbers.isEmpty ? null : numbers.reduce(math.max),
    'filteredItemCount': filtered,
  };
}

bool _attachment(Uri url) =>
    url.path.endsWith('/download.jsp') ||
    [
      'pdf',
      'doc',
      'docx',
      'xls',
      'xlsx',
      'ppt',
      'pptx',
      'zip',
      'rar',
      '7z',
      'txt',
      'csv',
    ].contains(url.path.split('.').last.toLowerCase());

Map<String, dynamic> parseNoticeDetail(
  String input,
  Map<String, dynamic> summary,
  Uri uri, {
  CampusNoticePolicy? policy,
}) {
  policy ??= CampusNoticePolicy();
  final document = html.parse(input);
  final body = document.querySelector(
    '#vsb_content, .v_news_content, [id^=vsb_content_]',
  );
  if (body == null) campusFail('body_not_found', '没有识别到通知正文。');
  final titles = [
    ...document
        .querySelectorAll(
          'meta[name=pageTitle], meta[name=ArticleTitle], meta[property="og:title"]',
        )
        .map((n) => n.attributes['content']?.trim() ?? ''),
    ...document
        .querySelectorAll(
          '.cotit, h1.title-center, .article-title, .news-title, h1',
        )
        .map(campusElementText),
    '${summary['title'] ?? ''}'.trim(),
  ];
  final title = titles.firstWhere((s) => s.isNotEmpty, orElse: () => '');
  if (title.isEmpty) campusFail('title_not_found', '没有识别到通知标题。');
  String? date;
  final dates = [
    ...document
        .querySelectorAll(
          'meta[name=PubDate], meta[name=pubdate], meta[property="article:published_time"]',
        )
        .map((n) => n.attributes['content'] ?? ''),
    ...document
        .querySelectorAll(
          '.showdate, .sjkk, .article-date, .news-date, .info-date',
        )
        .map(campusElementText),
  ];
  for (final value in dates) {
    if (value.trim().isEmpty) continue;
    date = noticeDate(value);
    if (date == null) campusFail('missing_publication_date', '通知发布日期无效。');
    break;
  }
  if (date == null) {
    final preceding =
        body.parent?.children.takeWhile((n) => n != body).toList().reversed ??
        <Element>[];
    for (final node in preceding) {
      final value = campusElementText(node);
      if (['发布时间', '发布日期', '浏览次数', '点击'].any(value.contains)) {
        date = noticeDate(value);
        if (date == null) campusFail('missing_publication_date', '通知发布日期无效。');
        break;
      }
    }
  }
  date ??= noticeDate('${summary['publishedDate'] ?? ''}', exact: true);
  if (date == null) campusFail('missing_publication_date', '通知没有有效发布日期。');
  if (!policy.allows(date))
    campusFail('filtered_publication_date', '通知发布日期被当前规则排除。');
  final images = <Map<String, dynamic>>[];
  final attachments = <Map<String, dynamic>>[];
  final links = <Map<String, dynamic>>[];
  final documents = <Map<String, dynamic>>[];
  final seenImages = <String>{},
      seenAttachments = <String>{},
      seenLinks = <String>{},
      seenDocuments = <String>{};
  for (final node in body.querySelectorAll('img')) {
    final lazy = node.attributes['data-src'] ?? '';
    final url = resolveNoticeURL(
      lazy.isEmpty ? node.attributes['src'] ?? '' : lazy,
      uri,
    );
    if (url != null && seenImages.add('$url'))
      images.add({'url': '$url', 'alt': node.attributes['alt']?.trim()});
  }
  for (final node in (body.parent ?? body).querySelectorAll('a[href]')) {
    final url = resolveNoticeURL(node.attributes['href']!, uri);
    if (url != null && _attachment(url) && seenAttachments.add('$url'))
      attachments.add({
        'title': campusElementText(node).isEmpty
            ? url.pathSegments.last
            : campusElementText(node),
        'url': '$url',
      });
  }
  for (final node in body.querySelectorAll('a[href]')) {
    final url = resolveNoticeURL(node.attributes['href']!, uri);
    if (url != null && !_attachment(url) && seenLinks.add('$url'))
      links.add({
        'title': campusElementText(node).isEmpty
            ? '$url'
            : campusElementText(node),
        'url': '$url',
      });
  }
  final embedded = [
    ...body
        .querySelectorAll('iframe[src], embed[src], object[data]')
        .map((n) => n.attributes[n.localName == 'object' ? 'data' : 'src']!),
    for (final script in body.querySelectorAll('script'))
      ...RegExp("showVsbpdfIframe\\(\\s*[\"']([^\"']+)[\"']")
          .allMatches(script.text)
          .map((m) => m[1]!),
  ];
  for (final value in embedded) {
    final url = resolveNoticeURL(value, uri);
    if (url == null ||
        !url.path.toLowerCase().endsWith('.pdf') ||
        !seenDocuments.add('$url'))
      continue;
    documents.add({'url': '$url', 'sourceURL': '$uri'});
    if (seenAttachments.add('$url'))
      attachments.add({'title': '正文 PDF', 'url': '$url'});
  }
  final paragraphs = campusParagraphs(body);
  return {
    'summary': {
      ...summary,
      'title': title,
      'publishedDate': date,
      'url': '$uri',
    },
    'text': paragraphs.join('\n\n'),
    'paragraphs': paragraphs,
    'images': images,
    'attachments': attachments,
    'links': links,
    'documents': documents,
  };
}

void validateNoticePDF(
  Uri uri,
  Uri source,
  List<int> bytes, {
  int maximumBytes = 20 * 1024 * 1024,
}) {
  if (!isUniversityURL(uri) ||
      !uri.path.toLowerCase().endsWith('.pdf') ||
      !isUniversityURL(source) ||
      !isNoticeArticle(source))
    campusFail('unsupported_url', 'PDF 地址不在支持范围内。');
  if (maximumBytes <= 0) campusFail('invalid_configuration', 'PDF 容量配置无效。');
  if (bytes.length > maximumBytes)
    campusFail('document_too_large', 'PDF 超过允许的容量。');
  if (bytes.length < 5 ||
      ascii.decode(bytes.take(5).toList(), allowInvalid: true) != '%PDF-')
    campusFail('invalid_document', '服务器未返回有效 PDF。');
}
