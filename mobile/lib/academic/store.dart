import '../foundation/api.dart' show SchoolResources;
import '../foundation/client.dart';
import '../foundation/flutter_platform.dart';
import 'controller.dart';

export '../native_channel.dart';
export '../native_data.dart' show nativeData;
export '../service_endpoints.dart' show campusCardEndpoint, wikiAcademicOrigin;
export 'controller.dart';

/// Default wiring for the app and for existing callers. Feature pages use
/// the injected controller without importing the concrete school clients.
class AcademicStore extends AcademicController {
  AcademicStore({FoundationApi? foundation, DateTime Function()? now})
    : super(
        foundation:
            foundation ?? DartFoundationClient(AndroidFoundationPlatform()),
        now: now,
      );

  static const loginIssues = SchoolResources.loginIssues;
}
