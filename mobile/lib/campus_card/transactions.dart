import 'models.dart';

class CardTradeType {
  const CardTradeType(this.id, this.name);
  final Object id;
  final String name;
  static List<CardTradeType> parse(Object? raw) {
    if (raw is! List) throw const CardFailure('invalid_response', '学校未返回交易分类。');
    final seen = <Object>{};
    return raw.map((value) {
      final row = cardMap(value), id = row['type'], name = row['name'];
      if ((id is! String && id is! int) ||
          name is! String ||
          name.isEmpty ||
          !seen.add(id))
        throw const CardFailure('invalid_response', '学校交易分类格式异常。');
      return CardTradeType(id, name);
    }).toList();
  }
}

class CardWallet {
  const CardWallet(this.id, this.name, this.balance);
  final Object id;
  final String name;
  final String? balance;
}

class CardTradeConfig {
  const CardTradeConfig(this.wallets, this.types);
  final List<CardWallet> wallets;
  final List<CardTradeType> types;
  static CardTradeConfig parse(Object? raw) {
    final config = cardMap(raw);
    if (config['accTypes'] is! List)
      throw const CardFailure('invalid_response', '学校未返回账户列表。');
    final seen = <Object>{};
    final wallets = (config['accTypes'] as List).map((item) {
      final row = cardMap(item), id = row['typeCode'], name = row['typeName'];
      if ((id is! String && id is! int) ||
          name is! String ||
          name.isEmpty ||
          !seen.add(id))
        throw const CardFailure('invalid_response', '学校账户信息格式异常。');
      return CardWallet(id, name, cardDecimal(row['balance']));
    }).toList();
    return CardTradeConfig(wallets, CardTradeType.parse(config['tradeTypes']));
  }
}

class CardTransaction {
  const CardTransaction(
    this.subject,
    this.date,
    this.amount, {
    this.summary,
    this.merchant,
    this.balance,
    this.reference,
    this.direction,
  });
  final String subject, date;
  final String? amount;
  final String? summary, merchant, balance, reference, direction;
}

class CardTransactionPage {
  const CardTransactionPage(this.items, this.total, this.pageNo, this.pageSize);
  final List<CardTransaction> items;
  final int total, pageNo, pageSize;
  bool get hasNext => pageNo < 1000 && (pageNo + 1) * pageSize < total;
  static CardTransactionPage parse(
    Object? raw,
    int page,
    int size, {
    bool ledger = false,
    bool viaWiki = false,
  }) {
    final data = cardMap(raw),
        total = int.tryParse('${cardMap(raw)['totalCount']}');
    if (data['list'] is! List ||
        total == null ||
        total < 0 ||
        (data['list'] as List).length > size)
      throw const CardFailure('invalid_response', '学校交易记录格式异常。');
    final items = (data['list'] as List).map((item) {
      final row = cardMap(item);
      String? text(String field) {
        final value = row[field];
        return value is String && value.isNotEmpty ? value : null;
      }

      final name = text('merchantName') ?? text('summary') ?? '交易';
      var amount = cardDecimal(row['amt']);
      String? direction;
      if (ledger && viaWiki) {
        direction = switch (row['direction']) {
          'expense' => '支出',
          'income' => '收入',
          _ => null,
        };
      } else if (ledger) {
        if (row['in']?.toString() == '0') direction = '支出';
        if (row['in']?.toString() == '1') direction = '收入';
        if (amount != null && direction != null)
          amount =
              '${direction == '支出' ? '-' : '+'}${amount.replaceFirst(RegExp(r'^[+-]'), '')}';
      } else if (amount != null) {
        direction = amount.startsWith('-') ? '支出' : '收入';
      }
      return CardTransaction(
        name,
        text('date') ?? '',
        amount,
        summary: text('summary'),
        balance: cardDecimal(row['balance']),
        reference: text('journo'),
        direction: direction,
      );
    }).toList();
    return CardTransactionPage(items, total, page, size);
  }
}

String cardDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';

String? cardFenToYuan(Object? raw) {
  if (raw is num && (!raw.isFinite || raw.abs() > 9007199254740991))
    return null;
  final text = raw is num && raw.isFinite && raw == raw.truncateToDouble()
      ? raw.toStringAsFixed(0)
      : raw?.toString();
  if (text == null || text.length > 64 || !RegExp(r'^[+-]?\d+$').hasMatch(text))
    return null;
  final fen = BigInt.parse(text), hundred = BigInt.from(100);
  return '${fen.isNegative ? '-' : ''}${fen.abs() ~/ hundred}.${(fen.abs() % hundred).toString().padLeft(2, '0')}';
}

class CardSpendGroup {
  const CardSpendGroup(this.name, this.count, this.amount);
  final String name;
  final int? count;
  final String? amount;
  static List<CardSpendGroup> parse(Object? raw) {
    if (raw is! List)
      throw const CardFailure('invalid_response', '学校消费统计格式异常。');
    return raw.map((item) {
      final row = cardMap(item),
          count = int.tryParse('${cardMap(item)['countnum']}');
      return CardSpendGroup(
        row['typename'] is String ? row['typename'] : '未分类',
        count != null && count >= 0 ? count : null,
        cardFenToYuan(row['txamt']),
      );
    }).toList();
  }
}
