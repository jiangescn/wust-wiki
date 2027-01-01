import 'campus/access.dart';
import 'campus/data.dart';
import 'campus/laundry_service.dart';
import 'campus/library_service.dart';
import 'campus/notice_service.dart';
import 'campus/second_class_service.dart';
import 'campus/shuttle_service.dart';
import 'platform.dart';
import 'transport.dart';

class CampusServices {
  CampusServices(
    this.http,
    this.platform, {
    this.credential,
    this.ticketProvider,
    this.onQuery,
  });
  final SchoolTransport http;
  final FoundationPlatform platform;
  final Future<String?> Function()? credential;
  final Future<String> Function(String service)? ticketProvider;
  final void Function()? onQuery;

  late final _access = CampusAccess(
    http,
    credential: credential,
    ticketProvider: ticketProvider,
    onQuery: onQuery,
  );
  late final _notice = NoticeService(http, platform);
  late final _library = LibraryService(_access);
  late final _secondClass = SecondClassService(_access);
  late final _shuttle = ShuttleService(_access, platform);
  late final _laundry = LaundryService(http, platform);

  Future<Map<String, dynamic>> query(
    String resource, {
    Map<String, dynamic> options = const {},
  }) async {
    try {
      return switch (resource) {
        'notices' => await _notice.list(options),
        'notice-detail' => await _notice.detail(options),
        'notice-file' => await _notice.file(options),
        'library' ||
        'library-profile' ||
        'library-loans' ||
        'library-search' ||
        'library-fines' ||
        'library-requests' ||
        'library-booklist' ||
        'library-booklist-books' => await _library.query(resource, options),
        'shuttle' => await _shuttle.query(),
        'second-class' => await _secondClass.query(),
        'laundry' => await _laundry.home(options),
        'laundry-shops' => await _laundry.shops(options),
        'laundry-devices' => await _laundry.devices(options),
        'laundry-sms' => await _laundry.sms(options),
        'laundry-login' => await _laundry.login(options),
        'laundry-orders' => await _laundry.orders(options),
        'laundry-order' => await _laundry.order(options),
        _ => throw FoundationException('unknown_resource', '未知校园服务。'),
      };
    } on CampusParseException catch (error) {
      throw FoundationException(error.code, error.message);
    } on FormatException {
      throw FoundationException('invalid_response', '服务响应格式无法识别。');
    }
  }
}
