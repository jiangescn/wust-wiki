import 'models.dart';
import 'transactions.dart';
import 'details.dart';

/// The UI only handles an already verified identity. Routes never accept a
/// student number, a school credential or a service URL.
abstract interface class CardAccess {
  String get account;
  bool get authenticated;
  bool get canRemember;
  Future<bool> restore();
  Future<void> login(String password, {bool remember = false});
  Future<void> logout();
  void close();

  Future<CardProfile> profile();
  Future<List<CardTradeType>> tradeTypes();
  Future<CardTradeConfig> tradeConfig();
  Future<CardTransactionPage> transactions({
    required CardTradeType type,
    required DateTime from,
    required DateTime to,
    int pageNo = 0,
    int pageSize = 10,
    CardWallet? wallet,
  });
  Future<List<CardSpendGroup>> spending({
    required DateTime from,
    required DateTime to,
  });
  Future<CardBills> bills(
    DateTime from,
    DateTime to,
    CardBillType type,
    int page,
  );

  Future<CardReading?> currentReading();
  Future<List<CardLocation>> locations(CardLocation parent);
  Future<CardReading> reading(CardLocation room);

  Future<List<CardTradeType>> noticeTypes();
  Future<CardNotices> notices(CardTradeType? type, int page);
  Future<CardNotice> notice(String id);
  Future<Map<String, String>> information(CardInfo kind);
}

bool validCardIdentity(Object? value) =>
    value is String && RegExp(r'^[A-Za-z0-9-]{1,64}$').hasMatch(value);

const cardPinLength = 6;
final _cardPin = RegExp(r'^[0-9Xx]{6}$');

/// Keep the user's X in the editor. Convert once before the card protocol,
/// including its retry fingerprint and optional local credential storage.
String cardLoginPassword(String input) {
  if (!_cardPin.hasMatch(input)) {
    throw const CardFailure('invalid_password', '请输入六位一卡通密码。');
  }
  return input.replaceAll(RegExp('[Xx]'), '0');
}

void checkTradeDates(DateTime from, DateTime to, int page) {
  final start = DateTime.utc(from.year, from.month, from.day);
  final end = DateTime.utc(to.year, to.month, to.day);
  if (page < 0 ||
      page > 1000 ||
      start.isAfter(end) ||
      end.difference(start).inDays > 366) {
    throw const CardFailure('invalid_transaction_filter', '请选择一年以内的日期范围。');
  }
}

void checkSummaryDates(DateTime from, DateTime to) {
  final months = (to.year - from.year) * 12 + to.month - from.month;
  if (months < 0 || months >= 12) {
    throw const CardFailure('invalid_summary_filter', '一次最多统计 12 个月。');
  }
}
