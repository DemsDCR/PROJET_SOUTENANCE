import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Service d'authentification spécialisé pour l'architecture multi-PME
/// Gère la logique de connexion avec vérification dans les deux collections :
/// 1. users (collection globale) - authentification centrale
/// 2. companies/{companyId}/users - données spécifiques à la PME
class MultiPmeAuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Obtenir l'utilisateur actuel
  User? get currentUser => _auth.currentUser;

  // Stream pour écouter les changements d'authentification
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Connexion avec email et mot de passe
  Future<UserCredential> signInWithEmailAndPassword(String email, String password) async {
    return await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  // Déconnexion
  Future<void> signOut() async {
    try {
      if (_auth.currentUser != null) {
        await _auth.signOut();
        print(' Déconnexion réussie');
      }
    } catch (e) {
      print(' Erreur lors de la déconnexion: $e');
      // Essayer une déconnexion forcée
      try {
        await _auth.signOut();
      } catch (forceError) {
        print(' Erreur lors de la déconnexion forcée: $forceError');
      }
    }
  }

  ///  MÉTHODE PRINCIPALE : Connexion multi-PME
  /// 1. Vérifie l'utilisateur dans la collection globale users
  /// 2. Si role = employee/admin, charge les données depuis companies/{companyId}/users
  /// 3. Si role = client, reste sur la collection globale
  /// 4. Si role = super-admin, accède à toutes les companies
  Future<Map<String, dynamic>> authenticateUser(String email, String password) async {
    try {
      print(' Début de l\'authentification multi-PME pour: $email');
      
      // 1. Authentification Firebase
      print(' Étape 1: Authentification Firebase...');
      final userCredential = await signInWithEmailAndPassword(email, password);
      final user = userCredential.user;
      
      if (user == null) {
        print(' Authentification Firebase échouée - user est null');
        throw Exception('Authentification Firebase échouée');
      }
      
      print(' Authentification Firebase réussie pour: ${user.uid}');
      
      // 2. Récupération du profil utilisateur depuis la collection globale
      print(' Étape 2: Récupération du profil global...');
      final globalUserData = await _getGlobalUserProfile(user.uid);
      
      if (globalUserData == null) {
        print(' Profil utilisateur non trouvé dans la collection globale');
        throw Exception('Profil utilisateur non trouvé dans la collection globale');
      }
      
      final role = globalUserData['role'] as String;
      final companyId = globalUserData['companyId'] as String?;
      
      print(' Profil global récupéré: role=$role, companyId=$companyId');
      
      // 3. Logique de traitement selon le rôle
      Map<String, dynamic> result = {
        'user': user,
        'globalProfile': globalUserData,
        'role': role,
        'companyId': companyId,
        'companyProfile': null,
        'redirectRoute': null,
        'mustChangePassword': false,
      };
      
      switch (role) {
        case 'super-admin':
          print(' Utilisateur Super Admin détecté');
          result['redirectRoute'] = '/super-admin/navigation';
          break;
          
        case 'admin':
        case 'employee':
          print(' Utilisateur Admin/Employee détecté');
          
          if (companyId != null && companyId.isNotEmpty) {
            print(' CompanyId défini, vérification dans l\'entreprise...');
            // L'utilisateur a déjà un companyId, récupérer son profil PME
            final companyProfile = await _getCompanyUserProfile(companyId, user.uid);
            
            if (companyProfile != null) {
              print(' Profil PME récupéré avec succès');
              result['companyProfile'] = companyProfile;
              result['redirectRoute'] = role == 'admin' ? '/admin/dashboard' : '/employee/home';
              // Propager le flag mustChangePassword si présent
              final bool companyMustChange = (companyProfile['mustChangePassword'] as bool?) ?? false;
              final bool globalMustChange = (globalUserData['mustChangePassword'] as bool?) ?? false;
              result['mustChangePassword'] = companyMustChange || globalMustChange;
            } else {
              print(' Profil PME non trouvé, recherche dans toutes les entreprises...');
              
              // Rechercher dans toutes les entreprises
              final foundCompany = await _findUserInCompanies(user.uid);
              
              if (foundCompany != null) {
                print(' Utilisateur trouvé dans l\'entreprise: ${foundCompany['companyId']}');
                result['companyId'] = foundCompany['companyId'];
                result['companyProfile'] = foundCompany['profile'];
                result['redirectRoute'] = role == 'admin' ? '/admin/dashboard' : '/employee/home';
                // Propager le flag mustChangePassword si présent
                final bool companyMustChange = (foundCompany['profile']?['mustChangePassword'] as bool?) ?? false;
                final bool globalMustChange = (globalUserData['mustChangePassword'] as bool?) ?? false;
                result['mustChangePassword'] = companyMustChange || globalMustChange;
                
                // Mettre à jour le companyId dans la collection globale
                await _updateGlobalUserCompanyId(user.uid, foundCompany['companyId']);
              } else {
                print(' Utilisateur non trouvé dans aucune entreprise');
                result['redirectRoute'] = '/company-selection';
              }
            }
          } else {
            print(' Aucun companyId défini, recherche dans toutes les entreprises...');
            
            // Rechercher dans toutes les entreprises
            final foundCompany = await _findUserInCompanies(user.uid);
            
            if (foundCompany != null) {
              print(' Utilisateur trouvé dans l\'entreprise: ${foundCompany['companyId']}');
              result['companyId'] = foundCompany['companyId'];
              result['companyProfile'] = foundCompany['profile'];
              result['redirectRoute'] = role == 'admin' ? '/admin/dashboard' : '/employee/home';
              // Propager le flag mustChangePassword si présent
              final bool companyMustChange = (foundCompany['profile']?['mustChangePassword'] as bool?) ?? false;
              final bool globalMustChange = (globalUserData['mustChangePassword'] as bool?) ?? false;
              result['mustChangePassword'] = companyMustChange || globalMustChange;
              
              // Mettre à jour le companyId dans la collection globale
              await _updateGlobalUserCompanyId(user.uid, foundCompany['companyId']);
            } else {
              print(' Utilisateur non trouvé dans aucune entreprise');
              result['redirectRoute'] = '/company-selection';
            }
          }
          break;
          
        case 'client':
          print(' Utilisateur Client détecté');
          result['redirectRoute'] = '/company-selection';
          break;
          
        default:
          print(' Rôle utilisateur non reconnu: $role');
          throw Exception('Rôle utilisateur non reconnu: $role');
      }
      
      print(' Authentification multi-PME terminée avec succès');
      print(' Résultat: ${result.toString()}');
      
      return result;
      
    } catch (e) {
      print(' Erreur lors de l\'authentification multi-PME: $e');
      print(' Stack trace: ${StackTrace.current}');
      rethrow;
    }
  }


/// Récupère le profil utilisateur depuis la collection globale users
Future<Map<String, dynamic>?> _getGlobalUserProfile(String userId) async {
  try {
    final doc = await _firestore.collection('users').doc(userId).get();
      
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      print(' Erreur lors de la récupération du profil global: $e');
      return null;
    }
  }

  /// Récupère le profil utilisateur depuis une entreprise spécifique
  Future<Map<String, dynamic>?> _getCompanyUserProfile(String companyId, String userId) async {
    try {
      final doc = await _firestore
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(userId)
          .get();
      
      if (doc.exists) {
        return doc.data();
      }
      return null;
    } catch (e) {
      print(' Erreur lors de la récupération du profil PME: $e');
      return null;
    }
  }

  ///  Recherche un utilisateur dans toutes les entreprises
  /// Retourne le premier match trouvé
  Future<Map<String, dynamic>?> _findUserInCompanies(String userId) async {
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
          print(' Erreur lors de la vérification de l\'entreprise ${companyDoc.id}: $e');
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

  /// Met à jour le companyId dans la collection globale users
  Future<void> _updateGlobalUserCompanyId(String userId, String companyId) async {
    try {
      await _firestore.collection('users').doc(userId).update({
        'companyId': companyId,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      print(' CompanyId mis à jour dans la collection globale: $companyId');
    } catch (e) {
      print(' Erreur lors de la mise à jour du companyId global: $e');
      // Ne pas bloquer le processus principal
    }
  }

  /// Vérifie si un utilisateur est associé à une entreprise spécifique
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

  /// Récupère toutes les entreprises d'un super-admin
  Future<List<Map<String, dynamic>>> getSuperAdminCompanies() async {
    try {
      final snapshot = await _firestore.collection('companies').get();
      
      return snapshot.docs.map((doc) {
        final data = doc.data();
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Entreprise sans nom',
          'description': data['description'] ?? '',
          'address': data['address'] ?? '',
          'phone': data['phone'] ?? '',
          'email': data['email'] ?? '',
          'createdAt': data['createdAt'],
          'updatedAt': data['updatedAt'],
        };
      }).toList();
      
    } catch (e) {
      print(' Erreur lors de la récupération des entreprises: $e');
      return [];
    }
  }

  /// Récupère les informations d'une entreprise spécifique
  Future<Map<String, dynamic>?> getCompanyInfo(String companyId) async {
    try {
      final doc = await _firestore.collection('companies').doc(companyId).get();
      
      if (doc.exists) {
        final data = doc.data()!;
        return {
          'id': doc.id,
          'name': data['name'] ?? 'Entreprise sans nom',
          'description': data['description'] ?? '',
          'address': data['address'] ?? '',
          'phone': data['phone'] ?? '',
          'email': data['email'] ?? '',
          'createdAt': data['createdAt'],
          'updatedAt': data['updatedAt'],
        };
      }
      return null;
      
    } catch (e) {
      print(' Erreur lors de la récupération des infos entreprise: $e');
      return null;
    }
  }
}
