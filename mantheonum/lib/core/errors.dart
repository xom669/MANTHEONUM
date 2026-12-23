/// Typed errors across repositories, validation, and cloud sync.
sealed class AppError implements Exception {
  const AppError(this.message, [this.cause]);

  final String message;
  final Object? cause;

  @override
  String toString() => message;
}

class ValidationError extends AppError {
  const ValidationError(super.message);
}

class FolderCycleError extends ValidationError {
  const FolderCycleError() : super('Cannot move a folder inside itself or one of its sub-folders.');
}

class ProtectedInboxError extends ValidationError {
  const ProtectedInboxError() : super('The Inbox folder is protected and cannot be renamed or deleted.');
}

class FileTooLargeError extends ValidationError {
  const FileTooLargeError(int maxBytes)
      : super('File exceeds the ${maxBytes ~/ (1024 * 1024)} MB attachment limit.');
}

class SyncConflictError extends AppError {
  const SyncConflictError(
    super.message, {
    required this.tableName,
    required this.rowId,
    required this.serverRow,
  });

  final String tableName;
  final String rowId;
  final Map<String, dynamic> serverRow;
}

class SyncNetworkError extends AppError {
  const SyncNetworkError(super.message, [super.cause]);
}
