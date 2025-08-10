import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/service_model.dart';
import '../models/appointment_model.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // === GESTION DES UTILISATEURS ===
  
  // Créer un utilisateur
  Future<void> createUser(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.id).set(user.toMap());
    } catch (e) {
      rethrow;
    }
  }

  // Obtenir un utilisateur par ID
  Future<UserModel?> getUser(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!, doc.id);
      } else {
        return null;
      }
    } catch (e) {
      rethrow;
    }
  }

  // Mettre à jour un utilisateur
  Future<void> updateUser(UserModel user) async {
    await _firestore.collection('users').doc(user.id).update(user.toMap());
  }

  // Supprimer un utilisateur
  Future<void> deleteUser(String userId) async {
    await _firestore.collection('users').doc(userId).delete();
  }

  // Obtenir tous les utilisateurs
  Future<List<UserModel>> getAllUsers() async {
    final snapshot = await _firestore.collection('users').get();
    return snapshot.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
  }

  // Obtenir tous les employés (utilisateurs avec rôle 'employee')
  Future<List<UserModel>> getAllEmployees() async {
    final snapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'employee')
        .get();
    return snapshot.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
  }

  // === GESTION DES SERVICES ===
  
  // Créer un service
  Future<void> createService(ServiceModel service) async {
    await _firestore.collection('services').doc(service.id).set(service.toMap());
  }

  // Obtenir tous les services
  Future<List<ServiceModel>> getAllServices() async {
    final snapshot = await _firestore.collection('services').get();
    return snapshot.docs.map((doc) => ServiceModel.fromMap(doc.data(), doc.id)).toList();
  }

  // Obtenir un service par ID
  Future<ServiceModel?> getService(String serviceId) async {
    final doc = await _firestore.collection('services').doc(serviceId).get();
    if (doc.exists) {
      return ServiceModel.fromMap(doc.data()!, doc.id);
    }
    return null;
  }

  // Mettre à jour un service
  Future<void> updateService(ServiceModel service) async {
    await _firestore.collection('services').doc(service.id).update(service.toMap());
  }

  // Supprimer un service
  Future<void> deleteService(String serviceId) async {
    await _firestore.collection('services').doc(serviceId).delete();
  }

  // === GESTION DES RENDEZ-VOUS ===
  
  // Créer un rendez-vous
  Future<void> createAppointment(AppointmentModel appointment) async {
    await _firestore.collection('appointments').add(appointment.toMap());
  }

  // Obtenir tous les rendez-vous d'un utilisateur
  Future<List<AppointmentModel>> getAppointmentsForUser(String userId) async {
    final snapshot = await _firestore
        .collection('appointments')
        .where('userId', isEqualTo: userId)
        .get();
    return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
  }

  // Obtenir tous les rendez-vous
  Future<List<AppointmentModel>> getAllAppointments() async {
    final snapshot = await _firestore.collection('appointments').get();
    return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
  }

  // Mettre à jour un rendez-vous
  Future<void> updateAppointment(AppointmentModel appointment) async {
    await _firestore.collection('appointments').doc(appointment.id).update(appointment.toMap());
  }

  // Supprimer un rendez-vous
  Future<void> deleteAppointment(String appointmentId) async {
    await _firestore.collection('appointments').doc(appointmentId).delete();
  }
} 