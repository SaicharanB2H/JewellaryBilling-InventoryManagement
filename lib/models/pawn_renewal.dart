class PawnRenewal {
  final int? id;
  final int pawnTicketId;
  final double interestPaid;
  final int newLoanDuration; // in days
  final DateTime newDueDate;
  final double newInterestPercentage;
  final String? notes;
  final DateTime renewalDate;
  final DateTime createdAt;
  final DateTime updatedAt;

  PawnRenewal({
    this.id,
    required this.pawnTicketId,
    required this.interestPaid,
    required this.newLoanDuration,
    required this.newDueDate,
    required this.newInterestPercentage,
    this.notes,
    DateTime? renewalDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : renewalDate = renewalDate ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'pawnTicketId': pawnTicketId,
      'interestPaid': interestPaid,
      'newLoanDuration': newLoanDuration,
      'newDueDate': newDueDate.millisecondsSinceEpoch,
      'newInterestPercentage': newInterestPercentage,
      'notes': notes,
      'renewalDate': renewalDate.millisecondsSinceEpoch,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PawnRenewal.fromMap(Map<String, dynamic> map) {
    return PawnRenewal(
      id: map['id']?.toInt(),
      pawnTicketId: map['pawnTicketId']?.toInt() ?? 0,
      interestPaid: (map['interestPaid'] ?? 0.0).toDouble(),
      newLoanDuration: map['newLoanDuration']?.toInt() ?? 0,
      newDueDate: DateTime.fromMillisecondsSinceEpoch(map['newDueDate']),
      newInterestPercentage: (map['newInterestPercentage'] ?? 0.0).toDouble(),
      notes: map['notes'],
      renewalDate: DateTime.fromMillisecondsSinceEpoch(map['renewalDate']),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt']),
    );
  }

  PawnRenewal copyWith({
    int? id,
    int? pawnTicketId,
    double? interestPaid,
    int? newLoanDuration,
    DateTime? newDueDate,
    double? newInterestPercentage,
    String? notes,
    DateTime? renewalDate,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PawnRenewal(
      id: id ?? this.id,
      pawnTicketId: pawnTicketId ?? this.pawnTicketId,
      interestPaid: interestPaid ?? this.interestPaid,
      newLoanDuration: newLoanDuration ?? this.newLoanDuration,
      newDueDate: newDueDate ?? this.newDueDate,
      newInterestPercentage: newInterestPercentage ?? this.newInterestPercentage,
      notes: notes ?? this.notes,
      renewalDate: renewalDate ?? this.renewalDate,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}