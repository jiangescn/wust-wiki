import '../transport.dart';
import 'access.dart';
import 'data.dart';
import 'library_parser.dart';
import 'response.dart';

class LibraryService {
  LibraryService(this.access);

  final CampusAccess access;
  SchoolTransport get http => access.http;

  static final _libraryOrigin = Uri.parse('https://libsys.wust.edu.cn');
  static const _libraryService =
      'https://libsys.wust.edu.cn:443/meta-local/opac/cas/rosetta';

  Future<Object?> _libraryRequest(
    String path, {
    String method = 'GET',
    Map<String, String> parameters = const {},
    Object? body,
  }) async {
    final uri = _libraryOrigin.replace(
      path: path,
      queryParameters: parameters.isEmpty ? null : parameters,
    );
    final response = await http.send(
      uri,
      method: method,
      jsonBody: body,
      followRedirects: false,
    );
    if (response.status == 302 ||
        response.status == 401 ||
        response.uri.host == 'auth.wust.edu.cn')
      throw FoundationException('authentication_required', '图书馆会话未建立或已失效。');
    checkStatus(response);
    if (!sameOrigin(response.uri, uri))
      campusFail('unexpected_redirect', '图书馆跳转到非预期地址。');
    return libraryPayload(response.json);
  }

  Future<Map<String, dynamic>> query(
    String resource,
    Map<String, dynamic> options,
  ) async {
    final tgt = access.ticketProvider == null ? await access.tgt() : null;
    Future<Map<String, dynamic>> perform() => _libraryQuery(resource, options);
    try {
      return await perform();
    } on FoundationException catch (error) {
      if (error.code != 'authentication_required') rethrow;
      final ticket = await access.ticket(tgt, _libraryService);
      final exchange = await access.followWithin(
        Uri.parse(_libraryService).replace(queryParameters: {'ticket': ticket}),
        _libraryOrigin,
      );
      checkStatus(exchange);
      final index = await access.followWithin(
        _libraryOrigin.replace(path: '/meta-local/opac/cas/rosetta'),
        _libraryOrigin,
      );
      checkStatus(index);
      return await perform();
    }
  }

  Future<Map<String, dynamic>> _libraryQuery(
    String resource,
    Map<String, dynamic> options,
  ) async {
    access.onQuery?.call();
    const base = '/meta-local/opac';
    final page = pageOption(options),
        pageSize = pageOption(
          options,
          'pageSize',
          resource == 'library-requests'
              ? 5
              : resource == 'library-fines' ||
                    resource == 'library-booklist-books'
              ? 10
              : 100,
        );
    if (pageSize > 100)
      campusFail('invalid_pagination', '图书馆每页条数必须在 1 至 100 之间。');
    final parameters = {'page': '$page', 'pageSize': '$pageSize'};
    final links = [
      campusAction('账户资料', 'library-profile'),
      campusAction('当前借阅', 'library-loans'),
      campusAction('即将到期', 'library-loans', {'kind': 'overdue'}),
      campusAction('滞纳金与违章', 'library-fines'),
      campusAction('我的请求', 'library-requests'),
      campusAction('我的书单目录', 'library-search'),
    ];
    if (resource == 'library' || resource == 'library-profile') {
      final stats = campusMap(await _libraryRequest('$base/users/stats'));
      final rows = <Map<String, dynamic>>[campusRow('账户统计', stats)];
      final circulation = <String, Map<String, dynamic>>{};
      if (resource == 'library') {
        for (final item in [
          ('loans', '当前借阅', 'current'),
          ('overdue_soon', '即将到期', 'dueSoon'),
        ]) {
          final result = parseLibraryPage(
            await _libraryRequest(
              '$base/users/${item.$1}',
              parameters: parameters,
            ),
            page: page,
            pageSize: pageSize,
          );
          circulation[item.$3] = result;
          rows.add(
            campusRow(item.$2, {
              '总数': result['total'],
              '页码': result['currentPage'],
            }),
          );
          rows.addAll(
            campusRecords(result['items']).map(
              (record) => campusRow('${record['title'] ?? '书名缺失'}', record),
            ),
          );
        }
      }
      return {
        'title': resource == 'library-profile' ? '账户概览' : '图书馆',
        'rows': rows,
        'actions': links,
        'statistics': stats,
        if (circulation.isNotEmpty) 'circulation': circulation,
      };
    }
    if (resource == 'library-search') {
      final items = campusRecords(
        await _libraryRequest('$base/booklists/tree'),
      );
      final keyword = stringOption(options, 'keyword').trim();
      final filtered = items
          .where(
            (e) =>
                keyword.isEmpty ||
                campusDisplay(e['booklistName'])
                    .toLowerCase()
                    .contains(keyword.toLowerCase()),
          )
          .toList();
      return {
        'title': '我的书单目录',
        'rows': [
          for (final item in filtered)
            campusRow(
              '${item['booklistName'] ?? '未命名书单'}',
              item,
              resource: item['_id'] == null ? null : 'library-booklist',
              options: {'id': item['_id']?.toString()},
            ),
        ],
        'controls': [textControl('keyword', '书单目录名称筛选', keyword)],
        'actions': [campusAction('筛选目录', 'library-search')],
        'total': items.length,
      };
    }
    String? id;
    if (resource.startsWith('library-booklist')) {
      id = stringOption(options, 'id');
      if (!RegExp(r'^[A-Za-z0-9_~.-]+$').hasMatch(id) ||
          id == '.' ||
          id == '..')
        campusFail('invalid_booklist_id', '图书馆书单 ID 无效。');
      if (resource == 'library-booklist') {
        final info = campusMap(
          await _libraryRequest('$base/booklists/$id/info'),
        );
        return {
          'title': '${info['booklistName'] ?? '书单资料'}',
          'rows': [campusRow('书单资料', info)],
          'actions': [
            campusAction('书单内书目', 'library-booklist-books', {'id': id}),
          ],
        };
      }
    }
    final kind = stringOption(options, 'kind', 'current');
    if (resource == 'library-loans' && !['current', 'overdue'].contains(kind))
      campusFail('invalid_query', '图书馆借阅类别无效。');
    final path = switch (resource) {
      'library-loans' =>
        '$base/users/${kind == 'overdue' ? 'overdue_soon' : 'loans'}',
      'library-fines' => '$base/users/fines',
      'library-requests' => '$base/users/requests/list',
      'library-booklist-books' => '$base/booklists/$id/detls',
      _ => throw FoundationException('unknown_resource', '未知图书馆服务。'),
    };
    final raw = await _libraryRequest(
      path,
      method: resource == 'library-booklist-books' ? 'POST' : 'GET',
      parameters: resource == 'library-booklist-books'
          ? {}
          : {
              ...parameters,
              if (resource == 'library-requests') ...{
                'requestFlagStatus': 'all',
                'processStatus': '0',
              },
            },
      body: resource == 'library-booklist-books'
          ? {'page': page, 'pageSize': pageSize}
          : null,
    );
    final result = parseLibraryPage(
      raw,
      page: page,
      pageSize: pageSize,
      strict: resource != 'library-loans',
    );
    final current = result['currentPage'] as int;
    final totalPages = result['totalPage'] as int;
    return {
      'title': switch (resource) {
        'library-loans' => kind == 'overdue' ? '即将到期' : '当前借阅',
        'library-fines' => '滞纳金与违章',
        'library-requests' => '我的请求',
        _ => '书单书目',
      },
      'message': '第 $current / $totalPages 页，共 ${result['total']} 条。',
      'rows': [
        for (final item in campusRecords(result['items']))
          campusRow('${item['title'] ?? item['bookName'] ?? '记录'}', item),
      ],
      'controls': [
        textControl('page', '页码', current),
        textControl('pageSize', '每页条数（1 至 100）', pageSize),
        if (resource == 'library-loans')
          selectControl('kind', '借阅类别', kind, {
            'current': '当前借阅',
            'overdue': '即将到期',
          }),
      ],
      'actions': [
        campusAction('查询', resource, {if (id != null) 'id': id}),
        if (current > 1)
          campusAction('上一页', resource, {...options, 'page': current - 1}),
        if (current < totalPages)
          campusAction('下一页', resource, {...options, 'page': current + 1}),
      ],
      'page': result,
    };
  }
}
