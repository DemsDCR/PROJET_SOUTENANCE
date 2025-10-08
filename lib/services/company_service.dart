import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/company_model.dart';
import '../models/user_model.dart';

class CompanyService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Créer une nouvelle entreprise
  Future<String> createCompany(CompanyModel company) async {
    try {
      DocumentReference docRef = await _firestore.collection('companies').add(company.toMap());
      return docRef.id;
    } catch (e) {
      throw Exception('Erreur lors de la création de l\'entreprise: $e');
    }
  }

  // Récupérer toutes les entreprises (pour super-admin)
  Stream<List<CompanyModel>> getAllCompanies() {
    return _firestore
          .collection('companies')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
          .map((doc) => CompanyModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Récupérer une entreprise par ID
  Future<CompanyModel?> getCompanyById(String companyId) async {
    try {
      DocumentSnapshot doc = await _firestore.collection('companies').doc(companyId).get();
      if (doc.exists) {
        return CompanyModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    } catch (e) {
      throw Exception('Erreur lors de la récupération de l\'entreprise: $e');
    }
  }

  // Mettre à jour une entreprise
  Future<void> updateCompany(String companyId, Map<String, dynamic> updates) async {
    try {
      await _firestore.collection('companies').doc(companyId).update(updates);
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour de l\'entreprise: $e');
    }
  }

  // Suspendre/Activer une entreprise
  Future<void> updateCompanyStatus(String companyId, String status) async {
    try {
      await _firestore.collection('companies').doc(companyId).update({
        'status': status,
        if (status == 'active') 'approvedAt': FieldValue.serverTimestamp(),
        if (status == 'active') 'approvedBy': _currentAdminId(),
        if (status == 'suspended') 'suspendedAt': FieldValue.serverTimestamp(),
        if (status == 'suspended') 'suspendedBy': _currentAdminId(),
      });
    } catch (e) {
      throw Exception('Erreur lors de la mise à jour du statut: $e');
    }
  }

  String? _currentAdminId() {
    try {
      return FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {
      return null;
    }
  }

  // Supprimer une entreprise
  Future<void> deleteCompany(String companyId) async {
    try {
      // Supprimer d'abord toutes les sous-collections
      await _deleteCompanySubcollections(companyId);
      // Puis supprimer le document principal
      await _firestore.collection('companies').doc(companyId).delete();
    } catch (e) {
      throw Exception('Erreur lors de la suppression de l\'entreprise: $e');
    }
  }

  // Supprimer toutes les sous-collections d'une entreprise
  Future<void> _deleteCompanySubcollections(String companyId) async {
    try {
      // Supprimer les utilisateurs
      QuerySnapshot usersSnapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .get();
      
      for (DocumentSnapshot doc in usersSnapshot.docs) {
        await doc.reference.delete();
      }

      // Supprimer les services
      QuerySnapshot servicesSnapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('services')
          .get();
      
      for (DocumentSnapshot doc in servicesSnapshot.docs) {
        await doc.reference.delete();
      }

      // Supprimer les rendez-vous
      QuerySnapshot appointmentsSnapshot = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
          .get();
      
      for (DocumentSnapshot doc in appointmentsSnapshot.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      throw Exception('Erreur lors de la suppression des sous-collections: $e');
    }
  }

  // Ajouter un utilisateur à une entreprise
  Future<void> addUserToCompany(String companyId, UserModel user) async {
    try {
      await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(user.id)
          .set(user.toMap());
    } catch (e) {
      throw Exception('Erreur lors de l\'ajout de l\'utilisateur à l\'entreprise: $e');
    }
  }

  // Récupérer les utilisateurs d'une entreprise
  Stream<List<UserModel>> getCompanyUsers(String companyId) {
    return _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => UserModel.fromMap(doc.data(), doc.id))
            .toList());
  }

  // Récupérer les services d'une entreprise
  Stream<List<dynamic>> getCompanyServices(String companyId) {
    return _firestore
          .collection('companies')
          .doc(companyId)
          .collection('services')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data())
            .toList());
  }

  // Récupérer les rendez-vous d'une entreprise
  Stream<List<dynamic>> getCompanyAppointments(String companyId) {
    return _firestore
          .collection('companies')
          .doc(companyId)
          .collection('appointments')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => doc.data())
            .toList());
  }

   // Récupérer toutes les entreprises pour tous les utilisateurs (sans connexion)
Stream<List<CompanyModel>> getAllCompaniesPublic() {
  return FirebaseFirestore.instance
      .collection('companies')
      .where('status', isEqualTo: 'active') // ✅ Ne récupère que les PME approuvées
      .snapshots()
      .map((snapshot) {
        return snapshot.docs
            .map((doc) => CompanyModel.fromFirestore(doc))
            .toList();
      });
}
}
