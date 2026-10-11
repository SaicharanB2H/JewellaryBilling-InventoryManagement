class PawnCustomer {
  final int? id;
  final String fullName;
  final String mobileNumber;
  final String address;
  final String? governmentIdType; // Aadhaar, PAN, Voter ID
  final String? governmentIdNumber;
  final String? customerPhotoPath; // Path to customer photo
  final String? notes;
  final DateTime createdAt;
  final DateTime updatedAt;

  PawnCustomer({
    this.id,
    required this.fullName,
    required this.mobileNumber,
    required this.address,
    this.governmentIdType,
    this.governmentIdNumber,
    this.customerPhotoPath,
    this.notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'fullName': fullName,
      'mobileNumber': mobileNumber,
      'address': address,
      'governmentIdType': governmentIdType,
      'governmentIdNumber': governmentIdNumber,
      'customerPhotoPath': customerPhotoPath,
      'notes': notes,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  factory PawnCustomer.fromMap(Map<String, dynamic> map) {
    return PawnCustomer(
      id: map['id']?.toInt(),
      fullName: map['fullName'] ?? '',
      mobileNumber: map['mobileNumber'] ?? '',
      address: map['address'] ?? '',
      governmentIdType: map['governmentIdType'],
      governmentIdNumber: map['governmentIdNumber'],
      customerPhotoPath: map['customerPhotoPath'],
      notes: map['notes'],
      createdAt: DateTime.fromMillisecondsSinceEpoch(map['createdAt']),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(map['updatedAt']),
    );
  }

  PawnCustomer copyWith({
    int? id,
    String? fullName,
    String? mobileNumber,
    String? address,
    String? governmentIdType,
    String? governmentIdNumber,
    String? customerPhotoPath,
    String? notes,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PawnCustomer(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      mobileNumber: mobileNumber ?? this.mobileNumber,
      address: address ?? this.address,
      governmentIdType: governmentIdType ?? this.governmentIdType,
      governmentIdNumber: governmentIdNumber ?? this.governmentIdNumber,
      customerPhotoPath: customerPhotoPath ?? this.customerPhotoPath,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}