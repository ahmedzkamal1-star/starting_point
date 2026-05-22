// web_stubs.dart
// Stub file to prevent Android/iOS compilation errors when importing dart:html or dart:ui_web

import 'dart:async';

class FileUploadInputElement {
  String? accept;
  void click() {}
  Stream<dynamic>? onChange;
  List<dynamic>? files;
}

class FileReader {
  void readAsArrayBuffer(dynamic file) {}
  Stream<dynamic>? onLoadEnd;
  dynamic result;
}

class Element {
  void setAttribute(String name, String value) {}
}

class Event {
  void preventDefault() {}
  int? keyCode;
  bool ctrlKey = false;
  bool shiftKey = false;
}

class KeyboardEvent extends Event {}

class HtmlElement extends Element {}

class IFrameElement extends HtmlElement {
  String? src;
  final style = Style();
}

class Style {
  String? border;
  String? width;
  String? height;
  String? background;
}

class File {
  File(String path);
  Future<bool> exists() async => false;
}

// Stub for dart:ui_web 
class PlatformViewRegistry {
  void registerViewFactory(String viewId, dynamic Function(int) viewFactory) {}
}

class Blob {
  Blob(List<dynamic> content, [String? type]);
}

class Url {
  static String createObjectUrl(dynamic blob) => '';
  static void revokeObjectUrl(String url) {}
}

class Console {
  dynamic get debug => null;
}

class Window {
  final onContextMenu = _StreamStub();
  final onKeyDown = _StreamStub();
  final console = Console();
}

class _StreamStub extends Stream<Event> {
  @override
  StreamSubscription<Event> listen(void Function(Event event)? onData, {Function? onError, void Function()? onDone, bool? cancelOnError}) {
    return _StreamSubscriptionStub();
  }
}

class _StreamSubscriptionStub implements StreamSubscription<Event> {
  @override
  Future<void> cancel() async {}
  @override
  void onData(void Function(Event data)? handleData) {}
  @override
  void onError(Function? handleError) {}
  @override
  void onDone(void Function()? handleDone) {}
  @override
  void pause([Future<void>? resumeSignal]) {}
  @override
  void resume() {}
  @override
  bool get isPaused => false;
  @override
  Future<E> asFuture<E>([E? futureValue]) => Completer<E>().future;
}

// Singleton instance لاستخدامه مباشرة في الكود
final platformViewRegistry = PlatformViewRegistry();
final url = Url();
final window = Window();
