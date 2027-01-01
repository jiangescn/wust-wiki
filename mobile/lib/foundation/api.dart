import 'platform.dart';

abstract interface class FoundationApi {
  Future<Map<String, dynamic>> request(Map<String, dynamic> request);
  void cancel();
}

/// Only local clients can read account-scoped data on the device.
abstract interface class DeviceFoundationApi implements FoundationApi {
  FoundationPlatform get platform;
}

/// Access and dispatch must agree even when a query starts from a widget.
abstract final class SchoolResources {
  static const loginIssues = {
    'login_required',
    'credentials_rejected',
    'password_expired',
    'account_locked',
    'interactive_login_required',
    'mfa_required',
    'otp_enrollment_required',
    'identity_expired',
  };

  static const academicResources = {
    'schedule',
    'grades',
    'student',
    'exams',
    'credits',
    'calendar',
    'training-plan',
    'raw-schedule',
  };
  static bool requiresSchoolLogin(String resource) =>
      academicResources.contains(resource) ||
      resource.startsWith('library') ||
      const {'shuttle', 'second-class'}.contains(resource);

  static const campusResources = {
    'notices',
    'notice-detail',
    'notice-file',
    'library',
    'library-search',
    'library-loans',
    'library-profile',
    'library-fines',
    'library-requests',
    'library-booklist',
    'library-booklist-books',
    'shuttle',
    'second-class',
    'laundry',
    'laundry-shops',
    'laundry-devices',
    'laundry-sms',
    'laundry-login',
    'laundry-orders',
    'laundry-order',
  };
  static const publicHttpResources = {
    'notices',
    'notice-detail',
    'notice-file',
  };
}
