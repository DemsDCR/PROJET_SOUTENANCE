import 'package:cloud_firestore/cloud_firestore.dart';

/// Modèle pour gérer les disponibilités des employés
/// Stocke les créneaux horaires disponibles par employé et par date
class AvailabilityModel {
  final String id;
  final String employeeId;
  final String companyId;
  final DateTime date;
  final List<String> timeSlots; // ex: ["09:00", "10:00", "11:00"]
  final DateTime createdAt;
  final DateTime updatedAt;

  const AvailabilityModel({
    required this.id,
    required this.employeeId,
    required this.companyId,
    required this.date,
    required this.timeSlots,
    required this.createdAt,
    required this.updatedAt,
  });

  /// Créer un AvailabilityModel depuis Firestore
  factory AvailabilityModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    
    // Gérer les différents formats de date pour la compatibilité multi-PME
    DateTime date;
    if (data['date'] is Timestamp) {
      date = (data['date'] as Timestamp).toDate();
    } else if (data['date'] is String) {
      // Parser la date au format "yyyy-MM-dd"
      final dateParts = (data['date'] as String).split('-');
      date = DateTime(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
      );
    } else {
      date = DateTime.now();
    }
    
    // Gérer les timestamps de création et mise à jour
    DateTime createdAt;
    if (data['createdAt'] is Timestamp) {
      createdAt = (data['createdAt'] as Timestamp).toDate();
    } else {
      createdAt = DateTime.now();
    }
    
    DateTime updatedAt;
    if (data['updatedAt'] is Timestamp) {
      updatedAt = (data['updatedAt'] as Timestamp).toDate();
    } else {
      updatedAt = DateTime.now();
    }
    
    return AvailabilityModel(
      id: doc.id,
      employeeId: data['employeeId'] ?? '',
      companyId: data['companyId'] ?? '',
      date: date,
      timeSlots: List<String>.from(data['timeSlots'] ?? []),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// Créer un AvailabilityModel depuis un Map
  factory AvailabilityModel.fromMap(Map<String, dynamic> map, String id) {
    // Gérer les différents formats de date
    DateTime date;
    if (map['date'] is Timestamp) {
      date = (map['date'] as Timestamp).toDate();
    } else if (map['date'] is String) {
      final dateParts = (map['date'] as String).split('-');
      date = DateTime(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
      );
    } else {
      date = DateTime.now();
    }
    
    // Gérer les timestamps
    DateTime createdAt;
    if (map['createdAt'] is Timestamp) {
      createdAt = (map['createdAt'] as Timestamp).toDate();
    } else {
      createdAt = DateTime.now();
    }
    
    DateTime updatedAt;
    if (map['updatedAt'] is Timestamp) {
      updatedAt = (map['updatedAt'] as Timestamp).toDate();
    } else {
      updatedAt = DateTime.now();
    }
    
    return AvailabilityModel(
      id: id,
      employeeId: map['employeeId'] ?? '',
      companyId: map['companyId'] ?? '',
      date: date,
      timeSlots: List<String>.from(map['timeSlots'] ?? []),
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  /// Convertir en Map pour Firestore
  Map<String, dynamic> toMap() {
    return {
      'employeeId': employeeId,
      'companyId': companyId,
      'date': '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}',
      'timeSlots': timeSlots,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  /// Créer une copie avec des modifications
  AvailabilityModel copyWith({
    String? id,
    String? employeeId,
    String? companyId,
    DateTime? date,
    List<String>? timeSlots,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return AvailabilityModel(
      id: id ?? this.id,
      employeeId: employeeId ?? this.employeeId,
      companyId: companyId ?? this.companyId,
      date: date ?? this.date,
      timeSlots: timeSlots ?? this.timeSlots,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// Vérifier si un créneau est disponible
  bool isSlotAvailable(String timeSlot) {
    return timeSlots.contains(timeSlot);
  }

  /// Ajouter un créneau
  AvailabilityModel addTimeSlot(String timeSlot) {
    if (!timeSlots.contains(timeSlot)) {
      final newSlots = List<String>.from(timeSlots)..add(timeSlot);
      return copyWith(
        timeSlots: newSlots,
        updatedAt: DateTime.now(),
      );
    }
    return this;
  }

  /// Supprimer un créneau
  AvailabilityModel removeTimeSlot(String timeSlot) {
    if (timeSlots.contains(timeSlot)) {
      final newSlots = List<String>.from(timeSlots)..remove(timeSlot);
      return copyWith(
        timeSlots: newSlots,
        updatedAt: DateTime.now(),
      );
    }
    return this;
  }

  /// Vérifier si la disponibilité est vide
  bool get isEmpty => timeSlots.isEmpty;

  /// Obtenir le nombre de créneaux disponibles
  int get availableSlotsCount => timeSlots.length;

  @override
  String toString() {
    return 'AvailabilityModel(id: $id, employeeId: $employeeId, companyId: $companyId, date: $date, timeSlots: $timeSlots)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AvailabilityModel &&
        other.id == id &&
        other.employeeId == employeeId &&
        other.companyId == companyId &&
        other.date == date;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        employeeId.hashCode ^
        companyId.hashCode ^
        date.hashCode;
  }
}
