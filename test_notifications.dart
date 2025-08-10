import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:rende_vous/models/notification_model.dart';
//import 'models/notification_model.dart';

// Script de test pour les notifications
class NotificationTester {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Test: Envoyer une notification de test à un employé
  static Future<void> sendTestNotificationToEmployee(String employeeId) async {
    try {
      final testNotification = NotificationModel(
        id: '',
        userId: employeeId,
        title: '🆕 Nouveau rendez-vous',
        body: 'Client: Jean Dupont\nService: Coupe de cheveux\nDate: 15/12/2024 à 14:30\nPrix: 25€',
        date: DateTime.now(),
        read: false,
      );

      await _firestore.collection('notifications').add(testNotification.toMap());
      print('✅ Notification de test envoyée avec succès à l\'employé $employeeId');
    } catch (e) {
      print('❌ Erreur lors de l\'envoi de la notification de test: $e');
    }
  }

  // Test: Vérifier les notifications d'un utilisateur
  static Future<void> checkUserNotifications(String userId) async {
    try {
      final snapshot = await _firestore
          .collection('notifications')
          .where('userId', isEqualTo: userId)
          .orderBy('date', descending: true)
          .get();

      print('📋 Notifications pour l\'utilisateur $userId:');
      for (var doc in snapshot.docs) {
        final notification = NotificationModel.fromMap(doc.data(), doc.id);
        print('  - ${notification.title}: ${notification.body} (${notification.read ? 'lu' : 'non lu'})');
      }
    } catch (e) {
      print('❌ Erreur lors de la vérification des notifications: $e');
    }
  }

  // Test: Simuler la création d'un rendez-vous
  static Future<void> simulateAppointmentCreation() async {
    try {
      // Récupérer un employé de test
      final employeesSnapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .limit(1)
          .get();

      if (employeesSnapshot.docs.isEmpty) {
        print('❌ Aucun employé trouvé pour le test');
        return;
      }

      final employeeId = employeesSnapshot.docs.first.id;
      final employeeData = employeesSnapshot.docs.first.data();

      // Créer une notification simulée
      final testNotification = NotificationModel(
        id: '',
        userId: employeeId,
        title: '🆕 Nouveau rendez-vous',
        body: 'Client: Marie Martin\nService: Manucure\nDate: 20/12/2024 à 10:00\nPrix: 35€',
        date: DateTime.now(),
        read: false,
      );

      await _firestore.collection('notifications').add(testNotification.toMap());
      print('✅ Rendez-vous simulé créé pour l\'employé: ${employeeData['nom']}');
      print('📱 L\'employé devrait voir la notification dans son interface');
    } catch (e) {
      print('❌ Erreur lors de la simulation: $e');
    }
  }
}

// Instructions d'utilisation:
// 1. Pour tester les notifications, appelez NotificationTester.simulateAppointmentCreation()
// 2. L'employé connecté devrait voir la notification apparaître en temps réel
// 3. Le badge rouge sur l'icône de notification devrait s'incrémenter
// 4. L'animation de l'icône devrait se déclencher 