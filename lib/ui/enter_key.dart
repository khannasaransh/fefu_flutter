import 'package:flutter/foundation.dart';

/// For a field's `onEditingComplete`. Enter takes the focus away from a field,
/// also when what is in it cannot be used yet, and whatever is typed next would
/// go nowhere. So it only does that once the answer is [ready].
VoidCallback? stayUntil(bool ready) => ready ? null : () {};
