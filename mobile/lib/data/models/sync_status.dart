/// Where a record stands relative to the server.
///
/// * [pending]: created or changed on this device and not yet uploaded
///   (every guest record starts here).
/// * [synced]: the server has this exact version.
/// * [failed]: the last upload attempt was rejected; the record is kept
///   locally and retried or shown to the user.
enum SyncStatus {
  pending,
  synced,
  failed;

  static SyncStatus fromName(Object? name) =>
      SyncStatus.values.firstWhere((s) => s.name == name, orElse: () => SyncStatus.pending);
}
