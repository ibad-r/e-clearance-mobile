import 'package:flutter/foundation.dart';

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';

/// Persistent server-side notification item from `GET /api/v1/notifications`.
class NotificationItem {
  const NotificationItem({
    required this.id,
    required this.type,
    required this.title,
    required this.message,
    required this.createdAt,
    required this.readAt,
  });

  final String id;
  final String type;
  final String title;
  final String message;
  final DateTime? createdAt;
  final DateTime? readAt;

  bool get isUnread => readAt == null;

  factory NotificationItem.fromJson(Map<String, dynamic> json) {
    return NotificationItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
      createdAt: DateTime.tryParse(
        json['createdAt']?.toString() ?? '',
      )?.toLocal(),
      readAt: DateTime.tryParse(json['readAt']?.toString() ?? '')?.toLocal(),
    );
  }
}

class NotificationsPage {
  const NotificationsPage({
    required this.items,
    required this.unreadCount,
    required this.nextOffset,
  });

  final List<NotificationItem> items;
  final int unreadCount;
  final int? nextOffset;
}

/// Shared repository for PR #50 persistent in-app notifications:
/// - `GET /api/v1/notifications?limit=20&offset=0[&unread=true]`
/// - `POST /api/v1/notifications/{notificationId}/read`
/// - `POST /api/v1/notifications/read-all`
class NotificationsRepository {
  NotificationsRepository({required ApiClient apiClient}) : _api = apiClient;

  final ApiClient _api;

  Future<NotificationsPage> list({
    int limit = 20,
    int offset = 0,
    bool unreadOnly = false,
  }) async {
    final params = <String>[
      'limit=$limit',
      'offset=$offset',
      if (unreadOnly) 'unread=true',
    ];
    final data = await _api.get('/notifications?${params.join('&')}');
    if (data is! Map) {
      throw const ApiException(
        message: 'Unexpected response from notifications service.',
      );
    }
    final rawItems = data['items'];
    if (rawItems is! List) {
      throw const ApiException(
        message: 'Unexpected response from notifications service.',
      );
    }
    final items = rawItems
        .whereType<Map>()
        .map((m) => NotificationItem.fromJson(Map<String, dynamic>.from(m)))
        .toList();
    final unreadCount = (data['unreadCount'] as num?)?.toInt() ?? 0;
    final nextOffset = (data['nextOffset'] as num?)?.toInt();
    return NotificationsPage(
      items: items,
      unreadCount: unreadCount,
      nextOffset: nextOffset,
    );
  }

  Future<void> markRead(String notificationId) async {
    final id = notificationId.trim();
    if (id.isEmpty) return;
    await _api.postWithoutBody('/notifications/$id/read');
  }

  Future<void> markAllRead() async {
    await _api.postWithoutBody('/notifications/read-all');
  }
}

/// Role-scoped notification feed controller. Each role (Employee in `AppState`,
/// Student in `StudentState`) owns its own isolated instance and clears it on
/// logout so Student and Employee notifications never mix.
class NotificationFeedController extends ChangeNotifier {
  NotificationFeedController({
    required NotificationsRepository repository,
    this.pageSize = 20,
  }) : _repository = repository;

  final NotificationsRepository _repository;
  final int pageSize;

  List<NotificationItem> _items = const [];
  int _unreadCount = 0;
  int? _nextOffset;
  bool _unreadOnly = false;
  bool _loading = false;
  bool _loadingMore = false;
  bool _marking = false;
  bool _loadedOnce = false;
  String? _error;
  int _requestSequence = 0;

  List<NotificationItem> get items => _items;
  int get unreadCount => _unreadCount;
  int? get nextOffset => _nextOffset;
  bool get hasMore => _nextOffset != null;
  bool get unreadOnly => _unreadOnly;
  bool get loading => _loading;
  bool get loadingMore => _loadingMore;
  bool get marking => _marking;
  bool get loadedOnce => _loadedOnce;
  String? get error => _error;

  Future<void> refresh({bool quiet = false}) async {
    final seq = ++_requestSequence;
    if (!quiet) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final page = await _repository.list(
        limit: pageSize,
        offset: 0,
        unreadOnly: _unreadOnly,
      );
      if (seq != _requestSequence) return;
      _items = List<NotificationItem>.unmodifiable(page.items);
      _unreadCount = page.unreadCount;
      _nextOffset = page.nextOffset;
      _loadedOnce = true;
      _error = null;
    } on ApiException catch (e) {
      if (seq != _requestSequence) return;
      if (!quiet) _error = e.message;
    } catch (_) {
      if (seq != _requestSequence) return;
      if (!quiet) {
        _error = 'Could not load notifications. Please try again.';
      }
    } finally {
      if (seq == _requestSequence) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setUnreadOnly(bool unreadOnly) async {
    if (_unreadOnly == unreadOnly && _loadedOnce) return;
    _unreadOnly = unreadOnly;
    await refresh();
  }

  Future<void> loadMore() async {
    final offset = _nextOffset;
    if (_loading || _loadingMore || offset == null) return;
    final seq = ++_requestSequence;
    _loadingMore = true;
    _error = null;
    notifyListeners();
    try {
      final page = await _repository.list(
        limit: pageSize,
        offset: offset,
        unreadOnly: _unreadOnly,
      );
      if (seq != _requestSequence) return;
      final merged = List<NotificationItem>.of(_items);
      final seen = merged.map((e) => e.id).toSet();
      for (final item in page.items) {
        if (seen.add(item.id)) merged.add(item);
      }
      _items = List<NotificationItem>.unmodifiable(merged);
      _unreadCount = page.unreadCount;
      _nextOffset = page.nextOffset;
    } on ApiException catch (e) {
      if (seq != _requestSequence) return;
      _error = e.message;
    } catch (_) {
      if (seq != _requestSequence) return;
      _error = 'Could not load more notifications.';
    } finally {
      if (seq == _requestSequence) {
        _loadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> markRead(String notificationId) async {
    if (_marking) return;
    _marking = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.markRead(notificationId);
      await refresh(quiet: true);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not update notification status.';
    } finally {
      _marking = false;
      notifyListeners();
    }
  }

  Future<void> markAllRead() async {
    if (_marking) return;
    _marking = true;
    _error = null;
    notifyListeners();
    try {
      await _repository.markAllRead();
      await refresh(quiet: true);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Could not mark all notifications as read.';
    } finally {
      _marking = false;
      notifyListeners();
    }
  }

  void clear() {
    _requestSequence++;
    _items = const [];
    _unreadCount = 0;
    _nextOffset = null;
    _unreadOnly = false;
    _loading = false;
    _loadingMore = false;
    _marking = false;
    _loadedOnce = false;
    _error = null;
    notifyListeners();
  }
}
