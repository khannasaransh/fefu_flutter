// Runs the database off the main thread in browsers. After upgrading drift:
// dart compile js -O4 -o web/drift_worker.js web/drift_worker.dart
import 'package:drift/wasm.dart';

void main() => WasmDatabase.workerMainForOpen();
