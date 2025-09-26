import 'package:cloud_firestore/cloud_firestore.dart';
//import '../models/service_model.dart';
import '../models/appointment_model.dart';
import '../models/user_model.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:http/http.dart' as http;
import '../../fcm_config.dart';
import '../models/notification_model.dart';
import '../services/notification_service.dart';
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
    
    // Sauvegarder dans la nouvelle structure multi-PME
    if (appointment.companyId.isNotEmpty) {
      await _firestore
          .collection('companies')
          .doc(appointment.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .set(appointment.toMap());
      print(' Rendez-vous créé dans la nouvelle structure multi-PME');
    }
    
    // Maintenir la compatibilité avec l'ancienne collection
    final docRef = await _firestore.collection('appointments').add(appointment.toMap());
    await _firestore.collection('appointments').doc(docRef.id).update({'id': docRef.id});
    print(' Rendez-vous créé dans l\'ancienne collection (compatibilité)');
    
    // Notifier le client et l'employé
    try {
      print(' Création des notifications pour le rendez-vous...');
      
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
      
      // Utiliser le service de notification unifié
      final notificationService = NotificationService();
      
      // Notification pour l'employé (PRIORITÉ HAUTE)
      print('📱 Notification employé: ${appointment.employeeId}');
      await notificationService.createAppointmentNotification(
        userId: appointment.employeeId,
        title: '🆕 Nouveau rendez-vous',
        body: 'Vous avez un nouveau rendez-vous de $userName pour $serviceName le $dateStr',
        companyId: appointment.companyId,
        serviceName: serviceName,
        clientId: appointment.userId,
        appointmentDate: dateStr,
      );
      
      // Envoyer la notification FCM push à l'employé
      print('📲 Envoi FCM à l\'employé: ${appointment.employeeId}');
      await sendFcmNotificationToUser(
        appointment.employeeId,
        '🆕 Nouveau rendez-vous',
        'Vous avez un nouveau rendez-vous de $userName pour $serviceName',
      );
      
      print(' Notification employé créée - En attente de confirmation');
      
      print(' Notifications initiales traitées - RDV en attente de confirmation');
      
    } catch (e) {
      print(' Erreur lors de la création des notifications: $e');
      // On ignore les erreurs de notification pour ne pas bloquer la création du rendez-vous
    }
    return docRef.id;
  }

  // Mettre à jour un rendez-vous
  Future<void> updateAppointment(AppointmentModel appointment) async {
    await _firestore.collection('appointments').doc(appointment.id).update(appointment.toMap());
    
    // Si c'est une mise à jour vers "confirmé", notifier le client
    if (appointment.statut.toLowerCase() == 'confirmé' || 
        appointment.statut.toLowerCase() == 'confirme' ||
        appointment.statut.toLowerCase() == 'confirmed') {
      await _notifyClientOfConfirmation(appointment);
    }
  }
  
  // Notifier le client de la confirmation du rendez-vous
  Future<void> _notifyClientOfConfirmation(AppointmentModel appointment) async {
    try {
      print('🔔 Notification de confirmation au client: ${appointment.userId}');
      
      // Récupérer les informations nécessaires
      final employeeDoc = await _firestore.collection('users').doc(appointment.employeeId).get();
      final serviceDoc = await _firestore.collection('services').doc(appointment.serviceId).get();
      
      if (!employeeDoc.exists || !serviceDoc.exists) {
        print(' ERREUR: Employé ou service non trouvé pour la notification');
        return;
      }
      
      final employeeName = employeeDoc.data()?['nom'] ?? 'Employé';
      final serviceName = serviceDoc.data()?['nom'] ?? 'Service';
      
      // Formater la date
      final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');
      final dateStr = appointment.dateTime != null ? dateFormat.format(appointment.dateTime!) : '';
      
      // Créer la notification de confirmation
      final notificationService = NotificationService();
      await notificationService.createAppointmentNotification(
        userId: appointment.userId,
        title: ' Rendez-vous confirmé !',
        body: 'Votre rendez-vous avec $employeeName pour $serviceName le $dateStr a été confirmé !',
        companyId: appointment.companyId,
        serviceName: serviceName,
        clientId: appointment.userId,
        appointmentDate: dateStr,
      );
      
      // Envoyer la notification FCM push
      await sendFcmNotificationToUser(
        appointment.userId,
        ' Rendez-vous confirmé !',
        'Votre rendez-vous avec $employeeName pour $serviceName a été confirmé !',
      );
      
      print(' Client notifié de la confirmation avec succès');
      
    } catch (e) {
      print(' ERREUR lors de la notification de confirmation: $e');
    }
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
        notes: updated.notes, companyId: '', availabilityId: '',
      );
    }
    
    // Sauvegarder la mise à jour
    await _firestore.collection('appointments').doc(updated.id).update(updated.toMap());
    
    // Si c'est une confirmation, notifier le client
    if (updated.statut.toLowerCase() == 'confirmé' || 
        updated.statut.toLowerCase() == 'confirme' ||
        updated.statut.toLowerCase() == 'confirmed') {
      await _notifyClientOfConfirmation(updated);
    }
  }

  // Confirmer un rendez-vous et notifier le client
  Future<void> confirmAppointment(String appointmentId) async {
    try {
      print('🔔 Confirmation du rendez-vous: $appointmentId');
      
      // Récupérer le rendez-vous
      final appointmentDoc = await _firestore.collection('appointments').doc(appointmentId).get();
      if (!appointmentDoc.exists) {
        throw Exception('Rendez-vous non trouvé');
      }
      
      // Mettre à jour le statut
      final updatedAppointment = AppointmentModel.fromMap(appointmentDoc.data()!, appointmentId);
      final confirmedAppointment = updatedAppointment.copyWith(statut: 'confirmé');
      
      // Sauvegarder et notifier
      await updateAppointment(confirmedAppointment);
      
      print(' Rendez-vous confirmé avec succès');
      
    } catch (e) {
      print(' ERREUR lors de la confirmation: $e');
      rethrow;
    }
  }
  
  // Envoyer une notification FCM à un utilisateur
  Future<void> sendFcmNotificationToUser(String userId, String title, String body) async {
    final userDoc = await _firestore.collection('users').doc(userId).get();
    final fcmToken = userDoc.data()?['fcmToken'];
    
    if (fcmToken == null) {
      print(' Token FCM manquant pour l\'utilisateur: $userId');
      return;
    }
    
    print(' Envoi de notification FCM à l\'utilisateur: $userId');
    print(' Token FCM: ${fcmToken.substring(0, 20)}...');
    
    final serverKey = fcmServerKey;
    final url = Uri.parse('https://fcm.googleapis.com/fcm/send');
    
    try {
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
        
        print(' Réponse FCM: ${response.statusCode} - ${response.body}');
        
        if (response.statusCode == 200) {
          print(' Notification FCM envoyée avec succès');
        } else {
          print(' Erreur FCM: ${response.statusCode}');
        }
      });
    } catch (e) {
      print(' Erreur lors de l\'envoi FCM: $e');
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
      print(' Erreur lors de l\'enregistrement Firestore: $e');
    }
  }
} 