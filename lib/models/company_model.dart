import 'package:cloud_firestore/cloud_firestore.dart';

class CompanyModel {
  final String id;
  final String name;
  final String description;
  final String address;
  final String adminId;
  final DateTime createdAt;
  final String status; // 'active' ou 'suspended'

  CompanyModel({
    required this.id,
    required this.name,
    required this.description,
    required this.address,
    required this.adminId,
    required this.createdAt,
    required this.status,
  });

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
  }) {
    return CompanyModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      address: address ?? this.address,
      adminId: adminId ?? this.adminId,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
    );
  }
}
