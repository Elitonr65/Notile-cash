class BonusModel {
  final int? id;
  final String description;
  final int amountCents;
  final String category;
  final DateTime createdAt;
  final String? notes;
  final int? orderId;

  const BonusModel({
    this.id,
    required this.description,
    required this.amountCents,
    required this.category,
    required this.createdAt,
    this.notes,
    this.orderId,
  });

  factory BonusModel.fromMap(Map<String, Object?> map) {
    return BonusModel(
      id: map['id'] as int,
      description: map['description'] as String,
      amountCents: map['amount_cents'] as int,
      category: map['category'] as String,
      createdAt: DateTime.parse(map['created_at'] as String),
      notes: map['notes'] as String?,
      orderId: map['order_id'] as int?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'description': description,
      'amount_cents': amountCents,
      'category': category,
      'created_at': createdAt.toIso8601String(),
      'notes': notes,
      'order_id': orderId,
    };
  }

  double get amount => amountCents / 100.0;
}

class RewardModel {
  final int? id;
  final String description;
  final int amountCents;
  final DateTime createdAt;
  final String? notes;

  const RewardModel({
    this.id,
    required this.description,
    required this.amountCents,
    required this.createdAt,
    this.notes,
  });

  factory RewardModel.fromMap(Map<String, Object?> map) {
    return RewardModel(
      id: map['id'] as int,
      description: map['description'] as String,
      amountCents: map['amount_cents'] as int,
      createdAt: DateTime.parse(map['created_at'] as String),
      notes: map['notes'] as String?,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'description': description,
      'amount_cents': amountCents,
      'created_at': createdAt.toIso8601String(),
      'notes': notes,
    };
  }

  double get amount => amountCents / 100.0;
}
