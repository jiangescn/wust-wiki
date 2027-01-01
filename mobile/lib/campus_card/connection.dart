import 'dart:async';

import 'access.dart';
import 'client.dart';
import 'platform.dart';
import 'remote.dart';

typedef CardClientFactory = CardAccess Function(
  String account,
  void Function(String) onStage,
);
typedef CardOwner = ({int revision, String token, String courseOwner});

/// Ties the card connection to one verified school session. The local
/// and website adapters keep their own transport and credential policies.
class CardConnection {
  CardAccess? _client;
  CardOwner? _owner;
  CardAccess? get client => _client;
  bool remember = true;

  bool changed(CardOwner owner, {required bool hasLocalAccess}) =>
      _owner != null &&
      (_owner != owner || owner.token == 'local' && !hasLocalAccess);

  Future<bool> connect({
    required CardOwner owner,
    required bool local,
    required Future<String> Function() identity,
    required bool Function() current,
    required void Function(String) progress,
    CardClientFactory? clientFactory,
    Future<CardAccess> Function(String token)? remoteFactory,
  }) async {
    _owner = owner;
    final CardAccess next;
    if (clientFactory == null && !local) {
      next = await (remoteFactory ?? WikiCardClient.connect)(owner.token);
    } else {
      final id = await identity();
      if (!current()) return false;
      void stage(String message) {
        if (current()) progress(message);
      }

      next =
          clientFactory?.call(id, stage) ??
          CampusCardClient(
            account: id,
            platform: const AndroidCardPlatform(),
            onStage: stage,
          );
    }
    if (!current()) {
      next.close();
      return false;
    }
    _client?.close();
    _client = next;
    bool restored;
    try {
      restored = await next.restore();
    } catch (_) {
      if (current()) {
        next.close();
        _client = null;
      }
      rethrow;
    }
    if (!current()) return false;
    remember = next is CampusCardClient
        ? next.rememberByDefault
        : next.canRemember;
    // Retain a verified identity even when the user needs a new card PIN.
    if (!restored && next is CampusCardClient) {
      restored = await next.restoreRemembered();
    }
    return current() && restored;
  }

  void release({bool schoolChanged = false, bool alreadyClosed = false}) {
    final old = _client;
    _client = null;
    _owner = null;
    remember = true;
    if (alreadyClosed) return;
    if (schoolChanged && old is CampusCardClient) {
      unawaited(old.logout().catchError((Object _) {}));
    } else {
      old?.close();
    }
  }
}
