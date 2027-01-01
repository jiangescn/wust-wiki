import 'details.dart';
import 'models.dart';
import 'operation.dart';
import 'transactions.dart';

/// Query state for the standalone card screens. The dashboard has its own
/// report cache and never borrows the transaction page's filters or paging.
class CardDetailController {
  List<CardTradeType> _tradeTypes = [];
  CardTradeConfig? tradeConfig;
  CardTradeType? tradeType;
  CardWallet? wallet;
  CardTransactionPage? transactions;
  List<CardSpendGroup>? spending;
  CardBillType billType = CardBillType.all;
  CardBills? bills;
  CardNotices? notices;
  List<CardTradeType>? noticeTypes;
  CardTradeType? noticeType;
  CardNotice? notice;
  bool readingNotice = false;
  Map<String, String>? info;

  Future<void> loadTrades(
    CardOperation op,
    DateTime from,
    DateTime to,
    int pageNo,
  ) async {
    op.progress('正在查询交易记录');
    final client = op.client;
    if (_tradeTypes.isEmpty) {
      final types = await client.tradeTypes();
      if (!op.current()) return;
      _tradeTypes = types;
    }
    if (tradeConfig == null) {
      try {
        final config = await client.tradeConfig();
        if (!op.current()) return;
        tradeConfig = config;
      } on CardFailure catch (e) {
        if (!client.authenticated || e.code == 'rate_limited') rethrow;
        // An unavailable subaccount list need not block standard transactions.
      }
    }
    if (!op.current()) return;
    final types = availableTypes;
    if (!types.contains(tradeType)) tradeType = types.firstOrNull;
    if (tradeType == null)
      throw const CardFailure('missing_types', '学校暂未提供该账户的交易分类。');
    final page = await client.transactions(
      type: tradeType!,
      wallet: wallet,
      from: from,
      to: to,
      pageNo: pageNo,
    );
    if (op.current()) transactions = page;
  }

  List<CardTradeType> get availableTypes =>
      wallet == null ? _tradeTypes : tradeConfig?.types ?? const [];

  Future<void> loadSpending(
    CardOperation op,
    DateTime from,
    DateTime to,
  ) async {
    op.progress('正在查询消费分类统计');
    final groups = await op.client.spending(from: from, to: to);
    if (op.current()) spending = groups;
  }

  Future<void> loadBills(
    CardOperation op,
    DateTime from,
    DateTime to,
    int page,
  ) async {
    final result = await op.client.bills(from, to, billType, page);
    if (op.current()) bills = result;
  }

  Future<void> loadNotices(CardOperation op, int page) async {
    if (noticeTypes == null) {
      final types = await op.client.noticeTypes();
      if (!op.current()) return;
      noticeTypes = types;
    }
    final list = await op.client.notices(noticeType, page);
    if (op.current()) notices = list;
  }

  Future<void> openNotice(CardOperation op, String id) async {
    op.progress('正在读取通知');
    final result = await op.client.notice(id);
    if (op.current()) {
      notice = result;
      readingNotice = true;
    }
  }

  Future<void> loadInfo(CardOperation op, CardInfo type) async {
    final result = await op.client.information(type);
    if (op.current()) info = result;
  }

  void selectWallet(CardWallet? value) {
    wallet = value;
    selectTradeType(null);
  }

  void selectTradeType(CardTradeType? value) {
    tradeType = value;
    transactions = null;
  }

  void selectBillType(CardBillType type) {
    billType = type;
    bills = null;
  }

  void selectNoticeType(CardTradeType? value) {
    noticeType = value;
    notices = null;
  }

  void changeDates() {
    transactions = null;
    spending = null;
    bills = null;
  }

  void changeSection() {
    changeDates();
    notice = null;
    readingNotice = false;
    notices = null;
    info = null;
  }

  void reset() {
    changeSection();
    _tradeTypes = [];
    tradeConfig = null;
    tradeType = null;
    wallet = null;
    billType = CardBillType.all;
    noticeTypes = null;
    noticeType = null;
  }
}
