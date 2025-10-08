import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../models/service_model.dart';
import '../models/appointment_model.dart';
import 'cache_service.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CacheService _cacheService = CacheService();
  bool _migrationChecked = false;

  // === GESTION DES UTILISATEURS ===
  
  // Créer un utilisateur
  Future<void> createUser(UserModel user) async {
    try {
      await _firestore.collection('users').doc(user.id).set(user.toMap());
      // Invalider le cache des utilisateurs
      _cacheService.invalidateCachePattern('user_');
    } catch (e) {
      rethrow;
    }
  }

  // Obtenir un utilisateur par ID
  Future<UserModel?> getUser(String userId) async {
    try {
      // Vérifier le cache d'abord
      final cacheKey = 'user_$userId';
      final cachedUser = _cacheService.getFromCache<UserModel>(cacheKey);
      if (cachedUser != null) {
        print(' Utilisateur récupéré depuis le cache: $userId');
        return cachedUser;
      }

      print(' Tentative de récupération de l\'utilisateur: $userId');
      
      final doc = await _firestore.collection('users').doc(userId).get();
      
      if (doc.exists) {
        print(' Document utilisateur trouvé');
        final userData = doc.data()!;
        print(' Données utilisateur: role=${userData['role']}, email=${userData['email']}, companyId=${userData['companyId']}');
        
        try {
          final userModel = UserModel.fromMap(userData, doc.id);
          print(' Modèle utilisateur créé avec succès');
          
          // Mettre en cache
          _cacheService.setCache(cacheKey, userModel);
          
          return userModel;
        } catch (parseError) {
          print(' Erreur lors de la création du modèle: $parseError');
          print(' Données problématiques: $userData');
          rethrow;
        }
      } else {
        print(' Document utilisateur non trouvé pour l\'ID: $userId');
        return null;
      }
    } catch (e) {
      print(' Erreur lors de la récupération de l\'utilisateur: $e');
      rethrow;
    }
  }

  // Mettre à jour un utilisateur
  Future<void> updateUser(UserModel user) async {
    await _firestore.collection('users').doc(user.id).update(user.toMap());
    // Invalider le cache de cet utilisateur spécifique
    _cacheService.invalidateCache('user_${user.id}');
  }

  // Supprimer un utilisateur
  Future<void> deleteUser(String userId) async {
    await _firestore.collection('users').doc(userId).delete();
  }

  // Supprimer un employé d'une entreprise (et optionnellement du global)
  Future<void> deleteEmployeeFromCompany({
    required String companyId,
    required String employeeId,
    bool alsoDeleteGlobalUser = true,
  }) async {
    try {
      // 1. Supprimer l'utilisateur de la collection de l'entreprise
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .delete();

      // 2. Optionnel: supprimer aussi du global
      if (alsoDeleteGlobalUser) {
        final globalDoc = await _firestore.collection('users').doc(employeeId).get();
        if (globalDoc.exists) {
          await _firestore.collection('users').doc(employeeId).delete();
        }
      }

      // Invalider les caches potentiels
      _cacheService.invalidateCache('user_$employeeId');
      _cacheService.invalidateCachePattern('all_users');
    } catch (e) {
      throw Exception("Erreur lors de la suppression de l'employé: $e");
    }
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
  // Obtenir les employés d'une PME spécifique
  Future<List<UserModel>> getEmployeesByCompany(String companyId) async {
    final snapshot = await _firestore
        .collection('users')
        .where('role', isEqualTo: 'employee')
        .where('companyId', isEqualTo: companyId)
        .get();
    return snapshot.docs.map((doc) => UserModel.fromMap(doc.data(), doc.id)).toList();
  }


  // === GESTION DES SERVICES ===
  
  // Créer un service avec migration automatique
  Future<void> createService(ServiceModel service) async {
    try {
      // 1. Vérifier et migrer les services existants si nécessaire
      await _checkAndMigrateServices();
      
      // 2. Sauvegarder le nouveau service dans la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(service.companyId)
          .collection('services')
          .doc(service.id)
          .set(service.toMap());
          
      // 3. Maintenir la compatibilité en sauvegardant aussi dans l'ancienne collection
      // (pour éviter les erreurs pendant la transition)
      await _firestore.collection('services').doc(service.id).set(service.toMap());
      
    } catch (e) {
      throw Exception('Erreur lors de la création du service: $e');
    }
  }

  // Obtenir tous les services (avec migration automatique)
  Future<List<ServiceModel>> getAllServices() async {
    try {
      // Vérifier le cache d'abord
      const cacheKey = 'all_services';
      final cachedServices = _cacheService.getFromCache<List<ServiceModel>>(cacheKey);
      if (cachedServices != null) {
        print(' Services récupérés depuis le cache');
        return cachedServices;
      }

      // 1. Vérifier et migrer les services existants si nécessaire
      await _checkAndMigrateServices();
      
      // 2. Récupérer depuis la nouvelle structure avec requêtes parallèles
      final companiesSnapshot = await _firestore.collection('companies').get();
      
      // Exécuter toutes les requêtes de services en parallèle
      final List<Future<QuerySnapshot>> serviceQueries = companiesSnapshot.docs.map((companyDoc) {
        return _firestore
            .collection('companies')
            .doc(companyDoc.id)
            .collection('services')
            .get();
      }).toList();
      
      // Attendre toutes les requêtes en parallèle
      final List<QuerySnapshot> serviceSnapshots = await Future.wait(serviceQueries);
      
      // Combiner tous les résultats
      final List<ServiceModel> allServices = [];
      for (var snapshot in serviceSnapshots) {
        allServices.addAll(
          snapshot.docs.map((doc) => ServiceModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
        );
      }
      
      // Mettre en cache
      _cacheService.setCache(cacheKey, allServices);
      
      return allServices;
      
    } catch (e) {
      // Fallback vers l'ancienne collection si erreur
      final snapshot = await _firestore.collection('services').get();
      return snapshot.docs.map((doc) => ServiceModel.fromMap(doc.data(), doc.id)).toList();
    }
  }

  // Obtenir les services d'une PME spécifique
  Future<List<ServiceModel>> getServicesByCompany(String companyId) async {
    try {
      // 1. Vérifier et migrer les services existants si nécessaire
      await _checkAndMigrateServices();
      
      // 2. Récupérer depuis la nouvelle structure
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('services')
          .get();
      return snapshot.docs.map((doc) => ServiceModel.fromMap(doc.data(), doc.id)).toList();
      
    } catch (e) {
      // Fallback vers l'ancienne collection avec filtre par companyId
      final snapshot = await _firestore
          .collection('services')
          .where('companyId', isEqualTo: companyId)
          .get();
      return snapshot.docs.map((doc) => ServiceModel.fromMap(doc.data(), doc.id)).toList();
    }
  }

  // Obtenir un service par ID
  Future<ServiceModel?> getService(String serviceId) async {
    try {
      // 1. Vérifier et migrer les services existants si nécessaire
      await _checkAndMigrateServices();
      
      // 2. Rechercher dans la nouvelle structure
      final companiesSnapshot = await _firestore.collection('companies').get();
      
      for (var companyDoc in companiesSnapshot.docs) {
        final serviceDoc = await _firestore
            .collection('companies')
            .doc(companyDoc.id)
            .collection('services')
            .doc(serviceId)
            .get();
        
        if (serviceDoc.exists) {
          return ServiceModel.fromMap(serviceDoc.data()!, serviceId);
        }
      }
      // 3. Fallback vers l'ancienne collection
      final doc = await _firestore.collection('services').doc(serviceId).get();
      if (doc.exists) {
        return ServiceModel.fromMap(doc.data()!, serviceId);
      }
      
      return null;
      
    } catch (e) {
      // Fallback vers l'ancienne collection
      final doc = await _firestore.collection('services').doc(serviceId).get();
      if (doc.exists) {
        return ServiceModel.fromMap(doc.data()!, serviceId);
      }
      return null;
    }
  }

  // Mettre à jour un service
  Future<void> updateService(ServiceModel service) async {
    try {
      // 1. Mettre à jour dans la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(service.companyId)
          .collection('services')
          .doc(service.id)
          .update(service.toMap());
          
      // 2. Maintenir la compatibilité en mettant à jour aussi l'ancienne collection
      await _firestore.collection('services').doc(service.id).update(service.toMap());
      
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour du service: $e');
    }
  }
  // Supprimer un service
  Future<void> deleteService(String serviceId, String companyId) async {
    try {
      // 1. Supprimer de la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('services')
          .doc(serviceId)
          .delete();
          
      // 2. Maintenir la compatibilité en supprimant aussi de l'ancienne collection
      await _firestore.collection('services').doc(serviceId).delete();
      
    } catch (e) {
      throw Exception('Erreur lors de la suppression du service: $e');
    }
  }
  // Vérifier et migrer automatiquement les services existants
  Future<void> _checkAndMigrateServices() async {
    if (_migrationChecked) return; // Éviter les migrations multiples
    
    try {
      _migrationChecked = true;
      // 1. Vérifier s'il y a des services dans l'ancienne collection
      final oldServicesSnapshot = await _firestore.collection('services').get();
      
      if (oldServicesSnapshot.size == 0) {
        return; // Aucun service à migrer
      }
      
      print(' Migration automatique de ${oldServicesSnapshot.size} services...');
      
      int migratedCount = 0;
      int errorCount = 0;
      
      // 2. Migrer chaque service vers la nouvelle structure
      for (var doc in oldServicesSnapshot.docs) {
        try {
          final serviceData = doc.data();
          final companyId = serviceData['companyId'];
          
          if (companyId == null || companyId.toString().isEmpty) {
            print(' Service ${serviceData['nom']} sans companyId - ignoré');
            continue;
          }
          // 3. Vérifier que la PME existe
          final companyDoc = await _firestore
              .collection('companies')
              .doc(companyId)
              .get();
          
          if (!companyDoc.exists) {
            print(' PME $companyId n\'existe pas pour le service ${serviceData['nom']} - ignoré');
            continue;
          }
          // 4. Créer le service dans la nouvelle structure
          await _firestore
              .collection('companies')
              .doc(companyId)
              .collection('services')
              .doc(doc.id)
              .set(serviceData);
          migratedCount++;
        } catch (e) {
          print(' Erreur lors de la migration du service ${doc.id}: $e');
          errorCount++;
        }
      }
      print(' Migration automatique terminée: $migratedCount services migrés, $errorCount erreurs');
      
    } catch (e) {
      print(' Erreur lors de la migration automatique: $e');
      // Ne pas bloquer l'opération principale
    }
  }

  // === GESTION DES RENDEZ-VOUS ===
  
  // Créer un rendez-vous
  Future<void> createAppointment(AppointmentModel appointment) async {
    try {
      // 1. Sauvegarder dans la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(appointment.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .set(appointment.toMap());
          
      // 2. Maintenir la compatibilité
      await _firestore.collection('appointments').doc(appointment.id).set(appointment.toMap());
      
    } catch (e) {
      throw Exception('Erreur lors de la création du rendez-vous: $e');
    }
  }

  // Obtenir tous les rendez-vous d'un utilisateur
  Future<List<AppointmentModel>> getAppointmentsForUser(String userId) async {
    try {
      // Essayer d'abord la nouvelle structure avec requêtes parallèles
      final companiesSnapshot = await _firestore.collection('companies').get();
      
      // Exécuter toutes les requêtes de rendez-vous en parallèle
      final List<Future<QuerySnapshot>> appointmentQueries = companiesSnapshot.docs.map((companyDoc) {
        return _firestore
            .collection('companies')
            .doc(companyDoc.id)
            .collection('appointments')
            .where('userId', isEqualTo: userId)
            .get();
      }).toList();
      
      // Attendre toutes les requêtes en parallèle
      final List<QuerySnapshot> appointmentSnapshots = await Future.wait(appointmentQueries);
      
      // Combiner tous les résultats
      final List<AppointmentModel> allAppointments = [];
      for (var snapshot in appointmentSnapshots) {
        allAppointments.addAll(
          snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
        );
      }
      
      if (allAppointments.isNotEmpty) {
        return allAppointments;
      }
      
      // Fallback vers l'ancienne collection
      final snapshot = await _firestore
          .collection('appointments')
          .where('userId', isEqualTo: userId)
          .get();
      return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
      
    } catch (e) {
      // Fallback vers l'ancienne collection
      final snapshot = await _firestore
          .collection('appointments')
          .where('userId', isEqualTo: userId)
          .get();
      return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
    }
  }

  // Obtenir tous les rendez-vous
  Future<List<AppointmentModel>> getAllAppointments() async {
    try {
      // Essayer d'abord la nouvelle structure avec requêtes parallèles
      final companiesSnapshot = await _firestore.collection('companies').get();
      
      // Exécuter toutes les requêtes de rendez-vous en parallèle
      final List<Future<QuerySnapshot>> appointmentQueries = companiesSnapshot.docs.map((companyDoc) {
        return _firestore
            .collection('companies')
            .doc(companyDoc.id)
            .collection('appointments')
            .get();
      }).toList();
      
      // Attendre toutes les requêtes en parallèle
      final List<QuerySnapshot> appointmentSnapshots = await Future.wait(appointmentQueries);
      
      // Combiner tous les résultats
      final List<AppointmentModel> allAppointments = [];
      for (var snapshot in appointmentSnapshots) {
        allAppointments.addAll(
          snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data() as Map<String, dynamic>, doc.id))
        );
      }
      
      if (allAppointments.isNotEmpty) {
        return allAppointments;
      }
      
      // Fallback vers l'ancienne collection
      final snapshot = await _firestore.collection('appointments').get();
      return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
      
    } catch (e) {
      // Fallback vers l'ancienne collection
      final snapshot = await _firestore.collection('appointments').get();
      return snapshot.docs.map((doc) => AppointmentModel.fromMap(doc.data(), doc.id)).toList();
    }
  }

  // Mettre à jour un rendez-vous
  Future<void> updateAppointment(AppointmentModel appointment) async {
    try {
      // 1. Mettre à jour dans la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(appointment.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .update(appointment.toMap());
          
      // 2. Maintenir la compatibilité
      await _firestore.collection('appointments').doc(appointment.id).update(appointment.toMap());
      
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour du rendez-vous: $e');
    }
  }

  // Supprimer un rendez-vous
  Future<void> deleteAppointment(String appointmentId, String companyId) async {
    try {
      // 1. Supprimer de la nouvelle structure
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .doc(appointmentId)
          .delete();
          
      // 2. Maintenir la compatibilité
      await _firestore.collection('appointments').doc(appointmentId).delete();
      
    } catch (e) {
      throw Exception('Erreur lors de la suppression du rendez-vous: $e');
    }
  }
} 