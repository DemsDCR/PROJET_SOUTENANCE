import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rende_vous/models/notification_model.dart';
//import 'models/notification_model.dart';

// Script de debug pour vérifier les notifications
class NotificationDebugger {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Vérifier toutes les notifications dans Firestore
  static Future<void> checkAllNotifications() async {
    try {
      print('🔍 Vérification de toutes les notifications...');
      final snapshot = await _firestore.collection('notifications').get();
      
      print('📊 Nombre total de notifications: ${snapshot.docs.length}');
      
      for (var doc in snapshot.docs) {
        final notification = NotificationModel.fromMap(doc.data(), doc.id);
        print('  - ID: ${notification.id}');
        print('    UserID: ${notification.userId}');
        print('    Title: ${notification.title}');
        print('    Body: ${notification.body}');
        print('    Date: ${notification.date}');
        print('    Read: ${notification.read}');
        print('    ---');
      }
    } catch (e) {
      print('❌ Erreur lors de la vérification: $e');
    }
  }

  // Vérifier les notifications d'un utilisateur spécifique
  static Future<void> checkUserNotifications(String userId) async {
    try {
      print('🔍 Vérification des notifications pour l\'utilisateur: $userId');
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .get();
      
      print('📊 Nombre de notifications pour cet utilisateur: ${snapshot.docs.length}');
      
      for (var doc in snapshot.docs) {
        final notification = NotificationModel.fromMap(doc.data(), doc.id);
        print('  - ${notification.title}: ${notification.body} (${notification.read ? 'lu' : 'non lu'})');
      }
    } catch (e) {
      print('❌ Erreur lors de la vérification: $e');
    }
  }

  // Vérifier les utilisateurs employés
  static Future<void> checkEmployees() async {
    try {
      print('🔍 Vérification des employés...');
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .get();
      
      print('📊 Nombre d\'employés: ${snapshot.docs.length}');
      
      for (var doc in snapshot.docs) {
        final data = doc.data();
        print('  - ID: ${doc.id}');
        print('    Nom: ${data['nom'] ?? 'N/A'}');
        print('    Email: ${data['email'] ?? 'N/A'}');
        print('    Role: ${data['role'] ?? 'N/A'}');
        print('    FCM Token: ${data['fcmToken'] != null ? 'Présent' : 'Absent'}');
        print('    ---');
      }
    } catch (e) {
      print('❌ Erreur lors de la vérification: $e');
    }
  }

  // Créer une notification de test manuellement
  static Future<void> createTestNotification(String employeeId) async {
    try {
      print('🧪 Création d\'une notification de test...');
      
      final testNotification = NotificationModel(
        id: '',
        userId: employeeId,
        title: '🧪 Test Notification',
        body: 'Ceci est une notification de test\nClient: Test Client\nService: Test Service\nDate: ${DateTime.now()}\nPrix: 50€',
        date: DateTime.now(),
        read: false,
      );

      final docRef = await _firestore.collection('notifications').add(testNotification.toMap());
      print('✅ Notification de test créée avec l\'ID: ${docRef.id}');
      
      // Vérifier que la notification a été créée
      final createdDoc = await _firestore.collection('notifications').doc(docRef.id).get();
      if (createdDoc.exists) {
        print('✅ Notification confirmée dans Firestore');
      } else {
        print('❌ Notification non trouvée dans Firestore');
      }
    } catch (e) {
      print('❌ Erreur lors de la création de la notification de test: $e');
    }
  }

  // Vérifier la structure de la collection notifications
  static Future<void> checkNotificationsStructure() async {
    try {
      print('🔍 Vérification de la structure de la collection notifications...');
      final snapshot = await _firestore.collection('notifications').limit(1).get();
      
      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        print('📋 Structure d\'une notification:');
        doc.data().forEach((key, value) {
          print('  - $key: $value (${value.runtimeType})');
        });
      } else {
        print('📋 Aucune notification trouvée dans la collection');
      }
    } catch (e) {
      print('❌ Erreur lors de la vérification de la structure: $e');
    }
  }
}

// Instructions d'utilisation:
// 1. Appelez NotificationDebugger.checkAllNotifications() pour voir toutes les notifications
// 2. Appelez NotificationDebugger.checkEmployees() pour voir les employés
// 3. Appelez NotificationDebugger.createTestNotification(employeeId) pour créer une notification de test
// 4. Appelez NotificationDebugger.checkNotificationsStructure() pour vérifier la structure 