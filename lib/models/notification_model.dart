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
  final String? companyId; // Ajout du companyId pour la structure multi-PME
  final String? notificationType; // Type de notification (appointment, reminder, system, etc.)
  final Map<String, dynamic>? metadata; // Données supplémentaires
  final DateTime? readAt; // Date de lecture
  final String? priority; // Priorité de la notification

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
    this.companyId,
    this.notificationType,
    this.metadata,
    this.readAt,
    this.priority,
  });

  factory NotificationModel.fromMap(Map<String, dynamic> map, String id) {
    try {
      DateTime parseDate(dynamic dateValue) {
        if (dateValue is Timestamp) {
          return dateValue.toDate();
        } else if (dateValue is String) {
          return DateTime.tryParse(dateValue) ?? DateTime.now();
        } else if (dateValue is DateTime) {
          return dateValue;
        }
        return DateTime.now();
      }

      DateTime? parseReadAt(dynamic readAtValue) {
        if (readAtValue is Timestamp) {
          return readAtValue.toDate();
        } else if (readAtValue is String) {
          return DateTime.tryParse(readAtValue);
        } else if (readAtValue is DateTime) {
          return readAtValue;
        }
        return null;
      }

      return NotificationModel(
        id: id,
        userId: map['userId']?.toString() ?? '',
        title: map['title']?.toString() ?? '',
        body: map['body']?.toString() ?? '',
        date: parseDate(map['date']),
        read: map['read'] == true,
        serviceName: map['serviceName']?.toString(),
        clientId: map['clientId']?.toString(),
        appointmentDate: map['appointmentDate']?.toString(),
        companyId: map['companyId']?.toString(),
        notificationType: map['notificationType']?.toString() ?? 'general',
        metadata: map['metadata'] is Map ? Map<String, dynamic>.from(map['metadata']) : null,
        readAt: parseReadAt(map['readAt']),
        priority: map['priority']?.toString() ?? 'normal',
      );
    } catch (e) {
      print(' Erreur lors du parsing de la notification: $e');
      // Retourner une notification par défaut en cas d'erreur
      return NotificationModel(
        id: id,
        userId: map['userId']?.toString() ?? 'unknown',
        title: map['title']?.toString() ?? 'Notification',
        body: map['body']?.toString() ?? 'Contenu non disponible',
        date: DateTime.now(),
        read: false,
        notificationType: 'error',
        priority: 'low',
      );
    }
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
      'companyId': companyId,
      'notificationType': notificationType ?? 'general',
      'metadata': metadata,
      'readAt': readAt != null ? Timestamp.fromDate(readAt!) : null,
      'priority': priority ?? 'normal',
    };
  }

  // Copie avec modifications
  NotificationModel copyWith({
    String? id,
    String? userId,
    String? title,
    String? body,
    DateTime? date,
    bool? read,
    String? serviceName,
    String? clientId,
    String? appointmentDate,
    String? companyId,
    String? notificationType,
    Map<String, dynamic>? metadata,
    DateTime? readAt,
    String? priority,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      title: title ?? this.title,
      body: body ?? this.body,
      date: date ?? this.date,
      read: read ?? this.read,
      serviceName: serviceName ?? this.serviceName,
      clientId: clientId ?? this.clientId,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      companyId: companyId ?? this.companyId,
      notificationType: notificationType ?? this.notificationType,
      metadata: metadata ?? this.metadata,
      readAt: readAt ?? this.readAt,
      priority: priority ?? this.priority,
    );
  }

  // Vérifier si la notification est urgente
  bool get isUrgent => priority == 'high' || priority == 'urgent';
  
  // Vérifier si la notification est ancienne (plus de 7 jours)
  bool get isOld {
    final sevenDaysAgo = DateTime.now().subtract(Duration(days: 7));
    return date.isBefore(sevenDaysAgo);
  }
  
  // Vérifier si la notification est d'aujourd'hui
  bool get isToday {
    final now = DateTime.now();
    return date.year == now.year && 
           date.month == now.month && 
           date.day == now.day;
  }
  
  // Vérifier si la notification est d'hier
  bool get isYesterday {
    final yesterday = DateTime.now().subtract(Duration(days: 1));
    return date.year == yesterday.year && 
           date.month == yesterday.month && 
           date.day == yesterday.day;
  }

  @override
  String toString() {
    return 'NotificationModel(id: $id, title: $title, read: $read, type: $notificationType)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationModel && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;
}