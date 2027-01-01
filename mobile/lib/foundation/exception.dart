class FoundationException implements Exception {
  const FoundationException(
    this.code,
    this.message, {
    this.status,
    this.details,
  });
  final String code, message;
  final int? status;
  final Map<String, dynamic>? details;
  @override
  String toString() => '$code: $message';
}
