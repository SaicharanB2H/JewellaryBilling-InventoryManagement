class PawnClosure {
  final int? id;
  final int pawnTicketId;
  final double finalInterestAmount;
  final double finalPrincipalAmount;
  final double totalAmountPaid;
  final String? customerSignaturePath;
  final String? notes;
  final DateTime closureDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  PawnClosure({
    this.id,
    required this.pawnTicketId,
    required this.finalInterestAmount,
    required this.finalPrincipalAmount,
    required this.totalAmountPaid,
    this.customerSignaturePath,
    this.notes,
    DateTime? closureDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : closureDate = closureDate ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'pawnTicketId': pawnTicketId,
      'finalInterestAmount': finalInterestAmount,
      'finalPrincipalAmount': finalPrincipalAmount,
      'totalAmountPaid': totalAmountPaid,
      'customerSignaturePath': customerSignaturePath,
      'notes': notes,
      'closureDate': closureDate.millisecondsSinceEpoch,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PawnClosure.fromMap(Map<String, dynamic> map) {
    return PawnClosure(
      id: map['id']?.toInt(),
      pawnTicketId: map['pawnTicketId']?.toInt() ?? 0,
      finalInterestAmount: (map['finalInterestAmount'] ?? 0.0).toDouble(),
      finalPrincipalAmount: (map['finalPrincipalAmount'] ?? 0.0).toDouble(),
      totalAmountPaid: (map['totalAmountPaid'] ?? 0.0).toDouble(),
      customerSignaturePath: map['customerSignaturePath'],
      notes: map['notes'],
      closureDate: DateTime.fromMillisecondsSinceEpoch(map['closureDate']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt']),
    );
  }

  PawnClosure copyWith({
    int? id,
    int? pawnTicketId,
    double? finalInterestAmount,
    double? finalPrincipalAmount,
    double? totalAmountPaid,
    String? customerSignaturePath,
    String? notes,
    DateTime? closureDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PawnClosure(
      id: id ?? this.id,
      pawnTicketId: pawnTicketId ?? this.pawnTicketId,
      finalInterestAmount: finalInterestAmount ?? this.finalInterestAmount,
      finalPrincipalAmount: finalPrincipalAmount ?? this.finalPrincipalAmount,
      totalAmountPaid: totalAmountPaid ?? this.totalAmountPaid,
      customerSignaturePath: customerSignaturePath ?? this.customerSignaturePath,
      notes: notes ?? this.notes,
      closureDate: closureDate ?? this.closureDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}