import 'package:cloud_firestore/cloud_firestore.dart';
//import '../models/service_model.dart';
import '../models/appointment_model.dart';
import '../models/user_model.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import '../../fcm_config.dart';
import '../models/notification_model.dart';
import 'package:intl/intl.dart';

class FirebaseInitializer {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Initialiser toutes les collections avec des données d'exemple
  Future<void> initializeCollections() async {
    try {
      // await _initializeAppointments(); // supprimé
    } catch (e) {
      rethrow;
    }
  }

  // (Supprimer complètement la fonction _initializeAppointments)

  // Vérifier si les collections existent déjà
  Future<bool> areCollectionsEmpty() async {
    try {
      final usersSnapshot = await _firestore.collection('users').limit(1).get();
      final servicesSnapshot = await _firestore.collection('services').limit(1).get();
      final appointmentsSnapshot = await _firestore.collection('appointments').limit(1).get();
      
      return usersSnapshot.docs.isEmpty && 
          servicesSnapshot.docs.isEmpty && 
          appointmentsSnapshot.docs.isEmpty;
    } catch (e) {
      return true; // En cas d'erreur, on considère qu'il faut initialiser
    }
  }

  // Initialiser seulement si nécessaire
  Future<void> initializeIfNeeded() async {
    try {
      // Vérifier si les collections existent déjà
      final usersSnapshot = await FirebaseFirestore.instance.collection('users').get();
      final servicesSnapshot = await FirebaseFirestore.instance.collection('services').get();
      final appointmentsSnapshot = await FirebaseFirestore.instance.collection('appointments').get();

      if (usersSnapshot.docs.isEmpty) {
        // await _initializeUsers(); // supprimé
      }

      if (servicesSnapshot.docs.isEmpty) {
        // await _initializeServices(); // supprimé
      }

      if (appointmentsSnapshot.docs.isEmpty) {
        // await _initializeAppointments(); // supprimé
      }

    } catch (e) {
      rethrow;
    }
  }

  // Charger les utilisateurs existants depuis Firebase
  Future<List<UserModel>> loadExistingUsers() async {
    try {
      final snapshot = await _firestore.collection('users').get();
      final users = snapshot.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
      return users;
    } catch (e) {
      return [];
    }
  }

  // Charger les employés depuis la collection users
  Future<List<UserModel>> loadEmployees() async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .get();
      
      final employees = snapshot.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
      
      return employees;
    } catch (e) {
      return [];
    }
  }

  // Vérifier si un utilisateur existe dans Firestore
  Future<UserModel?> getUserFromFirestore(String email) async {
    try {
      final snapshot = await _firestore
          .collection('users')
          .where('email', isEqualTo: email)
          .limit(1)
          .get();
      
      if (snapshot.docs.isNotEmpty) {
        final doc = snapshot.docs.first;
        return UserModel.fromMap(doc.data(), doc.id);
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // Vérifier la disponibilité d'un créneau
  Future<bool> isSlotAvailable(String employeeId, DateTime dateTime) async {
    final snapshot = await _firestore
        .collection('appointments')
        .where('employeeId', isEqualTo: employeeId)
        .where('dateTime', isEqualTo: Timestamp.fromDate(dateTime))
        .get();
    return snapshot.docs.isEmpty;
  }

  // Créer un rendez-vous avec vérification
  Future<String?> createAppointment(AppointmentModel appointment) async {
    final isAvailable = await isSlotAvailable(appointment.employeeId, appointment.dateTime!);
    if (!isAvailable) {
      throw Exception('Ce créneau est déjà réservé.');
    }
    
    final docRef = await _firestore.collection('appointments').add(appointment.toMap());
    await _firestore.collection('appointments').doc(docRef.id).update({'id': docRef.id});
    
    // Notifier le client et l'employé
    try {
      // Récupérer les infos utilisateur et employé
      final userDoc = await _firestore.collection('users').doc(appointment.userId).get();
      final employeeDoc = await _firestore.collection('users').doc(appointment.employeeId).get();
      final serviceDoc = await _firestore.collection('services').doc(appointment.serviceId).get();
      
      final userName = userDoc.data()?['nom'] ?? 'Client';
      final employeeName = employeeDoc.data()?['nom'] ?? 'Employé';
      final serviceName = serviceDoc.data()?['nom'] ?? 'Service';
      final servicePrice = serviceDoc.data()?['prix'] ?? 0;
      
      // Formater la date pour un affichage plus lisible
      final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');
      final dateStr = appointment.dateTime != null ? dateFormat.format(appointment.dateTime!) : '';
      
      // Notification pour l'employé (simplifiée avec données essentielles)
      final employeeNotification = NotificationModel(
        id: '',
        userId: appointment.employeeId,
        title: 'Nouveau rendez-vous',
        body: 'Vous avez un nouveau rendez-vous',
        date: DateTime.now(),
        read: false,
        serviceName: serviceName,
        clientId: appointment.userId,
        appointmentDate: dateStr,
      );
      
      // Enregistrer directement dans Firestore
      await _firestore.collection('notifications').add(employeeNotification.toMap());
      
      // Envoyer la notification FCM
      await sendFcmNotificationToUser(
        appointment.employeeId,
        'Nouveau rendez-vous',
        'Vous avez un nouveau rendez-vous',
      );
      
      // Notification pour le client (simplifiée)
      await sendFcmNotificationToUser(
        appointment.userId,
        'Rendez-vous confirmé',
        'Votre rendez-vous est confirmé',
      );
    } catch (e) {
      // On ignore les erreurs de notification pour ne pas bloquer la création
    }
    return docRef.id;
  }

  // Mettre à jour un rendez-vous
  Future<void> updateAppointment(AppointmentModel appointment) async {
    await _firestore.collection('appointments').doc(appointment.id).update(appointment.toMap());
  }

Future<void> deleteAppointment(String appointmentId) async {
  try {
    await _firestore.collection('appointments').doc(appointmentId).delete();
  } catch (e) {
    // Gestion silencieuse de l'erreur
  }
}


  // Mettre à jour un rendez-vous avec logique métier (créneau, statut)
  Future<void> updateAppointmentWithLogic(AppointmentModel updated, {DateTime? oldDateTime}) async {
    // Si la date/heure a changé, vérifier la disponibilité
    if (oldDateTime == null || updated.dateTime != oldDateTime) {
      final isAvailable = await isSlotAvailable(updated.employeeId, updated.dateTime!);
      if (!isAvailable) {
        throw Exception('Ce créneau est déjà réservé.');
      }
      // Remettre le statut à 'en_attente' si la date/heure change
      updated = AppointmentModel(
        id: updated.id,
        userId: updated.userId,
        employeeId: updated.employeeId,
        serviceId: updated.serviceId,
        dateTime: updated.dateTime,
        statut: 'en_attente',
        notes: updated.notes,
      );
    }
    await _firestore.collection('appointments').doc(updated.id).update(updated.toMap());
  }

  // Envoyer une notification FCM à un utilisateur
  Future<void> sendFcmNotificationToUser(String userId, String title, String body) async {
    final userDoc = await _firestore.collection('users').doc(userId).get();
    final fcmToken = userDoc.data()?['fcmToken'];
    
    if (fcmToken == null) {
      return;
    }
    
    final serverKey = fcmServerKey;
    final url = Uri.parse('https://fcm.googleapis.com/fcm/send');
    
    try {
      await Future.delayed(Duration(milliseconds: 100));
      await Future(() async {
        final response = await http.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'key=$serverKey',
          },
          body: '''{
            "to": "$fcmToken",
            "notification": {
              "title": "$title",
              "body": "$body"
            }
          }''',
        );
      });
    } catch (e) {
      // Gestion silencieuse de l'erreur FCM
    }
    
    // Enregistrer la notification dans Firestore
    try {
      final notif = NotificationModel(
        id: '',
        userId: userId,
        title: title,
        body: body,
        date: DateTime.now(),
        read: false,
        serviceName: null, // Sera rempli lors de la création du RDV
        clientId: null, // Sera rempli lors de la création du RDV
        appointmentDate: null, // Sera rempli lors de la création du RDV
      );
      await _firestore.collection('notifications').add(notif.toMap());
    } catch (e) {
      // Gestion silencieuse de l'erreur Firestore
    }
  }
} 