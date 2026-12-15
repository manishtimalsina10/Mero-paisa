/// Uploads every local record whose `syncStatus` is not `synced` to the
/// signed-in account, using the tokens already saved. Throws (and leaves the
/// remaining records pending) if anything fails; safe to call again.
///
/// The session repository calls it when a guest signs in (to move their data
/// into the account) and before a signed-in user signs out (so nothing
/// unsynced is lost). Track A step 4 provides the real implementation.
abstract class PendingChangesUploader {
  Future<void> uploadPending();
}
