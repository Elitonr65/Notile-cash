class WithdrawalModel {
  final int? id;
  final int amountCents;
  final DateTime createdAt;
  final String? notes;

  const WithdrawalModel({
    this.id,
    required this.amountCents,
    required this.createdAt,
    this.notes,
  });

  factory WithdrawalModel.fromMap(Map<String, Object?> map) {
    return WithdrawalModel(
      id: map['id'] as int,
      amountCents: map['amount_cents'] as int,
      createdAt: DateTime.parse(map['created_at'] as String),
      notes: map['notes'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'amount_cents': amountCents,
      'created_at': createdAt.toIso8601String(),
      'notes': notes,
    };
  }

  double get amount => amountCents / 100.0;
}
