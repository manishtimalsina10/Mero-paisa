import 'package:uuid/uuid.dart';

/// Fixed namespace for Mero Paisa's deterministic (v5) ids. Never change it:
/// ids derived from it must stay identical on every device and release.
const meroPaisaIdNamespace = '3b6f2c1e-8d4a-5e7b-9c0d-2f1a4b6c8d9e';

const _uuid = Uuid();

/// A new random id (UUID v4) for a record created on this device.
///
/// Every record gets its id on the client, before it ever reaches the
/// server, so the same id can be used to sync it later.
String newId() => _uuid.v4();

/// A stable id (UUID v5) derived from [name] in the Mero Paisa namespace.
/// The same [name] always gives the same id, on every device.
String deterministicId(String name) => _uuid.v5(meroPaisaIdNamespace, name);
