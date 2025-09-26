import 'package:cloud_firestore/cloud_firestore.dart';

class ServiceModel {
  final String id;
  final String nom;
  final String description;
  final int duree; // en minutes
  final double prix;
  final String companyId; // ID de la PME propriétaire

  ServiceModel({
    required this.id,
    required this.nom,
    required this.description,
    required this.duree,
    required this.prix,
    required this.companyId,
  });

  factory ServiceModel.fromMap(Map<String, dynamic> map, String id) {
    return ServiceModel(
      id: id,
      nom: map['nom'] ?? '',
      description: map['description'] ?? '',
      duree: map['duree'] ?? 60,
      prix: (map['prix'] ?? 0.0).toDouble(),
      companyId: map['companyId'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nom': nom,
      'description': description,
      'duree': duree,
      'prix': prix,
      'companyId': companyId,
    };
  }
}
