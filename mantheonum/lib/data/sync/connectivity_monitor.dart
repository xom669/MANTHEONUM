import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

/// Tracks OS network connectivity transitions so the sync engine immediately
/// flushes the local outbox and pulls missed `server_seq` rows upon reconnect.
class ConnectivityMonitor {
  ConnectivityMonitor([Connectivity? connectivity])
      : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;
  final _controller = StreamController<bool>.broadcast();
  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _lastOnline = true;

  bool get isOnline => _lastOnline;
  Stream<bool> get onStatusChanged => _controller.stream;

  Future<bool> start() async {
    final initial = await _connectivity.checkConnectivity();
    _lastOnline = _hasConnection(initial);
    _sub = _connectivity.onConnectivityChanged.listen((results) {
      final online = _hasConnection(results);
      if (online != _lastOnline) {
        _lastOnline = online;
        if (!_controller.isClosed) {
          _controller.add(online);
        }
      }
    });
    return _lastOnline;
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) => r != ConnectivityResult.none);
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    await _controller.close();
  }
}
