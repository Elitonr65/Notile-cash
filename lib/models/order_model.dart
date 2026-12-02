class OrderModel {
  final int? id;
  final String orderNumber;
  final int amountCents;
  final DateTime createdAt;
  final String status;
  final DateTime? launchedAt;
  final String? notes;

  OrderModel({
    this.id,
    required String orderNumber,
    required this.amountCents,
    required this.createdAt,
    this.status = 'PENDENTE',
    this.launchedAt,
    this.notes,
  }) : orderNumber = normalizeOrderNumber(orderNumber) {
    if (amountCents <= 0) {
      throw ArgumentError('O valor do pedido deve ser maior que zero.');
    }

    if (!['PENDENTE', 'CONFERIDO', 'LANCADO'].contains(status)) {
      throw ArgumentError('Status inválido.');
    }
  }

  static String normalizeOrderNumber(String value) {
    final normalized = value
        .trim()
        .replaceAll(RegExp(r'\s+'), '')
        .toUpperCase();

    final digits = normalized.replaceAll(RegExp(r'\D'), '');

    if (digits.length < 4) {
      throw ArgumentError('O número precisa conter pelo menos quatro dígitos.');
    }

    return normalized;
  }

  static String dateKey(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String codeFromOrderNumber(String value) {
    final normalized = normalizeOrderNumber(value);
    final digits = normalized.replaceAll(RegExp(r'\D'), '');

    return digits.substring(digits.length - 4);
  }

  String get code => codeFromOrderNumber(orderNumber);

  factory OrderModel.fromMap(Map<String, Object?> map) {
    final storedNumber =
        map['order_number'] as String? ?? map['code'] as String;

    return OrderModel(
      id: map['id'] as int,
      orderNumber: storedNumber,
      amountCents: map['amount_cents'] as int,
      createdAt: DateTime.parse(map['created_at'] as String),
      status: map['status'] as String,
      launchedAt: map['launched_at'] == null
          ? null
          : DateTime.parse(map['launched_at'] as String),
      notes: map['notes'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'order_number': orderNumber,
      'code': code,
      'amount_cents': amountCents,
      'created_at': createdAt.toIso8601String(),
      'order_date': dateKey(createdAt),
      'status': status,
      'launched_at': launchedAt?.toIso8601String(),
      'notes': notes,
    };
  }

  double get amount => amountCents / 100.0;
}
