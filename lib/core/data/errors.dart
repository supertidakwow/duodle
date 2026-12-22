class AuthException implements Exception {
  AuthException(this.code, this.message);
  final String code;
  final String message;
}

class PairingException implements Exception {
  PairingException(this.code, this.message, {this.offline = false});
  final String code;
  final String message;

  /// SC-08: an offline failure must not look like an invalid code.
  final bool offline;
}

class ValidationException implements Exception {
  ValidationException(this.code, this.message);
  final String code;
  final String message;
}

/// SRS §6.2 error model: 403 / 404 / 409 mapped onto client exceptions.
class ForbiddenException implements Exception {
  ForbiddenException(this.message);
  final String message;
}

class NotFoundException implements Exception {
  NotFoundException(this.code, this.message);
  final String code;
  final String message;
}

class ConflictException implements Exception {
  ConflictException(this.message);
  final String message;
}
