enum PaymentMode { cash, upi, bankTransfer }

class PawnRepayment {
  final int? id;
  final int pawnTicketId;
  final double principalAmount;
  final double interestAmount;
  final double totalAmount;
  final PaymentMode paymentMode;
  final String? notes;
  final DateTime repaymentDate;
  final String? receiptNumber;
  final DateTime createdAt;
  final DateTime updatedAt;

  PawnRepayment({
    this.id,
    required this.pawnTicketId,
    required this.principalAmount,
    required this.interestAmount,
    required this.totalAmount,
    required this.paymentMode,
    this.notes,
    DateTime? repaymentDate,
    this.receiptNumber,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : repaymentDate = repaymentDate ?? DateTime.now(),
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'pawnTicketId': pawnTicketId,
      'principalAmount': principalAmount,
      'interestAmount': interestAmount,
      'totalAmount': totalAmount,
      'paymentMode': paymentMode.toString(),
      'notes': notes,
      'repaymentDate': repaymentDate.millisecondsSinceEpoch,
      'receiptNumber': receiptNumber,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PawnRepayment.fromMap(Map<String, dynamic> map) {
    return PawnRepayment(
      id: map['id']?.toInt(),
      pawnTicketId: map['pawnTicketId']?.toInt() ?? 0,
      principalAmount: (map['principalAmount'] ?? 0.0).toDouble(),
      interestAmount: (map['interestAmount'] ?? 0.0).toDouble(),
      totalAmount: (map['totalAmount'] ?? 0.0).toDouble(),
      paymentMode: _stringToPaymentMode(map['paymentMode'] ?? 'cash'),
      notes: map['notes'],
      repaymentDate: DateTime.fromMillisecondsSinceEpoch(map['repaymentDate']),
      receiptNumber: map['receiptNumber'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt']),
    );
  }

  static PaymentMode _stringToPaymentMode(String mode) {
    switch (mode) {
      case 'upi':
        return PaymentMode.upi;
      case 'bankTransfer':
        return PaymentMode.bankTransfer;
      default:
        return PaymentMode.cash;
    }
  }

  PawnRepayment copyWith({
    int? id,
    int? pawnTicketId,
    double? principalAmount,
    double? interestAmount,
    double? totalAmount,
    PaymentMode? paymentMode,
    String? notes,
    DateTime? repaymentDate,
    String? receiptNumber,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PawnRepayment(
      id: id ?? this.id,
      pawnTicketId: pawnTicketId ?? this.pawnTicketId,
      principalAmount: principalAmount ?? this.principalAmount,
      interestAmount: interestAmount ?? this.interestAmount,
      totalAmount: totalAmount ?? this.totalAmount,
      paymentMode: paymentMode ?? this.paymentMode,
      notes: notes ?? this.notes,
      repaymentDate: repaymentDate ?? this.repaymentDate,
      receiptNumber: receiptNumber ?? this.receiptNumber,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}