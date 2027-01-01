import '../academic/session.dart';
import 'meter.dart';

/// Shared by the two entry points in a single dashboard. No PIN, balance,
/// statement, or authentication token is copied between card clients.
class CardViewMemory {
  int revision = 0;
  MeterPlace? room;
  bool hidden = false;
  static final _sources = Expando<Object>();
  (Object, int, String)? _owner;

  void openedCard() => revision++;

  void bind(SchoolSession store) {
    final next = (
      _sources[store] ??= Object(),
      store.accountRevision,
      store.courseOwner,
    );
    if (_owner != next || store.token == 'local' && !store.hasLocalAccess)
      clear();
    _owner = next;
  }

  void clear() {
    _owner = null;
    room = null;
    hidden = false;
  }
}
