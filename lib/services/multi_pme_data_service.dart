import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/appointment_model.dart';
import '../models/service_model.dart';
import '../models/user_model.dart';

/// Service de gestion des données multi-PME
/// Centralise l'accès aux données filtrées par companyId
class MultiPmeDataService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  ///  Récupère les rendez-vous d'un employé depuis sa PME
  Future<List<AppointmentModel>> getEmployeeAppointments(String employeeId, String companyId) async {
    try {
      print(' Récupération des rendez-vous pour l\'employé $employeeId dans l\'entreprise $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .where('employeeId', isEqualTo: employeeId)
          .get();
      
      final appointments = snapshot.docs
          .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
          .toList();
      
      print(' ${appointments.length} rendez-vous récupérés depuis l\'entreprise $companyId');
      return appointments;
      
    } catch (e) {
      print(' Erreur lors de la récupération des rendez-vous: $e');
      
      // Fallback vers l'ancienne collection avec filtre par companyId
      try {
        final snapshot = await _firestore
            .collection('appointments')
            .where('employeeId', isEqualTo: employeeId)
            .where('companyId', isEqualTo: companyId)
            .get();
        
        final appointments = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
            .toList();
        
        print(' ${appointments.length} rendez-vous récupérés depuis l\'ancienne collection (fallback)');
        return appointments;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }

  ///  Récupère les services d'une PME
  Future<List<ServiceModel>> getCompanyServices(String companyId) async {
    try {
      print(' Récupération des services pour l\'entreprise: $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('services')
          .get();
      
      final services = snapshot.docs
          .map((doc) => ServiceModel.fromMap(doc.data(), doc.id))
          .toList();
      
      print(' ${services.length} services récupérés depuis l\'entreprise $companyId');
      return services;
      
    } catch (e) {
      print(' Erreur lors de la récupération des services: $e');
      
      // Fallback vers l'ancienne collection avec filtre par companyId
      try {
        final snapshot = await _firestore
            .collection('services')
            .where('companyId', isEqualTo: companyId)
            .get();
        
        final services = snapshot.docs
            .map((doc) => ServiceModel.fromMap(doc.data(), doc.id))
            .toList();
        
        print(' ${services.length} services récupérés depuis l\'ancienne collection (fallback)');
        return services;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }

  ///  Récupère le profil d'un utilisateur depuis sa PME
  Future<Map<String, dynamic>?> getCompanyUserProfile(String companyId, String userId) async {
    try {
      print(' Récupération du profil utilisateur $userId depuis l\'entreprise $companyId');
      
      final doc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(userId)
          .get();
      
      if (doc.exists) {
        print(' Profil utilisateur trouvé dans l\'entreprise $companyId');
        return doc.data();
      } else {
        print(' Profil utilisateur non trouvé dans l\'entreprise $companyId');
        return null;
      }
      
    } catch (e) {
      print(' Erreur lors de la récupération du profil utilisateur: $e');
      return null;
    }
  }

  ///  Récupère tous les employés d'une PME
  Future<List<UserModel>> getCompanyEmployees(String companyId) async {
    try {
      print(' Récupération des employés de l\'entreprise: $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .where('role', whereIn: ['employee', 'admin'])
          .get();
      
      final employees = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();
      
      print(' ${employees.length} employés récupérés depuis l\'entreprise $companyId');
      return employees;
      
    } catch (e) {
      print(' Erreur lors de la récupération des employés: $e');
      return [];
    }
  }

  ///  Récupère les rendez-vous d'un client depuis sa PME
  Future<List<AppointmentModel>> getClientAppointments(String clientId, String companyId) async {
    try {
      print(' Récupération des rendez-vous pour le client $clientId dans l\'entreprise $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .where('userId', isEqualTo: clientId)
          .orderBy('dateTime', descending: true)
          .get();
      
      final appointments = snapshot.docs
          .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
          .toList();
      
      print(' ${appointments.length} rendez-vous récupérés pour le client $clientId');
      return appointments;
      
    } catch (e) {
      print(' Erreur lors de la récupération des rendez-vous client: $e');
      
      // Fallback vers l'ancienne collection avec filtre par companyId
      try {
        final snapshot = await _firestore
            .collection('appointments')
            .where('userId', isEqualTo: clientId)
            .where('companyId', isEqualTo: companyId)
            .orderBy('dateTime', descending: true)
            .get();
        
        final appointments = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
            .toList();
        
        print(' ${appointments.length} rendez-vous récupérés depuis l\'ancienne collection (fallback)');
        return appointments;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }

  ///  Récupère les disponibilités d'un employé depuis sa PME
  Future<List<Map<String, dynamic>>> getEmployeeAvailabilities(String companyId, String employeeId) async {
    try {
      print(' Récupération des disponibilités de l\'employé $employeeId dans l\'entreprise $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .orderBy('dayOfWeek')
          .orderBy('startTime')
          .get();
      
      final availabilities = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${availabilities.length} disponibilités récupérées');
      return availabilities;
      
    } catch (e) {
      print(' Erreur lors de la récupération des disponibilités: $e');
      
      // Fallback vers l'ancienne collection
      try {
        final snapshot = await _firestore
            .collection('availabilities')
            .where('employeeId', isEqualTo: employeeId)
            .where('companyId', isEqualTo: companyId)
            .get();
        
        final availabilities = snapshot.docs
            .map((doc) => {
              'id': doc.id,
              ...doc.data(),
            })
            .toList();
        
        print(' ${availabilities.length} disponibilités récupérées depuis l\'ancienne collection (fallback)');
        return availabilities;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }

  ///  Récupère les disponibilités d'un employé par jour de la semaine
  Future<List<Map<String, dynamic>>> getEmployeeAvailabilitiesByDay(String companyId, String employeeId, String dayOfWeek) async {
    try {
      print(' Récupération des disponibilités de l\'employé $employeeId pour le $dayOfWeek');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .where('dayOfWeek', isEqualTo: dayOfWeek)
          .orderBy('startTime')
          .get();
      
      final availabilities = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${availabilities.length} disponibilités trouvées pour le $dayOfWeek');
      return availabilities;
      
    } catch (e) {
      print(' Erreur lors de la récupération des disponibilités par jour: $e');
      return [];
    }
  }

  ///  Récupère les disponibilités d'un employé par date spécifique
  Future<List<Map<String, dynamic>>> getEmployeeAvailabilitiesByDate(String companyId, String employeeId, DateTime date) async {
    try {
      final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      print(' Récupération des disponibilités de l\'employé $employeeId pour le $dateString');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .where('specificDate', isEqualTo: dateString)
          .orderBy('startTime')
          .get();
      
      final availabilities = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${availabilities.length} disponibilités trouvées pour le $dateString');
      return availabilities;
      
    } catch (e) {
      print(' Erreur lors de la récupération des disponibilités par date: $e');
      return [];
    }
  }

  ///  Récupère les disponibilités récurrentes d'un employé
  Future<List<Map<String, dynamic>>> getEmployeeRecurringAvailabilities(String companyId, String employeeId) async {
    try {
      print(' Récupération des disponibilités récurrentes de l\'employé $employeeId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .where('isRecurring', isEqualTo: true)
          .orderBy('dayOfWeek')
          .orderBy('startTime')
          .get();
      
      final availabilities = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${availabilities.length} disponibilités récurrentes trouvées');
      return availabilities;
      
    } catch (e) {
      print(' Erreur lors de la récupération des disponibilités récurrentes: $e');
      return [];
    }
  }

  /// ➕ Crée une nouvelle disponibilité pour un employé
  Future<String> createEmployeeAvailability(String companyId, String employeeId, Map<String, dynamic> availabilityData) async {
    try {
      print(' Création d\'une nouvelle disponibilité pour l\'employé $employeeId');
      
      // Ajouter les métadonnées
      final data = {
        ...availabilityData,
        'companyId': companyId,
        'employeeId': employeeId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      final docRef = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .add(data);
      
      print(' Disponibilité créée avec l\'ID: ${docRef.id}');
      
      // Maintenir la compatibilité avec l'ancienne collection
      try {
        await _firestore
            .collection('availabilities')
            .doc(docRef.id)
            .set(data);
        print(' Disponibilité également créée dans l\'ancienne collection pour compatibilité');
      } catch (e) {
        print(' Erreur lors de la création dans l\'ancienne collection: $e');
      }
      
      return docRef.id;
      
    } catch (e) {
      print(' Erreur lors de la création de la disponibilité: $e');
      rethrow;
    }
  }

  ///  Met à jour une disponibilité existante
  Future<void> updateEmployeeAvailability(String companyId, String employeeId, String availabilityId, Map<String, dynamic> updates) async {
    try {
      print(' Mise à jour de la disponibilité $availabilityId pour l\'employé $employeeId');
      
      final data = {
        ...updates,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .doc(availabilityId)
          .update(data);
      
      print(' Disponibilité mise à jour avec succès');
      
      // Maintenir la compatibilité avec l'ancienne collection
      try {
        await _firestore
            .collection('availabilities')
            .doc(availabilityId)
            .update(data);
        print(' Disponibilité également mise à jour dans l\'ancienne collection');
      } catch (e) {
        print(' Erreur lors de la mise à jour dans l\'ancienne collection: $e');
      }
      
    } catch (e) {
      print(' Erreur lors de la mise à jour de la disponibilité: $e');
      rethrow;
    }
  }

  ///  Supprime une disponibilité
  Future<void> deleteEmployeeAvailability(String companyId, String employeeId, String availabilityId) async {
    try {
      print(' Suppression de la disponibilité $availabilityId pour l\'employé $employeeId');
      
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .doc(availabilityId)
          .delete();
      
      print(' Disponibilité supprimée avec succès');
      
      // Maintenir la compatibilité avec l'ancienne collection
      try {
        await _firestore
            .collection('availabilities')
            .doc(availabilityId)
            .delete();
        print(' Disponibilité également supprimée de l\'ancienne collection');
      } catch (e) {
        print(' Erreur lors de la suppression de l\'ancienne collection: $e');
      }
      
    } catch (e) {
      print(' Erreur lors de la suppression de la disponibilité: $e');
      rethrow;
    }
  }

  ///  Vérifie les conflits de disponibilités
  Future<bool> hasAvailabilityConflict(String companyId, String employeeId, String dayOfWeek, String startTime, String endTime, {String? excludeAvailabilityId}) async {
    try {
      print(' Vérification des conflits de disponibilités pour $dayOfWeek de $startTime à $endTime');
      
      Query query = _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .where('dayOfWeek', isEqualTo: dayOfWeek);
      
      if (excludeAvailabilityId != null) {
        query = query.where(FieldPath.documentId, isNotEqualTo: excludeAvailabilityId);
      }
      
      final snapshot = await query.get();
      
      for (var doc in snapshot.docs) {
        final data = doc.data();
        if (data == null) continue;
        
        final dataMap = data as Map<String, dynamic>;
        final existingStart = dataMap['startTime'] as String?;
        final existingEnd = dataMap['endTime'] as String?;
        
        if (existingStart != null && existingEnd != null) {
          // Vérifier s'il y a un chevauchement
          if (_timeRangesOverlap(startTime, endTime, existingStart, existingEnd)) {
            print(' Conflit détecté avec la disponibilité existante: $existingStart - $existingEnd');
            return true;
          }
        }
      }
      
      print(' Aucun conflit détecté');
      return false;
      
    } catch (e) {
      print(' Erreur lors de la vérification des conflits: $e');
      return false;
    }
  }

  /// 🔧 Méthode utilitaire pour vérifier le chevauchement des plages horaires
  bool _timeRangesOverlap(String start1, String end1, String start2, String end2) {
    // Convertir les heures en minutes pour faciliter la comparaison
    int start1Minutes = _timeToMinutes(start1);
    int end1Minutes = _timeToMinutes(end1);
    int start2Minutes = _timeToMinutes(start2);
    int end2Minutes = _timeToMinutes(end2);
    
    // Vérifier s'il y a un chevauchement
    return start1Minutes < end2Minutes && start2Minutes < end1Minutes;
  }

  /// 🔧 Méthode utilitaire pour convertir une heure en minutes
  int _timeToMinutes(String time) {
    final parts = time.split(':');
    if (parts.length == 2) {
      final hour = int.parse(parts[0]);
      final minute = int.parse(parts[1]);
      return hour * 60 + minute;
    }
    return 0;
  }

  ///  Récupère les notifications d'un utilisateur
  Future<List<Map<String, dynamic>>> getUserNotifications(String userId, {String? companyId}) async {
    try {
      print(' Récupération des notifications pour l\'utilisateur $userId');
      
      Query query = _firestore.collection('notifications').where('userId', isEqualTo: userId);
      
      // Si un companyId est spécifié, filtrer par entreprise
      if (companyId != null && companyId.isNotEmpty) {
        query = query.where('companyId', isEqualTo: companyId);
      }
      
      final snapshot = await query.orderBy('createdAt', descending: true).get();
      
      final notifications = snapshot.docs
          .map((doc) {
            final data = doc.data();
            final notification = <String, dynamic>{'id': doc.id};
            if (data != null) {
              final dataMap = data as Map<String, dynamic>;
              dataMap.forEach((key, value) {
                notification[key] = value;
              });
            }
            return notification;
          })
          .toList();
      
      print(' ${notifications.length} notifications récupérées');
      return notifications;
      
    } catch (e) {
      print(' Erreur lors de la récupération des notifications: $e');
      return [];
    }
  }

  ///  Récupère les notifications d'un employé depuis sa PME
  Future<List<Map<String, dynamic>>> getEmployeeNotifications(String companyId, String employeeId) async {
    try {
      print(' Récupération des notifications de l\'employé $employeeId dans l\'entreprise $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('notifications')
          .where('userId', isEqualTo: employeeId)
          .orderBy('date', descending: true)
          .get();
      
      final notifications = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${notifications.length} notifications récupérées');
      return notifications;
      
    } catch (e) {
      print(' Erreur lors de la récupération des notifications: $e');
      
      // Fallback vers l'ancienne collection
      try {
        final snapshot = await _firestore
            .collection('notifications')
            .where('userId', isEqualTo: employeeId)
            .where('companyId', isEqualTo: companyId)
            .orderBy('date', descending: true)
            .get();
        
        final notifications = snapshot.docs
            .map((doc) => {
              'id': doc.id,
              ...doc.data(),
            })
            .toList();
        
        print(' ${notifications.length} notifications récupérées depuis l\'ancienne collection (fallback)');
        return notifications;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }



  ///  Récupère les informations d'une entreprise
  Future<Map<String, dynamic>?> getCompanyInfo(String companyId) async {
    try {
      print(' Récupération des informations de l\'entreprise: $companyId');
      
      final doc = await _firestore.collection('companies').doc(companyId).get();
      
      if (doc.exists) {
        final data = doc.data()!;
        print(' Informations de l\'entreprise récupérées');
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Entreprise sans nom',
          'description': data['description'] ?? '',
          'address': data['address'] ?? '',
          'phone': data['phone'] ?? '',
          'email': data['email'] ?? '',
          'businessHours': data['businessHours'] ?? {},
          'createdAt': data['createdAt'],
          'updatedAt': data['updatedAt'],
        };
      } else {
        print(' Entreprise non trouvée: $companyId');
        return null;
      }
      
    } catch (e) {
      print(' Erreur lors de la récupération des informations de l\'entreprise: $e');
      return null;
    }
  }

  ///  Récupère les horaires d'ouverture d'une entreprise
  Future<Map<String, dynamic>> getCompanyBusinessHours(String companyId) async {
    try {
      print(' Récupération des horaires d\'ouverture de l\'entreprise: $companyId');
      
      final companyInfo = await getCompanyInfo(companyId);
      
      if (companyInfo != null && companyInfo['businessHours'] != null) {
        print(' Horaires d\'ouverture récupérés');
        return companyInfo['businessHours'] as Map<String, dynamic>;
      } else {
        print(' Aucun horaire d\'ouverture configuré');
        return {};
      }
      
    } catch (e) {
      print(' Erreur lors de la récupération des horaires d\'ouverture: $e');
      return {};
    }
  }

  ///  Recherche un utilisateur dans toutes les entreprises
  Future<Map<String, dynamic>?> findUserInCompanies(String userId) async {
    try {
      print(' Recherche de l\'utilisateur $userId dans toutes les entreprises...');
      
      final companiesSnapshot = await _firestore.collection('companies').limit(50).get();
      
      for (var companyDoc in companiesSnapshot.docs) {
        try {
          final userDoc = await _firestore
              .collection('companies')
              .doc(companyDoc.id)
              .collection('users')
              .doc(userId)
              .get();
          
          if (userDoc.exists) {
            print(' Utilisateur trouvé dans l\'entreprise: ${companyDoc.id}');
            return {
              'companyId': companyDoc.id,
              'companyName': companyDoc.data()['name'] ?? 'Entreprise inconnue',
              'profile': userDoc.data()!,
            };
          }
        } catch (e) {
          print(' Erreur lors de la vérification de ${companyDoc.id}: $e');
          continue;
        }
      }
      
      print(' Utilisateur non trouvé dans aucune entreprise');
      return null;
      
    } catch (e) {
      print(' Erreur lors de la recherche dans les entreprises: $e');
      return null;
    }
  }

  ///  Vérifie si un utilisateur est associé à une entreprise
  Future<bool> isUserAssociatedWithCompany(String userId, String companyId) async {
    try {
      final doc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(userId)
          .get();
      
      return doc.exists;
    } catch (e) {
      print(' Erreur lors de la vérification de l\'association: $e');
      return false;
    }
  }

  ///  Met à jour le companyId d'un utilisateur dans la collection globale
  Future<void> updateGlobalUserCompanyId(String userId, String companyId) async {
    try {
      print(' Mise à jour du companyId global pour l\'utilisateur $userId: $companyId');
      
      await _firestore.collection('users').doc(userId).update({
        'companyId': companyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      print(' CompanyId global mis à jour avec succès');
      
    } catch (e) {
      print(' Erreur lors de la mise à jour du companyId global: $e');
      rethrow;
    }
  }

  ///  Récupère les créneaux disponibles pour un employé à une date donnée
  Stream<List<Map<String, dynamic>>> getAvailableSlots(String companyId, String employeeId, DateTime date) {
    try {
      final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      print(' Récupération des créneaux disponibles pour l\'employé $employeeId le $dateString');
      
      return _firestore
          .collection('companies')
          .doc(companyId)
          .collection('availabilities')
          .where('employeeId', isEqualTo: employeeId)
          .where('date', isEqualTo: dateString)
          .where('isBooked', isEqualTo: false)
          .orderBy('startTime')
          .snapshots()
          .map((snapshot) {
            final slots = snapshot.docs
                .map((doc) => {
                  'id': doc.id,
                  ...doc.data(),
                })
                .toList();
            
            print(' ${slots.length} créneaux disponibles trouvés');
            return slots;
          })
          .handleError((error) {
            print(' Erreur lors de la récupération des créneaux: $error');
            return <Map<String, dynamic>>[];
          });
      
    } catch (e) {
      print(' Erreur lors de la création du stream: $e');
      return Stream.value(<Map<String, dynamic>>[]);
    }
  }

  ///  Récupère les créneaux disponibles pour un employé à une date donnée (version Future)
  Future<List<Map<String, dynamic>>> getAvailableSlotsFuture(String companyId, String employeeId, DateTime date) async {
    try {
      final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      print(' Récupération des créneaux disponibles pour l\'employé $employeeId le $dateString');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('availabilities')
          .where('employeeId', isEqualTo: employeeId)
          .where('date', isEqualTo: dateString)
          .where('isBooked', isEqualTo: false)
          .orderBy('startTime')
          .get();
      
      final slots = snapshot.docs
          .map((doc) => {
            'id': doc.id,
            ...doc.data(),
          })
          .toList();
      
      print(' ${slots.length} créneaux disponibles trouvés');
      return slots;
      
    } catch (e) {
      print(' Erreur lors de la récupération des créneaux: $e');
      return <Map<String, dynamic>>[];
    }
  }

  ///  Récupère tous les rendez-vous d'une PME (pour les admins)
  Future<List<AppointmentModel>> getCompanyAppointments(String companyId) async {
    try {
      print(' Récupération de tous les rendez-vous de l\'entreprise $companyId');
      
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .orderBy('dateTime', descending: true)
          .get();
      
      final appointments = snapshot.docs
          .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
          .toList();
      
      print(' ${appointments.length} rendez-vous récupérés pour l\'entreprise $companyId');
      return appointments;
      
    } catch (e) {
      print(' Erreur lors de la récupération des rendez-vous de l\'entreprise: $e');
      
      // Fallback vers l'ancienne collection avec filtre par companyId
      try {
        final snapshot = await _firestore
            .collection('appointments')
            .where('companyId', isEqualTo: companyId)
            .orderBy('dateTime', descending: true)
            .get();
        
        final appointments = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
            .toList();
        
        print(' ${appointments.length} rendez-vous récupérés depuis l\'ancienne collection (fallback)');
        return appointments;
        
      } catch (fallbackError) {
        print(' Erreur lors du fallback: $fallbackError');
        return [];
      }
    }
  }
}
