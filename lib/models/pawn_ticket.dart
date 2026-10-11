enum PawnStatus { active, closed, overdue, auctionEligible }
enum InterestType { daily, monthly, flat }
enum ItemType { gold, silver }

class PawnTicket {
  final int? id;
  final String pawnTicketNumber;
  final int customerId;
  final DateTime pawnDate;
  final ItemType itemType;
  final String itemName;
  final double grossWeight;
  final double stoneWeight;
  final double netWeight;
  final double purity; // For gold: 22, 18, 24K; For silver: 92.5, 99.9%
  final int quantity;
  final double goldRateOnPawnDate;
  final double loanAmountGiven;
  final InterestType interestType;
  final double interestPercentage;
  final int loanDuration; // in days
  final DateTime dueDate;
  final String? pawnItemPhotoPath;
  final String? customerSignaturePath;
  final String? notes;
  final PawnStatus status;
  final double totalPrincipalOutstanding;
  final double totalInterestOutstanding;
  final DateTime createdAt;
  final DateTime updatedAt;

  PawnTicket({
    this.id,
    required this.pawnTicketNumber,
    required this.customerId,
    required this.pawnDate,
    required this.itemType,
    required this.itemName,
    required this.grossWeight,
    required this.stoneWeight,
    required this.netWeight,
    required this.purity,
    required this.quantity,
    required this.goldRateOnPawnDate,
    required this.loanAmountGiven,
    required this.interestType,
    required this.interestPercentage,
    required this.loanDuration,
    required this.dueDate,
    this.pawnItemPhotoPath,
    this.customerSignaturePath,
    this.notes,
    this.status = PawnStatus.active,
    this.totalPrincipalOutstanding = 0.0,
    this.totalInterestOutstanding = 0.0,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'pawnTicketNumber': pawnTicketNumber,
      'customerId': customerId,
      'pawnDate': pawnDate.millisecondsSinceEpoch,
      'itemType': itemType.toString(),
      'itemName': itemName,
      'grossWeight': grossWeight,
      'stoneWeight': stoneWeight,
      'netWeight': netWeight,
      'purity': purity,
      'quantity': quantity,
      'goldRateOnPawnDate': goldRateOnPawnDate,
      'loanAmountGiven': loanAmountGiven,
      'interestType': interestType.toString(),
      'interestPercentage': interestPercentage,
      'loanDuration': loanDuration,
      'dueDate': dueDate.millisecondsSinceEpoch,
      'pawnItemPhotoPath': pawnItemPhotoPath,
      'customerSignaturePath': customerSignaturePath,
      'notes': notes,
      'status': status.toString(),
      'totalPrincipalOutstanding': totalPrincipalOutstanding,
      'totalInterestOutstanding': totalInterestOutstanding,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PawnTicket.fromMap(Map<String, dynamic> map) {
    return PawnTicket(
      id: map['id']?.toInt(),
      pawnTicketNumber: map['pawnTicketNumber'] ?? '',
      customerId: map['customerId']?.toInt() ?? 0,
      pawnDate: DateTime.fromMillisecondsSinceEpoch(map['pawnDate']),
      itemType: _stringToItemType(map['itemType'] ?? 'gold'),
      itemName: map['itemName'] ?? '',
      grossWeight: (map['grossWeight'] ?? 0.0).toDouble(),
      stoneWeight: (map['stoneWeight'] ?? 0.0).toDouble(),
      netWeight: (map['netWeight'] ?? 0.0).toDouble(),
      purity: (map['purity'] ?? 0.0).toDouble(),
      quantity: map['quantity']?.toInt() ?? 1,
      goldRateOnPawnDate: (map['goldRateOnPawnDate'] ?? 0.0).toDouble(),
      loanAmountGiven: (map['loanAmountGiven'] ?? 0.0).toDouble(),
      interestType: _stringToInterestType(map['interestType'] ?? 'daily'),
      interestPercentage: (map['interestPercentage'] ?? 0.0).toDouble(),
      loanDuration: map['loanDuration']?.toInt() ?? 0,
      dueDate: DateTime.fromMillisecondsSinceEpoch(map['dueDate']),
      pawnItemPhotoPath: map['pawnItemPhotoPath'],
      customerSignaturePath: map['customerSignaturePath'],
      notes: map['notes'],
      status: _stringToPawnStatus(map['status'] ?? 'active'),
      totalPrincipalOutstanding: (map['totalPrincipalOutstanding'] ?? 0.0).toDouble(),
      totalInterestOutstanding: (map['totalInterestOutstanding'] ?? 0.0).toDouble(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt']),
    );
  }

  static ItemType _stringToItemType(String type) {
    switch (type) {
      case 'silver':
        return ItemType.silver;
      default:
        return ItemType.gold;
    }
  }

  static InterestType _stringToInterestType(String type) {
    switch (type) {
      case 'monthly':
        return InterestType.monthly;
      case 'flat':
        return InterestType.flat;
      default:
        return InterestType.daily;
    }
  }

  static PawnStatus _stringToPawnStatus(String status) {
    switch (status) {
      case 'closed':
        return PawnStatus.closed;
      case 'overdue':
        return PawnStatus.overdue;
      case 'auctionEligible':
        return PawnStatus.auctionEligible;
      default:
        return PawnStatus.active;
    }
  }

  PawnTicket copyWith({
    int? id,
    String? pawnTicketNumber,
    int? customerId,
    DateTime? pawnDate,
    ItemType? itemType,
    String? itemName,
    double? grossWeight,
    double? stoneWeight,
    double? netWeight,
    double? purity,
    int? quantity,
    double? goldRateOnPawnDate,
    double? loanAmountGiven,
    InterestType? interestType,
    double? interestPercentage,
    int? loanDuration,
    DateTime? dueDate,
    String? pawnItemPhotoPath,
    String? customerSignaturePath,
    String? notes,
    PawnStatus? status,
    double? totalPrincipalOutstanding,
    double? totalInterestOutstanding,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PawnTicket(
      id: id ?? this.id,
      pawnTicketNumber: pawnTicketNumber ?? this.pawnTicketNumber,
      customerId: customerId ?? this.customerId,
      pawnDate: pawnDate ?? this.pawnDate,
      itemType: itemType ?? this.itemType,
      itemName: itemName ?? this.itemName,
      grossWeight: grossWeight ?? this.grossWeight,
      stoneWeight: stoneWeight ?? this.stoneWeight,
      netWeight: netWeight ?? this.netWeight,
      purity: purity ?? this.purity,
      quantity: quantity ?? this.quantity,
      goldRateOnPawnDate: goldRateOnPawnDate ?? this.goldRateOnPawnDate,
      loanAmountGiven: loanAmountGiven ?? this.loanAmountGiven,
      interestType: interestType ?? this.interestType,
      interestPercentage: interestPercentage ?? this.interestPercentage,
      loanDuration: loanDuration ?? this.loanDuration,
      dueDate: dueDate ?? this.dueDate,
      pawnItemPhotoPath: pawnItemPhotoPath ?? this.pawnItemPhotoPath,
      customerSignaturePath: customerSignaturePath ?? this.customerSignaturePath,
      notes: notes ?? this.notes,
      status: status ?? this.status,
      totalPrincipalOutstanding: totalPrincipalOutstanding ?? this.totalPrincipalOutstanding,
      totalInterestOutstanding: totalInterestOutstanding ?? this.totalInterestOutstanding,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}