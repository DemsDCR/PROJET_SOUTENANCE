import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  
  User? get currentUser => _auth.currentUser;

  // Stream pour écouter les changements d'authentification
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // // Connexion avec email et mot de passe
  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    return await _auth.signInWithEmailAndPassword(email: email, password: password);
  }
  

  // Inscription avec email et mot de passe
  Future<UserCredential> createUserWithEmailAndPassword(String email, String password) async {
    return await _auth.createUserWithEmailAndPassword(email: email, password: password);
  }


  // Déconnexion améliorée et robuste
  Future<void> signOut() async {
    try {
      // Vérifier si Firebase est initialisé et accessible
      if (_auth == null) {
        print('Erreur: Instance Firebase Auth non disponible');
        return;
      }

      // Vérifier si l'utilisateur est connecté avant de déconnecter
      if (_auth.currentUser != null) {
        // Déconnexion Firebase Auth avec gestion d'erreur
        try {
          await _auth.signOut();
          print('Déconnexion réussie');
        } catch (e) {
          print('Erreur lors de la déconnexion Firebase: $e');
          
          // Si c'est un problème d'instance, essayer de récupérer
          if (e.toString().contains('instance') || e.toString().contains('Firebase')) {
            try {
              // Recréer l'instance Firebase Auth
              final newAuth = FirebaseAuth.instance;
              if (newAuth.currentUser != null) {
                await newAuth.signOut();
                print('Déconnexion avec nouvelle instance réussie');
              }
            } catch (recoveryError) {
              print('Erreur lors de la récupération: $recoveryError');
            }
          } else {
            // En cas d'erreur normale, essayer une déconnexion forcée
            try {
              await _auth.signOut();
              print('Déconnexion forcée réussie');
            } catch (forceError) {
              print('Erreur lors de la déconnexion forcée: $forceError');
              // Ignorer les erreurs de déconnexion forcée
            }
          }
        }
      } else {
        print('Aucun utilisateur connecté');
      }
      
    } catch (e) {
      print('Erreur générale lors de la déconnexion: $e');
      
      // En cas d'erreur critique, essayer une déconnexion d'urgence
      try {
        // Essayer avec une nouvelle instance Firebase
        final emergencyAuth = FirebaseAuth.instance;
        if (emergencyAuth.currentUser != null) {
          await emergencyAuth.signOut();
          print('Déconnexion d\'urgence réussie');
        }
      } catch (emergencyError) {
        print('Erreur lors de la déconnexion d\'urgence: $emergencyError');
        // Dernière tentative - ignorer toute erreur
      }
    }
  }

  // Envoyer un email de réinitialisation de mot de passe
  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Mettre à jour le companyId d'un utilisateur
  Future<void> updateUserCompanyId(String companyId) async {
    try {
      print(' Début de la mise à jour du companyId: $companyId');
      
      final user = currentUser;
      if (user == null) {
        throw Exception('Aucun utilisateur connecté');
      }
      print(' Utilisateur connecté: ${user.uid}');

      print('Mise à jour du document utilisateur...');
      await _firestore.collection('users').doc(user.uid).update({
        'companyId': companyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print(' CompanyId mis à jour avec succès');
      
    } catch (e) {
      print(' Erreur lors de la mise à jour du companyId: $e');
      rethrow;
    }
  }

  // Vérifier si un employé est associé à une entreprise
  Future<bool> isEmployeeAssociatedWithCompany(String companyId) async {
    try {
      final user = currentUser;
      if (user == null) return false;

      final doc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(user.uid)
          .get();
      
      return doc.exists;
    } catch (e) {
      print(' Erreur lors de la vérification de l\'association employé-entreprise: $e');
      return false;
    }
  }

  // Récupérer les informations d'un employé depuis une entreprise spécifique
  Future<Map<String, dynamic>?> getEmployeeFromCompany(String companyId) async {
    try {
      final user = currentUser;
      if (user == null) return null;

      final doc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(user.uid)
          .get();
      
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      print(' Erreur lors de la récupération des infos employé: $e');
      return null;
    }
  }
} 