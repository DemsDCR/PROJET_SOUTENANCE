import 'package:cloud_firestore/cloud_firestore.dart';

class CompanyModel {
  final String id;
  final String name;
  final String description;
  final String address;
  final String adminId;
  final DateTime createdAt;
  final String status; // 'active' ou 'suspended'
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? suspendedBy;
  final DateTime? suspendedAt;

  CompanyModel({
    required this.id,
    required this.name,
    required this.description,
    required this.address,
    required this.adminId,
    required this.createdAt,
    required this.status,
    this.approvedBy,
    this.approvedAt,
    this.suspendedBy,
    this.suspendedAt,
  });

  factory CompanyModel.fromFirestore(DocumentSnapshot doc) {
      final data = doc.data() as Map<String, dynamic>;
      return CompanyModel.fromMap(data, doc.id);
    }
  

  factory CompanyModel.fromMap(Map<String, dynamic> map, String id) {
    return CompanyModel(
      id: id,
      name: map['name'] ?? '',
      description: map['description'] ?? '',
      address: map['address'] ?? '',
      adminId: map['adminId'] ?? '',
      createdAt: map['createdAt'] != null 
          ? (map['createdAt'] is Timestamp 
              ? map['createdAt'].toDate() 
              : DateTime.parse(map['createdAt'].toString()))
          : DateTime.now(),
      status: map['status'] ?? 'active',
      approvedBy: map['approvedBy'],
      approvedAt: map['approvedAt'] != null
          ? (map['approvedAt'] is Timestamp
              ? map['approvedAt'].toDate()
              : DateTime.tryParse(map['approvedAt'].toString()))
          : null,
      suspendedBy: map['suspendedBy'],
      suspendedAt: map['suspendedAt'] != null
          ? (map['suspendedAt'] is Timestamp
              ? map['suspendedAt'].toDate()
              : DateTime.tryParse(map['suspendedAt'].toString()))
          : null,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'address': address,
      'adminId': adminId,
      'createdAt': Timestamp.fromDate(createdAt),
      'status': status,
      if (approvedBy != null) 'approvedBy': approvedBy,
      if (approvedAt != null) 'approvedAt': Timestamp.fromDate(approvedAt!),
      if (suspendedBy != null) 'suspendedBy': suspendedBy,
      if (suspendedAt != null) 'suspendedAt': Timestamp.fromDate(suspendedAt!),
    };
  }

  CompanyModel copyWith({
    String? id,
    String? name,
    String? description,
    String? address,
    String? adminId,
    DateTime? createdAt,
    String? status,
    String? approvedBy,
    DateTime? approvedAt,
    String? suspendedBy,
    DateTime? suspendedAt,
  }) {
    return CompanyModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      address: address ?? this.address,
      adminId: adminId ?? this.adminId,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      approvedBy: approvedBy ?? this.approvedBy,
      approvedAt: approvedAt ?? this.approvedAt,
      suspendedBy: suspendedBy ?? this.suspendedBy,
      suspendedAt: suspendedAt ?? this.suspendedAt,
    );
  }
}
