import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/availability_model.dart';
import '../models/appointment_model.dart';
import 'notification_service.dart';

/// Service pour gérer les disponibilités et les rendez-vous
/// Implémente l'architecture multi-PME avec isolation par companyId
class AvailabilityService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Récupérer les créneaux disponibles d'un employé pour une date donnée
  Future<Map<String, dynamic>> getAvailableSlots(String companyId, String employeeId, DateTime date) async {
    try {
      // Normaliser la date pour la comparaison (sans heures/minutes/secondes)
      final normalizedDate = DateTime(date.year, date.month, date.day);
      final dateString = '${normalizedDate.year}-${normalizedDate.month.toString().padLeft(2, '0')}-${normalizedDate.day.toString().padLeft(2, '0')}';
      
      print(' Recherche des créneaux pour $dateString dans l\'entreprise $companyId');
      
      // Utiliser la structure companies/{companyId}/users/{employeeId}/availabilities
      final snapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .where('date', isEqualTo: dateString)
          .get();

      if (snapshot.docs.isEmpty) {
        print(' Aucune disponibilité trouvée pour le $dateString');
        return {'slots': [], 'availabilities': []};
      }

      print(' ${snapshot.docs.length} disponibilités trouvées');

      // Traiter les disponibilités trouvées
      final allTimeSlots = <String>[];
      final availabilityData = <Map<String, dynamic>>[];
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final startTime = data['startTime'] as String?;
        final endTime = data['endTime'] as String?;
        final timeSlots = data['timeSlots'] as List<dynamic>?;
        
        if (startTime != null && endTime != null) {
          List<String> slots;
          
          // Si timeSlots existe, l'utiliser, sinon le générer
          if (timeSlots != null && timeSlots.isNotEmpty) {
            slots = timeSlots.map((slot) => slot.toString()).toList();
            print(' Créneaux existants trouvés: $slots');
          } else {
            // Générer les créneaux entre startTime et endTime
            slots = _generateTimeSlotsBetween(startTime, endTime);
            print(' Génération de ${slots.length} créneaux: $slots');
            
            // Mettre à jour la disponibilité avec les créneaux générés
            try {
              await _firestore
                  .collection('companies')
                  .doc(companyId)
                  .collection('users')
                  .doc(employeeId)
                  .collection('availabilities')
                  .doc(doc.id)
                  .update({
                'timeSlots': slots,
                'updatedAt': Timestamp.now(),
              });
              print(' Disponibilité mise à jour avec les créneaux générés');
            } catch (updateError) {
              print(' Erreur lors de la mise à jour: $updateError');
            }
          }
          
          allTimeSlots.addAll(slots);
          
          availabilityData.add({
            'id': doc.id,
            'timeSlots': slots,
            'startTime': startTime,
            'endTime': endTime,
            'availabilityId': doc.id, // Ajouter l'ID de disponibilité
          });
        }
      }

      // Éviter les doublons et trier
      final uniqueSlots = allTimeSlots.toSet().toList()..sort();
      
      print(' Total des créneaux uniques: ${uniqueSlots.length}');
      
      return {
        'slots': uniqueSlots,
        'availabilities': availabilityData,
        'availabilityId': availabilityData.isNotEmpty ? availabilityData.first['id'] : null,
      };
    } catch (e) {
      print(' Erreur lors de la récupération des créneaux disponibles: $e');
      return {'slots': [], 'availabilities': []};
    }
  }

  /// Générer des créneaux horaires entre deux heures
  List<String> _generateTimeSlotsBetween(String startTime, String endTime) {
    final slots = <String>[];
    final start = _parseTime(startTime);
    final end = _parseTime(endTime);
    
    var current = start;
    while (current.isBefore(end)) {
      slots.add(_formatTime(current));
      current = current.add(const Duration(minutes: 60)); // Créneaux d'1 heure
    }
    
    // Éviter les doublons et trier
    final uniqueSlots = slots.toSet().toList()..sort();
    return uniqueSlots;
  }

  /// Créer une nouvelle disponibilité pour un employé
  Future<String> createAvailability(String companyId, String employeeId, Map<String, dynamic> availabilityData) async {
    try {
      print('Création d\'une nouvelle disponibilité pour l\'employé $employeeId');
      
      // Normaliser la date
      DateTime date;
      if (availabilityData['date'] is DateTime) {
        date = availabilityData['date'] as DateTime;
      } else if (availabilityData['date'] is String) {
        final dateParts = (availabilityData['date'] as String).split('-');
        date = DateTime(
          int.parse(dateParts[0]),
          int.parse(dateParts[1]),
          int.parse(dateParts[2]),
        );
      } else {
        date = DateTime.now();
      }
      
      final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      
      // Préparer les données
      final data = {
        'employeeId': employeeId,
        'companyId': companyId,
        'date': dateString,
        'startTime': availabilityData['startTime'] ?? '09:00',
        'endTime': availabilityData['endTime'] ?? '17:00',
        'timeSlots': availabilityData['timeSlots'] ?? [],
        'dayOfWeek': availabilityData['dayOfWeek'] ?? _getDayOfWeek(date),
        'isAvailable': availabilityData['isAvailable'] ?? true,
        'createdAt': Timestamp.now(),
        'updatedAt': Timestamp.now(),
      };
      
      // Générer les créneaux si non fournis
      if (data['timeSlots'].isEmpty) {
        data['timeSlots'] = _generateTimeSlotsBetween(
          data['startTime'] as String,
          data['endTime'] as String,
        );
      }
      
      print(' Création de la disponibilité pour le $dateString');
      print(' Créneaux: ${data['timeSlots']}');
      
      // Créer dans la structure multi-PME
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
        print(' Disponibilité également créée dans l\'ancienne collection');
      } catch (e) {
        print(' Erreur lors de la création dans l\'ancienne collection: $e');
      }
      
      return docRef.id;
      
    } catch (e) {
      print(' Erreur lors de la création de la disponibilité: $e');
      rethrow;
    }
  }

  /// Mettre à jour une disponibilité existante
  Future<void> updateAvailability({
    required String companyId,
    required String availabilityId,
    required List<String> timeSlots,
  }) async {
    try {
      // Récupérer d'abord la disponibilité pour obtenir l'employeeId
      final availabilityDoc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('availabilities')
          .doc(availabilityId)
          .get();
      
      if (availabilityDoc.exists) {
        // Ancienne structure - mettre à jour directement
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('availabilities')
          .doc(availabilityId)
          .update({
        'timeSlots': timeSlots,
        'updatedAt': Timestamp.now(),
      });
      } else {
        // Nouvelle structure - chercher dans users/{employeeId}/availabilities
        // Cette méthode nécessite l'employeeId, on va la modifier pour accepter plus de paramètres
        print(' Mise à jour de disponibilité: structure non supportée. Utilisez updateAvailabilityWithEmployeeId.');
      }
    } catch (e) {
      print('Erreur lors de la mise à jour de la disponibilité: $e');
      rethrow;
    }
  }

  /// Mettre à jour une disponibilité existante (nouvelle structure)
  Future<void> updateAvailabilityWithEmployeeId({
    required String companyId,
    required String employeeId,
    required String availabilityId,
    List<String>? timeSlots,
    String? startTime,
    String? endTime,
    bool? isAvailable,
  }) async {
    try {
      print(' Mise à jour de la disponibilité $availabilityId');
      
      final updates = <String, dynamic>{
        'updatedAt': Timestamp.now(),
      };
      
      if (timeSlots != null) updates['timeSlots'] = timeSlots;
      if (startTime != null) updates['startTime'] = startTime;
      if (endTime != null) updates['endTime'] = endTime;
      if (isAvailable != null) updates['isAvailable'] = isAvailable;
      
      // Mettre à jour dans la structure multi-PME
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .doc(availabilityId)
          .update(updates);
      
      print(' Disponibilité mise à jour dans la structure multi-PME');
      
      // Maintenir la compatibilité avec l'ancienne collection
      try {
        await _firestore
            .collection('availabilities')
            .doc(availabilityId)
            .update(updates);
        print(' Disponibilité également mise à jour dans l\'ancienne collection');
      } catch (e) {
        print(' Erreur lors de la mise à jour dans l\'ancienne collection: $e');
      }
      
    } catch (e) {
      print(' Erreur lors de la mise à jour de la disponibilité: $e');
      rethrow;
    }
  }

  /// Supprimer une disponibilité
  Future<void> deleteAvailability({
    required String companyId,
    required String availabilityId,
  }) async {
    try {
      print(' Suppression de la disponibilité $availabilityId');
      
      // Supprimer de la nouvelle structure multi-PME
      // Note: Cette méthode nécessite l'employeeId pour la nouvelle structure
      // Utilisez deleteAvailabilityWithEmployeeId pour la nouvelle structure
      print(' Utilisez deleteAvailabilityWithEmployeeId pour la nouvelle structure multi-PME');
      
      // Supprimer de l'ancienne collection pour la compatibilité
      await _firestore
          .collection('availabilities')
          .doc(availabilityId)
          .delete();
          
      print(' Disponibilité supprimée de l\'ancienne collection');
    } catch (e) {
      print(' Erreur lors de la suppression de la disponibilité: $e');
      rethrow;
    }
  }

  /// Supprimer une disponibilité de la nouvelle structure multi-PME
  Future<void> deleteAvailabilityWithEmployeeId({
    required String companyId,
    required String employeeId,
    required String availabilityId,
  }) async {
    try {
      print(' Suppression de la disponibilité $availabilityId de l\'employé $employeeId');
      
      // Supprimer de la nouvelle structure multi-PME
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(employeeId)
          .collection('availabilities')
          .doc(availabilityId)
          .delete();
      
      print(' Disponibilité supprimée de la structure multi-PME');
      
      // Supprimer également de l'ancienne collection pour la compatibilité
      try {
        await _firestore
            .collection('availabilities')
            .doc(availabilityId)
            .delete();
        print(' Disponibilité également supprimée de l\'ancienne collection');
      } catch (e) {
        print(' Erreur lors de la suppression dans l\'ancienne collection: $e');
      }
      
    } catch (e) {
      print(' Erreur lors de la suppression de la disponibilité: $e');
      rethrow;
    }
  }

  /// Réserver un rendez-vous et mettre à jour les disponibilités
  Future<void> bookAppointment({
    required String companyId,
    required String clientId,
    required String employeeId,
    required String serviceId,
    required String availabilityId,
    required String timeSlot,
    required DateTime dateTime,
    String? notes,
  }) async {
    try {
      print(' Réservation du rendez-vous pour le créneau $timeSlot');
      final companyRef = _firestore.collection('companies').doc(companyId);

      // Générer un ID unique pour le rendez-vous
      final appointmentId = _firestore.collection('appointments').doc().id;

      // Créer le rendez-vous avec un ID fixe
      await companyRef.collection('appointments').doc(appointmentId).set({
        'id': appointmentId,
        'clientId': clientId,
        'employeeId': employeeId,
        'serviceId': serviceId,
        'companyId': companyId,
        'availabilityId': availabilityId,
        'timeSlot': timeSlot,
        'dateTime': Timestamp.fromDate(dateTime),
        'statut': 'confirmé',
        'notes': notes,
        'createdAt': Timestamp.now(),
      });

      print(' Rendez-vous créé avec ID: $appointmentId');

      // Créer les notifications pour l'employé
      try {
        print('📱 Création des notifications pour l\'employé...');
        
        // Récupérer les infos utilisateur et employé
        final userDoc = await _firestore.collection('users').doc(clientId).get();
        final employeeDoc = await _firestore.collection('users').doc(employeeId).get();
        final serviceDoc = await _firestore.collection('services').doc(serviceId).get();
        
        final userName = userDoc.data()?['nom'] ?? 'Client';
        final employeeName = employeeDoc.data()?['nom'] ?? 'Employé';
        final serviceName = serviceDoc.data()?['nom'] ?? 'Service';
        
        // Formater la date pour un affichage plus lisible
        final dateFormat = DateFormat('dd/MM/yyyy à HH:mm');
        final dateStr = dateFormat.format(dateTime);
        
        // Utiliser le service de notification unifié
        final notificationService = NotificationService();
        
        // Notification pour l'employé
        print('📱 Notification employé: $employeeId');
        await notificationService.createAppointmentNotification(
          userId: employeeId,
          title: '🆕 Nouveau rendez-vous confirmé',
          body: 'Vous avez un nouveau rendez-vous confirmé de $userName pour $serviceName le $dateStr',
          companyId: companyId,
          serviceName: serviceName,
          clientId: clientId,
          appointmentDate: dateStr,
        );
        
        print('✅ Notification employé créée avec succès');
        
      } catch (e) {
        print('❌ Erreur lors de la création des notifications: $e');
        // Ne pas faire échouer la réservation pour une erreur de notification
      }

      // Supprimer le créneau réservé des disponibilités (nouvelle structure)
      await _firestore.runTransaction((transaction) async {
        final availabilityRef = companyRef
            .collection('users')
            .doc(employeeId)
            .collection('availabilities')
            .doc(availabilityId);
            
        final snapshot = await transaction.get(availabilityRef);
        
        if (!snapshot.exists) {
          print(' Disponibilité non trouvée, tentative avec l\'ancienne structure');
          // Fallback vers l'ancienne structure
          final oldAvailabilityRef = companyRef.collection('availabilities').doc(availabilityId);
          final oldSnapshot = await transaction.get(oldAvailabilityRef);
          
          if (!oldSnapshot.exists) {
            print(' Disponibilité non trouvée dans aucune structure');
            return;
          }
          
          final data = oldSnapshot.data() as Map<String, dynamic>;
          List<String> slots = List<String>.from(data['timeSlots'] ?? []);
          slots.remove(timeSlot);

          transaction.update(oldAvailabilityRef, {
            'timeSlots': slots,
            'updatedAt': Timestamp.now(),
          });
          print(' Créneau supprimé de l\'ancienne structure');
        } else {
        final data = snapshot.data() as Map<String, dynamic>;
        List<String> slots = List<String>.from(data['timeSlots'] ?? []);
        slots.remove(timeSlot);

        transaction.update(availabilityRef, {
          'timeSlots': slots,
          'updatedAt': Timestamp.now(),
        });
          print(' Créneau supprimé de la nouvelle structure multi-PME');
        }
      });
      
      print(' Réservation terminée avec succès');
    } catch (e) {
      print(' Erreur lors de la réservation du rendez-vous: $e');
      rethrow;
    }
  }

  /// Annuler un rendez-vous et remettre le créneau dans les disponibilités
  Future<void> cancelAppointment({
    required String companyId,
    required String appointmentId,
    required String availabilityId,
    required String timeSlot,
    required String employeeId, // Ajout de l'employeeId requis
  }) async {
    try {
      print(' Annulation du rendez-vous $appointmentId');
      final companyRef = _firestore.collection('companies').doc(companyId);

      // Mettre à jour le statut du rendez-vous
      await companyRef.collection('appointments').doc(appointmentId).update({
        'statut': 'annulé',
        'updatedAt': Timestamp.now(),
      });

      print(' Statut du rendez-vous mis à jour');

      // Remettre le créneau dans les disponibilités (nouvelle structure)
      await _firestore.runTransaction((transaction) async {
        final availabilityRef = companyRef
            .collection('users')
            .doc(employeeId)
            .collection('availabilities')
            .doc(availabilityId);
            
        final snapshot = await transaction.get(availabilityRef);
        
        if (!snapshot.exists) {
          print(' Disponibilité non trouvée, tentative avec l\'ancienne structure');
          // Fallback vers l'ancienne structure
          final oldAvailabilityRef = companyRef.collection('availabilities').doc(availabilityId);
          final oldSnapshot = await transaction.get(oldAvailabilityRef);
          
          if (!oldSnapshot.exists) {
            print(' Disponibilité non trouvée dans aucune structure');
            return;
          }
          
          final data = oldSnapshot.data() as Map<String, dynamic>;
          List<String> slots = List<String>.from(data['timeSlots'] ?? []);
          
          if (!slots.contains(timeSlot)) {
            slots.add(timeSlot);
            slots.sort(); // Trier les créneaux
          }

          transaction.update(oldAvailabilityRef, {
            'timeSlots': slots,
            'updatedAt': Timestamp.now(),
          });
          print(' Créneau remis dans l\'ancienne structure');
        } else {
        final data = snapshot.data() as Map<String, dynamic>;
        List<String> slots = List<String>.from(data['timeSlots'] ?? []);
        
        if (!slots.contains(timeSlot)) {
          slots.add(timeSlot);
          slots.sort(); // Trier les créneaux
        }

        transaction.update(availabilityRef, {
          'timeSlots': slots,
          'updatedAt': Timestamp.now(),
        });
          print(' Créneau remis dans la nouvelle structure multi-PME');
        }
      });
      
      print(' Annulation terminée avec succès');
    } catch (e) {
      print(' Erreur lors de l\'annulation du rendez-vous: $e');
      rethrow;
    }
  }

  /// Récupérer tous les rendez-vous d'une PME
  Stream<QuerySnapshot> getCompanyAppointments(String companyId) {
    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('appointments')
        .snapshots();
  }

  /// Récupérer les rendez-vous d'un employé spécifique
  Stream<QuerySnapshot> getEmployeeAppointments(String companyId, String employeeId) {
    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('appointments')
        .where('employeeId', isEqualTo: employeeId)
        .snapshots();
  }

  /// Récupérer les rendez-vous d'un client spécifique
  Stream<QuerySnapshot> getClientAppointments(String companyId, String clientId) {
    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('appointments')
        .where('clientId', isEqualTo: clientId)
        .snapshots();
  }

  /// Récupérer toutes les disponibilités d'une PME
  /// Note: Cette méthode utilise l'ancienne structure pour la compatibilité
  /// Pour la nouvelle structure multi-PME, utilisez getEmployeeAvailabilities
  Stream<QuerySnapshot> getCompanyAvailabilities(String companyId) {
    print(' getCompanyAvailabilities utilise l\'ancienne structure. Utilisez getEmployeeAvailabilities pour la nouvelle structure multi-PME');
    
    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('availabilities')
        .snapshots();
  }

  /// Récupérer les disponibilités d'un employé spécifique
  Stream<QuerySnapshot> getEmployeeAvailabilities(String companyId, String employeeId) {
    print(' Récupération des disponibilités de l\'employé $employeeId');
    
    return _firestore
        .collection('companies')
        .doc(companyId)
        .collection('users')
        .doc(employeeId)
        .collection('availabilities')
        .orderBy('date')
        .snapshots();
  }

  /// Générer des créneaux horaires par défaut pour une journée
  List<String> generateDefaultTimeSlots({
    String startTime = '08:00',
    String endTime = '18:00',
    int intervalMinutes = 60,
  }) {
    final slots = <String>[];
    final start = _parseTime(startTime);
    final end = _parseTime(endTime);
    
    var current = start;
    while (current.isBefore(end)) {
      slots.add(_formatTime(current));
      current = current.add(Duration(minutes: intervalMinutes));
    }
    
    return slots;
  }

  /// Parser une heure au format "HH:MM"
  DateTime _parseTime(String time) {
    final parts = time.split(':');
    return DateTime(2024, 1, 1, int.parse(parts[0]), int.parse(parts[1]));
  }

  /// Formater une heure au format "HH:MM"
  String _formatTime(DateTime time) {
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  /// Vérifier si un créneau est disponible pour un employé à une date/heure donnée
  Future<bool> isSlotAvailable({
    required String companyId,
    required String employeeId,
    required DateTime date,
    required String timeSlot,
  }) async {
    try {
      final result = await getAvailableSlots(companyId, employeeId, date);
      final slots = result['slots'] as List<String>;
      return slots.contains(timeSlot);
    } catch (e) {
      print('Erreur lors de la vérification de disponibilité: $e');
      return false;
    }
  }

  /// Obtenir les statistiques des rendez-vous pour une PME
  Future<Map<String, int>> getAppointmentStats(String companyId) async {
    try {
      final appointmentsSnapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .get();

      int total = 0;
      int confirmed = 0;
      int cancelled = 0;
      int completed = 0;

      for (final doc in appointmentsSnapshot.docs) {
        final data = doc.data();
        total++;
        
        switch (data['statut']) {
          case 'confirmé':
            confirmed++;
            break;
          case 'annulé':
            cancelled++;
            break;
          case 'terminé':
            completed++;
            break;
        }
      }

      return {
        'total': total,
        'confirmed': confirmed,
        'cancelled': cancelled,
        'completed': completed,
      };
    } catch (e) {
      print('Erreur lors de la récupération des statistiques: $e');
      return {
        'total': 0,
        'confirmed': 0,
        'cancelled': 0,
        'completed': 0,
      };
    }
  }

  /// Méthode utilitaire pour obtenir le jour de la semaine
  String _getDayOfWeek(DateTime date) {
    final days = ['monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday'];
    return days[date.weekday - 1];
  }
}
