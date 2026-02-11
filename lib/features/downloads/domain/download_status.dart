/// Status of a download task.
enum DownloadStatus {
  /// Waiting in queue to start downloading.
  pending,

  /// Currently downloading.
  downloading,

  /// Download paused by user.
  paused,

  /// Download completed successfully.
  completed,

  /// Download failed with error.
  failed,

  /// Download cancelled by user.
  cancelled,
}
