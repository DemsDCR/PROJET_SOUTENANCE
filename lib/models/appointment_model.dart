import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String id;
  final String userId;
  final String employeeId;
  final String serviceId;
  final String companyId; // ID de la PME
  final String availabilityId; // ID de la disponibilité réservée
  final DateTime? dateTime;
  final String statut;
  final String? notes;

  AppointmentModel({
    required this.id,
    required this.userId,
    required this.employeeId,
    required this.serviceId,
    required this.companyId,
    required this.availabilityId,
    required this.dateTime,
    required this.statut,
    this.notes,
  });

  factory AppointmentModel.fromMap(Map<String, dynamic> map, String id) {
    return AppointmentModel(
      id: id,
      userId: map['userId'] ?? '',
      employeeId: map['employeeId'] ?? '',
      serviceId: map['serviceId'] ?? '',
      companyId: map['companyId'] ?? '',
      availabilityId: map['availabilityId'] ?? '',
      dateTime: map['dateTime'] != null ? (map['dateTime'] is Timestamp ? map['dateTime'].toDate() : DateTime.parse(map['dateTime'].toString())) : null,
      statut: map['statut'] ?? '',
      notes: map['notes'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'employeeId': employeeId,
      'serviceId': serviceId,
      'companyId': companyId,
      'availabilityId': availabilityId,
      'dateTime': dateTime != null ? Timestamp.fromDate(dateTime!) : null,
      'statut': statut,
      'notes': notes,
    };
  }

  AppointmentModel copyWith({
    String? id,
    String? userId,
    String? employeeId,
    String? serviceId,
    String? companyId,
    String? availabilityId,
    DateTime? dateTime,
    String? statut,
    String? notes,
  }) {
    return AppointmentModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      employeeId: employeeId ?? this.employeeId,
      serviceId: serviceId ?? this.serviceId,
      companyId: companyId ?? this.companyId,
      availabilityId: availabilityId ?? this.availabilityId,
      dateTime: dateTime ?? this.dateTime,
      statut: statut ?? this.statut,
      notes: notes ?? this.notes,
    );
  }

  @override
  String toString() {
    return 'AppointmentModel(id: $id, userId: $userId, employeeId: $employeeId, serviceId: $serviceId, companyId: $companyId, availabilityId: $availabilityId, dateTime: $dateTime, statut: $statut, notes: $notes)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppointmentModel &&
        other.id == id &&
        other.userId == userId &&
        other.employeeId == employeeId &&
        other.serviceId == serviceId &&
        other.companyId == companyId &&
        other.availabilityId == availabilityId &&
        other.dateTime == dateTime &&
        other.statut == statut &&
        other.notes == notes;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        userId.hashCode ^
        employeeId.hashCode ^
        serviceId.hashCode ^
        companyId.hashCode ^
        availabilityId.hashCode ^
        dateTime.hashCode ^
        statut.hashCode ^
        notes.hashCode;
  }
}
