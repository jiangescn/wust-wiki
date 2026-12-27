import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

import 'models.dart';
import 'transactions.dart';

enum CardBillType {
  all('-1', '全部'),
  meal('1', '消费'),
  topUp('2', '充值'),
  allowance('3', '补助'),
  transfer('4', '转账');

  const CardBillType(this.id, this.label);
  final String id, label;
}

enum CardInfo {
  lost('丢卡招领'),
  limits('消费限额'),
  water('用水服务');

  const CardInfo(this.title);
  final String title;
}

Never invalidCardData() =>
    throw const CardFailure('invalid_response', '一卡通返回的数据不完整，请刷新后重试。');

String? cardLabel(Object? value, {int limit = 512}) {
  if (value == null || value == '') return null;
  if (value is! String || value.length > limit) invalidCardData();
  return value.trim().isEmpty ? null : value.trim();
}

String cardId(Object? value) {
  if (value is int) return value.toString();
  if (value is! String ||
      value.trim() != value ||
      value.isEmpty ||
      value.length > 128 ||
      RegExp(r'[\x00-\x1f\x7f]').hasMatch(value))
    invalidCardData();
  return value;
}

int cardCount(Object? value) {
  final parsed = int.tryParse('$value');
  if (parsed == null || parsed < 0) invalidCardData();
  return parsed;
}

class CardBills {
  const CardBills(this.items, this.page, this.pages);
  final List<CardTransaction> items;
  final int page, pages;
  bool get hasNext => page + 1 < pages && page < 1000;

  /// School H5 returns integer fen. The Wiki endpoint already returns yuan.
  factory CardBills.parse(CardJson data, int page, {required bool viaWiki}) {
    final rows = data[viaWiki ? 'list' : 'rows'];
    final pages = cardCount(data[viaWiki ? 'totalPages' : 'totalpage']);
    if (rows is! List ||
        rows.length > 20 ||
        (rows.isNotEmpty && page >= pages) ||
        (viaWiki && (data['pageNo'] != page || data['pageSize'] != 20)))
      invalidCardData();
    return CardBills(
      rows.map((item) {
        final row = cardMap(item);
        final amount = viaWiki
            ? cardDecimal(row['amount'])
            : cardFenToYuan(row['txamt']);
        if (amount == null || (viaWiki && row['unit'] != '元'))
          invalidCardData();
        final name = cardLabel(row['mername']), type = cardLabel(row['txname']);
        return CardTransaction(
          name ?? type ?? '交易',
          cardLabel(row['txdate']) ?? '',
          amount,
          summary: type,
          merchant: name,
        );
      }).toList(),
      page,
      pages,
    );
  }
}

List<CardTradeType> readNoticeTypes(Object? raw) {
  if (raw is! List || raw.length > 200) invalidCardData();
  final ids = <String>{};
  return raw.map((item) {
    final row = cardMap(item);
    if (!ids.add(cardId(row['id']))) invalidCardData();
    return CardTradeType(
      row['id'],
      cardLabel(row['name']) ?? invalidCardData(),
    );
  }).toList();
}

class CardNotice {
  const CardNotice(this.id, this.title, this.caption, this.content);
  final String id, title, caption;
  final String? content;
  factory CardNotice.parse(
    Object? raw, {
    String? expectedId,
    bool viaWiki = false,
  }) {
    final row = cardMap(raw);
    final id = cardId(row['id'] ?? expectedId);
    String? text;
    if (expectedId != null) {
      if (id != expectedId) invalidCardData();
      if (viaWiki) {
        if (row['contentFormat'] != 'plain-text' ||
            row['contentText'] is! String)
          invalidCardData();
        text = cardLabel(row['contentText'], limit: 20000) ?? '';
      } else {
        text = _plainText(row['content']);
      }
    }
    return CardNotice(
      id,
      cardLabel(row['title']) ?? invalidCardData(),
      [
        for (final key in ['typeName', 'department', 'publisher', 'publishAt'])
          if (cardLabel(row[key]) case final String s) s,
      ].toSet().join(' · '),
      text,
    );
  }

  static String _plainText(Object? raw) {
    if (raw is! String || raw.length > 100000) invalidCardData();
    final doc = html.parseFragment(raw);
    for (final el in doc.querySelectorAll(
      'script,style,iframe,template,noscript,object,embed,svg,math,head',
    )) {
      el.remove();
    }
    for (final el in doc.querySelectorAll(
      'br,p,div,li,section,article,tr,hr,h1,h2,h3,h4',
    )) {
      el.append(dom.Text('\n'));
    }
    final text = (doc.text ?? '')
        .replaceAll(RegExp(r'[\t \u00a0]+'), ' ')
        .replaceAll(RegExp(r' *\n *'), '\n')
        .replaceAll(RegExp(r'\n{3,}'), '\n\n')
        .trim();
    if (text.length > 20000) invalidCardData();
    return text;
  }
}

class CardNotices {
  const CardNotices(this.items, this.page, this.total);
  final List<CardNotice> items;
  final int page, total;
  bool get hasNext => (page + 1) * 10 < total && page < 1000;
  factory CardNotices.parse(CardJson data, int page) {
    final rows = data['list'], total = cardCount(data['totalCount']);
    if (rows is! List ||
        rows.length > 10 ||
        total < rows.length ||
        data['pageNo'] != null && data['pageNo'] != page)
      invalidCardData();
    final list = rows.map((r) => CardNotice.parse(r)).toList();
    if (list.map((n) => n.id).toSet().length != list.length) invalidCardData();
    return CardNotices(list, page, total);
  }
}

Map<String, String> lostDetails(CardJson? row) => row == null
    ? const {}
    : {
        '招领状态': '有招领记录',
        for (final field in const {
          'publishTime': '登记时间',
          'address': '领取地点',
          'contactUsername': '联系人',
          'tel': '联系电话',
        }.entries)
          if (cardLabel(row[field.key]) case final String s) field.value: s,
      };

String _flag(Object? value) => switch (value) {
  true || 1 || '1' || 'true' => '已开启',
  false || 0 || '0' || 'false' => '未开启',
  _ => '未提供',
};

Map<String, String> limitDetails(CardJson user) => {
  for (final item in const {
    'maxAmtCard': '实体卡单次限额',
    'maxAmtTotalCard': '实体卡每日限额',
    'maxAmtQrcode': '虚拟卡单次限额',
    'maxAmtTotalQrcode': '虚拟卡每日限额',
  }.entries)
    item.value: switch (cardDecimal(user[item.key])) {
      final String amount => '$amount 元',
      _ => '未提供',
    },
};

Map<String, String> waterDetails(CardJson row) => {
  if (cardLabel(row['waterTitle']) case final String s) '服务名称': s,
  '扫码用水': _flag(row['enableScan']),
  '蓝牙用水': _flag(row['enableBluetooth']),
  '房间预约': _flag(row['roomAppoint']),
};
