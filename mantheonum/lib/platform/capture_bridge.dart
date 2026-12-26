import 'dart:async';
import 'package:flutter/services.dart';

/// Contract for native fast-capture triggers:
///   - Android: Share Sheet Intent (`ACTION_SEND`, text/plain or file stream)
///   - Windows / macOS: Global hotkey (`Ctrl+Shift+S` / `Cmd+Shift+S`) & clipboard capture
class CaptureRequest {
  const CaptureRequest({
    this.sharedText,
    this.sharedUrl,
    this.sharedFilePath,
    this.source = 'hotkey',
  });

  final String? sharedText;
  final String? sharedUrl;
  final String? sharedFilePath;
  final String source; // 'share_sheet' | 'hotkey' | 'paste'
}

/// Receives native capture payloads over MethodChannel `mantheonum/capture`.
/// Native runners invoke channel method "capture" with arguments:
///   { 'source': 'hotkey'|'share_sheet'|'paste', 'text'?, 'url'?, 'path'? }
class CaptureBridge {
  final _controller = StreamController<CaptureRequest>.broadcast();
  static const _channel = MethodChannel('mantheonum/capture');

  Stream<CaptureRequest> get requests => _controller.stream;

  CaptureBridge() {
    _channel.setMethodCallHandler((call) async {
      if (call.method != 'capture') return null;
      final args = call.arguments as Map?;
      _controller.add(CaptureRequest(
        sharedText: args?['text'] as String?,
        sharedUrl: args?['url'] as String?,
        sharedFilePath: args?['path'] as String?,
        source: (args?['source'] as String?) ?? 'hotkey',
      ));
      return null;
    });
  }

  void emitCapture(CaptureRequest request) {
    if (!_controller.isClosed) {
      _controller.add(request);
    }
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}
