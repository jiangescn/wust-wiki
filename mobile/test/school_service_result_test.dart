import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:wust_wiki/school_service_privacy.dart';
import 'package:wust_wiki/school_service_result.dart' as service;

void main() {
  test('只重试非敏感字段，重叠的验证码整段遮挡，首次提交内容不变', () {
    final options = {
      'action': 'login',
      'page': 2,
      'fields': [
        {'name': '验证码', 'value': '2468'},
        {
          'nested': {'pinEntry': '246810', 'term': 'spring'},
        },
        {'type': 'password', 'key': 'entry', 'value': 'only-this-request'},
        {'Authorization': 'one-use-header'},
      ],
    };
    const keys = {'pinEntry'};
    final before = jsonEncode(options);
    final values = submittedSecrets(options, keys);
    expect(redactText('246810 / 2468', values), '•••• / ••••');
    final retry = retryOptions('laundry-login', options, keys);
    expect(jsonEncode(options), before);
    expect(retry['page'], 2);
    expect(retry['fields'][1]['nested']['term'], 'spring');
    expect(retry.containsKey('action'), isFalse);
    for (final secret in [
      '2468',
      '246810',
      'only-this-request',
      'one-use-header',
    ]) {
      expect(values, contains(secret));
      expect(jsonEncode(retry), isNot(contains(secret)));
    }
  });

  test('响应保留控件定义和文件内容，隐藏按钮参数与嵌套回显', () {
    final result = redactResult(
      {
        'controls': [
          {'key': 'pinInput', 'type': 'password', 'value': 'hidden'},
        ],
        'actions': [
          {
            'resource': 'library',
            'options': {
              'smsCode': '4321',
              'pinInput': 'response-only',
              'page': '3',
            },
          },
        ],
        'detail': {
          'paragraphs': ['失败 4321'],
        },
        'files': [
          {'base64': '4321', 'mime': 'application/pdf'},
        ],
      },
      ['4321'],
      {},
    );
    expect(result['controls'][0]['key'], 'pinInput');
    expect(result['controls'][0]['value'], isEmpty);
    expect(jsonEncode(result), isNot(contains('response-only')));
    expect(result['actions'][0]['options'], {'page': '3'});
    expect(service.readBody(result), '失败 ••••');
    expect(result['files'][0]['base64'], '4321');
    service.validate(result);
  });

  test('重建复用当前正文和表格，替换结果后重新解析', () {
    final data = {
      'html': '<script>ignore()</script><p>正文</p>',
      'rows': [
        {
          'title': '第一条',
          'detail': {
            'paragraphs': ['甲', '乙'],
          },
        },
      ],
    };
    final first = service.ServiceResult(data, '通知');
    final rows = first.rows;
    expect(first.body, '正文');
    expect(first.rowBody(rows.single), '甲\n\n乙');
    for (var i = 0; i < 20; i++) {
      expect(first.rows, same(rows));
      expect(first.controls, same(first.controls));
      expect(first.rowBody(rows.single), same(first.rowBody(rows.single)));
    }
    final second = service.ServiceResult({...data, 'html': '新版'}, '通知');
    expect(second.body, '新版');
    expect(second.rows, isNot(same(rows)));
    expect(first.body, '正文');
  });
}
