import '../transport.dart';
import 'access.dart';
import 'data.dart';
import 'response.dart';
import 'second_class_parser.dart';

class SecondClassService {
  SecondClassService(this.access);

  final CampusAccess access;
  SchoolTransport get http => access.http;

  Future<Map<String, dynamic>> query() async {
    final tgt = access.ticketProvider == null ? await access.tgt() : null;
    final origin = Uri.parse('https://xg.wust.edu.cn');
    const entry = 'https://xg.wust.edu.cn/xsfw/sys/dektapp/*default/index.do';
    Future<Object?> request(
      String path, [
      Map<String, String> parameters = const {},
    ]) async {
      final uri = origin.replace(
        path: path,
        queryParameters: parameters.isEmpty ? null : parameters,
      );
      final response = await http.send(
        uri,
        method: 'POST',
        form: {},
        headers: {
          'Accept': 'application/json',
          'X-Requested-With': 'XMLHttpRequest',
          'Referer': entry,
          'Origin': 'https://xg.wust.edu.cn',
        },
        followRedirects: false,
      );
      if (response.status == 401 ||
          (response.status >= 300 && response.status < 400) ||
          response.headers['content-type']?.toLowerCase().contains(
                'text/html',
              ) ==
              true)
        throw FoundationException('authentication_required', '第二课堂会话未建立或已失效。');
      checkStatus(response);
      if (!sameOrigin(response.uri, origin) || response.uri.path != uri.path)
        campusFail('unexpected_redirect', '第二课堂跳转到非预期地址。');
      return response.json;
    }

    Future<Map<String, dynamic>> perform() async {
      access.onQuery?.call();
      final config = campusMap(
        await request('/xsfw/sys/swpubapp/indexmenu/getAppConfig.do', {
          'appId': '5446046383738452',
          'appName': 'dektapp',
        }),
      );
      if (!config.containsKey('MODULES'))
        campusFail('invalid_response', '第二课堂应用初始化失败。');
      final grades = await request(
        '/xsfw/sys/dektapp/modules/cjdcxManage/getCj.do',
      );
      final summary = await request(
        '/xsfw/sys/dektapp/modules/cjdcxManage/getSzfzpj.do',
      );
      return parseSecondClass(grades, summary);
    }

    Map<String, dynamic> transcript;
    try {
      transcript = await perform();
    } on FoundationException catch (error) {
      if (error.code != 'authentication_required') rethrow;
      final ticket = await access.ticket(tgt, entry);
      final response = await access.followWithin(
        Uri.parse(entry).replace(queryParameters: {'ticket': ticket}),
        origin,
      );
      checkStatus(response);
      transcript = await perform();
    }
    return {
      'title': '第二课堂成绩',
      'rows': [
        campusRow('综合评价', {
          '已获学分': transcript['earnedCredits'],
          '评价': transcript['evaluation'],
        }),
        for (final category in campusRecords(transcript['categories']))
          campusRow(category['name'] as String, {
            '类别编号': category['id'],
            '要求学分': category['requiredCredits'],
            '已获学分': category['earnedCredits'],
            for (final requirement in campusRecords(
              category['requirements'],
            )) ...{
              '${requirement['kind'] == 'required' ? '必修' : '选修'}要求':
                  requirement['requiredCredits'],
              '${requirement['kind'] == 'required' ? '必修' : '选修'}已获':
                  requirement['earnedCredits'],
              '${requirement['kind'] == 'required' ? '必修' : '选修'}剩余':
                  requirement['remainingCredits'],
              '${requirement['kind'] == 'required' ? '必修' : '选修'}完成':
                  requirement['isCompleted'] == true ? '是' : '否',
            },
          }),
      ],
      'transcript': transcript,
    };
  }
}
