import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String nom;
  final String email;
  final String role;
  final String? specialite;
  final String? companyId; // null si client ou super-admin

  UserModel({
    required this.id,
    required this.nom,
    required this.email,
    required this.role,
    this.specialite,
    this.companyId,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      nom: map['nom'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? '',
      specialite: map['specialite'],
      companyId: map['companyId'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nom': nom,
      'email': email,
      'role': role,
      'specialite': specialite,
      'companyId': companyId,
    };
  }
}
