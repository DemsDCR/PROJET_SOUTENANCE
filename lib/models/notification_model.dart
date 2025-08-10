import 'package:cloud_firestore/cloud_firestore.dart';

class NotificationModel {
  final String id;
  final String userId;
  final String title;
  final String body;
  final DateTime date;
  final bool read;
  final String? serviceName;
  final String? clientId;
  final String? appointmentDate;

  NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.date,
    required this.read,
    this.serviceName,
    this.clientId,
    this.appointmentDate,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    return NotificationModel(
      id: id,
      userId: map['userId'] ?? '',
      title: map['title'] ?? '',
      body: map['body'] ?? '',
      date: map['date'] is Timestamp ? (map['date'] as Timestamp).toDate() : DateTime.now(),
      read: map['read'] ?? false,
      serviceName: map['serviceName'],
      clientId: map['clientId'],
      appointmentDate: map['appointmentDate'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'title': title,
      'body': body,
      'date': Timestamp.fromDate(date),
      'read': read,
      'serviceName': serviceName,
      'clientId': clientId,
      'appointmentDate': appointmentDate,
    };
  }
}