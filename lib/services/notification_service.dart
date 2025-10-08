import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import '../fcm_config.dart';
import '../models/notification_model.dart';

/// Service unifié pour la gestion des notifications
class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  /// Enregistrer le token FCM pour un utilisateur
  Future<void> registerFcmToken(String userId, {String? companyId}) async {
    try {
      final token = await _messaging.getToken();
      if (token == null) return;

      // Mettre à jour dans la collection users principale
      await _firestore.collection('users').doc(userId).update({
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
      });

      // Si companyId est fourni, mettre à jour aussi dans la structure multi-PME
      if (companyId != null && companyId.isNotEmpty) {
        try {
          await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('users')
              .doc(userId)
              .set({
            'fcmToken': token,
            'lastTokenUpdate': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        } catch (e) {
          print(' Erreur lors de la mise à jour du token dans la structure multi-PME: $e');
        }
      }

      print(' Token FCM enregistré avec succès');
    } catch (e) {
      print(' Erreur lors de l\'enregistrement du token FCM: $e');
      rethrow;
    }
  }

  /// Créer une notification dans la structure multi-PME
  Future<String> createNotification(NotificationModel notification) async {
    try {
      String notificationId = '';
      
      // Si companyId est spécifié, créer dans la structure multi-PME
      if (notification.companyId != null && notification.companyId!.isNotEmpty) {
        try {
          final docRef = await _firestore
              .collection('companies')
              .doc(notification.companyId)
              .collection('notifications')
              .add(notification.toMap());
          notificationId = docRef.id;
          print(' Notification créée dans la structure multi-PME: $notificationId');
        } catch (e) {
          print(' Erreur lors de la création multi-PME: $e');
        }
      }
      
      // Créer aussi dans la collection globale pour la compatibilité (fallback)
      try {
        final globalDocRef = await _firestore
            .collection('notifications')
            .add(notification.toMap());
        
        // Mettre à jour l'ID dans la collection globale
        await _firestore
            .collection('notifications')
            .doc(globalDocRef.id)
            .update({'id': globalDocRef.id});
        
        print(' Notification créée dans la collection globale: ${globalDocRef.id}');
        
        // Si pas d'ID multi-PME, utiliser l'ID global
        if (notificationId.isEmpty) {
          notificationId = globalDocRef.id;
        }
      } catch (e) {
        print(' Erreur lors de la création globale: $e');
        // Ne pas faire échouer l'opération
      }
      
      if (notificationId.isEmpty) {
        throw Exception('Impossible de créer la notification dans aucune collection');
      }
      
      return notificationId;
    } catch (e) {
      print(' Erreur lors de la création de la notification: $e');
      rethrow;
    }
  }

  /// Récupérer les notifications d'un utilisateur avec fallback
  Future<List<NotificationModel>> getUserNotifications({
    required String userId,
    String? companyId,
    int limit = 50,
    bool unreadOnly = false,
  }) async {
    try {
      List<NotificationModel> notifications = [];
      
      // Essayer d'abord la structure multi-PME si companyId est fourni
      if (companyId != null && companyId.isNotEmpty) {
        try {
          Query query = _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .where('userId', isEqualTo: userId)
              .orderBy('date', descending: true)
              .limit(limit);
          
          if (unreadOnly) {
            query = query.where('read', isEqualTo: false);
          }
          
          final snapshot = await query.get();
          notifications = snapshot.docs
              .map((doc) => NotificationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
              .toList();
          
          print(' ${notifications.length} notifications récupérées depuis la structure multi-PME');
          return notifications;
        } catch (e) {
          print(' Erreur avec la structure multi-PME, fallback vers la collection globale: $e');
        }
      }
      
      // Fallback vers la collection globale
      Query query = _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('date', descending: true)
          .limit(limit);
      
      if (unreadOnly) {
        query = query.where('read', isEqualTo: false);
      }
      
      final snapshot = await query.get();
      notifications = snapshot.docs
          .map((doc) => NotificationModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
          .toList();
      
      print(' ${notifications.length} notifications récupérées depuis la collection globale');
      return notifications;
      
    } catch (e) {
      print(' Erreur lors de la récupération des notifications: $e');
      return [];
    }
  }

  /// Marquer une notification comme lue
  Future<void> markAsRead(String notificationId, {String? companyId}) async {
    try {
      bool updated = false;
      
      // Mettre à jour dans la structure multi-PME si companyId est fourni
      if (companyId != null && companyId.isNotEmpty) {
        try {
          await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .doc(notificationId)
              .update({
            'read': true,
            'readAt': FieldValue.serverTimestamp(),
          });
          print(' Notification marquée comme lue dans la structure multi-PME');
          updated = true;
        } catch (e) {
          print(' Erreur lors de la mise à jour multi-PME: $e');
        }
      }
      
      // Essayer de mettre à jour dans la collection globale (fallback)
      try {
        await _firestore
            .collection('notifications')
            .doc(notificationId)
            .update({
          'read': true,
          'readAt': FieldValue.serverTimestamp(),
        });
        print(' Notification marquée comme lue dans la collection globale');
        updated = true;
      } catch (e) {
        print(' Erreur lors de la mise à jour globale: $e');
        // Ne pas faire échouer l'opération si la collection globale n'existe pas
      }
      
      if (!updated) {
        print(' Aucune notification n\'a pu être mise à jour');
      }
    } catch (e) {
      print(' Erreur lors du marquage comme lu: $e');
      // Ne pas faire échouer l'opération
    }
  }

  /// Supprimer une notification
  Future<void> deleteNotification(String notificationId, {String? companyId}) async {
    try {
      bool deleted = false;
      
      // Supprimer de la structure multi-PME si companyId est fourni
      if (companyId != null && companyId.isNotEmpty) {
        try {
          await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .doc(notificationId)
              .delete();
          print(' Notification supprimée de la structure multi-PME');
          deleted = true;
        } catch (e) {
          print(' Erreur lors de la suppression multi-PME: $e');
        }
      }
      
      // Essayer de supprimer de la collection globale (fallback)
      try {
        await _firestore
            .collection('notifications')
            .doc(notificationId)
            .delete();
        print(' Notification supprimée de la collection globale');
        deleted = true;
      } catch (e) {
        print(' Erreur lors de la suppression globale: $e');
        // Ne pas faire échouer l'opération si la collection globale n'existe pas
      }
      
      if (!deleted) {
        print(' Aucune notification n\'a pu être supprimée');
      }
    } catch (e) {
      print(' Erreur lors de la suppression: $e');
      // Ne pas faire échouer l'opération
    }
  }

  /// Créer une notification de rendez-vous
  Future<void> createAppointmentNotification({
    required String userId,
    required String title,
    required String body,
    String? companyId,
    String? serviceName,
    String? clientId,
    String? appointmentDate,
  }) async {
    final notification = NotificationModel(
      id: '',
      userId: userId,
      title: title,
      body: body,
      date: DateTime.now(),
      read: false,
      serviceName: serviceName,
      clientId: clientId,
      appointmentDate: appointmentDate,
      companyId: companyId,
      notificationType: 'appointment',
      metadata: {
        'createdAt': FieldValue.serverTimestamp(),
        'priority': 'high',
      },
    );
    
    await createNotification(notification);
  }

  /// Créer une notification système
  Future<void> createSystemNotification({
    required String userId,
    required String title,
    required String body,
    String? companyId,
    Map<String, dynamic>? metadata,
  }) async {
    final notification = NotificationModel(
      id: '',
      userId: userId,
      title: title,
      body: body,
      date: DateTime.now(),
      read: false,
      companyId: companyId,
      notificationType: 'system',
      metadata: metadata,
    );
    
    await createNotification(notification);
  }

  /// Envoyer une notification FCM à un utilisateur (client ou employé)
  Future<void> sendFcmNotificationToUser(String userId, String title, String body) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      final fcmToken = userDoc.data()?['fcmToken'];
      if (fcmToken == null || (fcmToken is String && fcmToken.trim().isEmpty)) {
        print('❗ Token FCM manquant pour l\'utilisateur: $userId');
        return;
      }

      final serverKey = fcmServerKey; // Doit être configuré dans fcm_config.dart
      if (serverKey.isEmpty || serverKey == 'VOTRE_CLE_FCM_ICI') {
        print('❗ Clé serveur FCM non configurée. Configurez fcmServerKey dans fcm_config.dart.');
        return;
      }
      final url = Uri.parse('https://fcm.googleapis.com/fcm/send');

      print('📲 Envoi FCM → user=$userId token=${(fcmToken as String).substring(0, 16)}… title="$title"');
      final response = await http.post(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'key=$serverKey',
        },
        body: '{"to":"$fcmToken","notification":{"title":"$title","body":"$body"}}',
      );
      if (response.statusCode == 200) {
        print('✅ FCM envoyé: ${response.statusCode} - ${response.body}');
      } else {
        print('❌ FCM échec: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('❌ Erreur envoi FCM: $e');
    }
  }

  /// Écouter les notifications en temps réel avec gestion d'erreur robuste
  Stream<List<NotificationModel>> listenToNotifications({
    required String userId,
    String? companyId,
    bool unreadOnly = false,
  }) {
    try {
      // Essayer la structure multi-PME d'abord
      if (companyId != null && companyId.isNotEmpty) {
        try {
          Query query = _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .where('userId', isEqualTo: userId)
              .orderBy('date', descending: true)
              .limit(100); // Limiter pour éviter la surcharge
          
          if (unreadOnly) {
            query = query.where('read', isEqualTo: false);
          }
          
          return query.snapshots().map((snapshot) {
            try {
              return snapshot.docs
                  .map((doc) => NotificationModel.fromMap(
                      doc.data() as Map<String, dynamic>, doc.id))
                  .toList();
            } catch (e) {
              print(' Erreur lors du parsing des notifications: $e');
              return <NotificationModel>[];
            }
          }).handleError((error) {
            print(' Erreur dans le stream multi-PME: $error');
            return <NotificationModel>[];
          });
        } catch (e) {
          print(' Erreur avec l\'écoute multi-PME, fallback vers la collection globale: $e');
        }
      }
      
      // Fallback vers la collection globale
      Query query = _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('date', descending: true)
          .limit(100);
      
      if (unreadOnly) {
        query = query.where('read', isEqualTo: false);
      }
      
      return query.snapshots().map((snapshot) {
        try {
          return snapshot.docs
              .map((doc) => NotificationModel.fromMap(
                  doc.data() as Map<String, dynamic>, doc.id))
              .toList();
        } catch (e) {
          print(' Erreur lors du parsing des notifications: $e');
          return <NotificationModel>[];
        }
      }).handleError((error) {
        print(' Erreur dans le stream global: $error');
        return <NotificationModel>[];
      });
      
    } catch (e) {
      print(' Erreur lors de l\'écoute des notifications: $e');
      return Stream.value(<NotificationModel>[]);
    }
  }

  /// Compter les notifications non lues
  Future<int> getUnreadCount(String userId, {String? companyId}) async {
    try {
      // Essayer la structure multi-PME d'abord
      if (companyId != null && companyId.isNotEmpty) {
        try {
          final snapshot = await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .where('userId', isEqualTo: userId)
              .where('read', isEqualTo: false)
              .get();
          
          return snapshot.docs.length;
        } catch (e) {
          print(' Erreur avec le comptage multi-PME: $e');
        }
      }
      
      // Fallback vers la collection globale
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .where('read', isEqualTo: false)
          .get();
      
      return snapshot.docs.length;
      
    } catch (e) {
      print(' Erreur lors du comptage des notifications: $e');
      return 0;
    }
  }

  /// Nettoyer les anciennes notifications (plus de 30 jours)
  Future<void> cleanupOldNotifications({String? companyId}) async {
    try {
      final thirtyDaysAgo = DateTime.now().subtract(Duration(days: 30));
      
      if (companyId != null && companyId.isNotEmpty) {
        try {
          final snapshot = await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('notifications')
              .where('date', isLessThan: Timestamp.fromDate(thirtyDaysAgo))
              .get();
          
          for (var doc in snapshot.docs) {
            await doc.reference.delete();
          }
          print(' ${snapshot.docs.length} anciennes notifications supprimées de la structure multi-PME');
        } catch (e) {
          print(' Erreur lors du nettoyage multi-PME: $e');
        }
      }
      
      // Nettoyer aussi la collection globale
      final globalSnapshot = await _firestore
          .collection('notifications')
          .where('date', isLessThan: Timestamp.fromDate(thirtyDaysAgo))
          .get();
      
      for (var doc in globalSnapshot.docs) {
        await doc.reference.delete();
      }
      print(' ${globalSnapshot.docs.length} anciennes notifications supprimées de la collection globale');
      
    } catch (e) {
      print(' Erreur lors du nettoyage des notifications: $e');
    }
  }
}
