// ignore: unused_import
import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String nom;
  final String email;
  final String role;
  final String? specialite;


  UserModel({
    required this.id,
    required this.nom,
    required this.email,
    required this.role,
    this.specialite,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String id) {
    return UserModel(
      id: id,
      nom: map['nom'] ?? '',
      email: map['email'] ?? '',
      role: map['role'] ?? '',
      specialite: map['specialite'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nom': nom,
      'email': email,
      'role': role,
      'specialite': specialite,
    };
  }
}
