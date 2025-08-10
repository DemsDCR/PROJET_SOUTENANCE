import 'package:cloud_firestore/cloud_firestore.dart';

class AppointmentModel {
  final String id;
  final String userId;
  final String employeeId;
  final String serviceId;
  final DateTime? dateTime;
  final String statut;
  final String? notes;

  AppointmentModel({
    required this.id,
    required this.userId,
    required this.employeeId,
    required this.serviceId,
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
      'dateTime': dateTime != null ? Timestamp.fromDate(dateTime!) : null,
      'statut': statut,
      'notes': notes,
    };
  }
}
