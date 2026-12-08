/// An object url of audio bytes on the web (null elsewhere), see
/// `object_url_web.dart`.
library;

export 'object_url_stub.dart'
    if (dart.library.js_interop) 'object_url_web.dart';
