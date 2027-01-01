import 'access.dart';
import 'models.dart';

/// One read on the current card connection. Account changes and page disposal
/// invalidate the captured operation, including work between two network calls.
class CardOperation {
  const CardOperation(this.client, this.current, this.progress);

  final CardAccess client;
  final bool Function() current;
  final void Function(String message) progress;
}

bool requiresSchoolLogin(CardFailure error) => const {
  'school_login_required',
  'identity_required',
  'identity_unavailable',
  'identity_mismatch',
  'disabled',
  'forbidden_origin',
  'forbidden_host',
}.contains(error.code);
