import 'dart:async';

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

class CaptureBridge {
  final _controller = StreamController<CaptureRequest>.broadcast();

  Stream<CaptureRequest> get requests => _controller.stream;

  void emitCapture(CaptureRequest request) {
    if (!_controller.isClosed) {
      _controller.add(request);
    }
  }

  Future<void> dispose() async {
    await _controller.close();
  }
}
