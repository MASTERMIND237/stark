import 'backend_bootstrap_stub.dart'
    if (dart.library.io) 'backend_bootstrap_io.dart'
    as platform;

Future<void> startLocalBackend() => platform.startLocalBackend();
