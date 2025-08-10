# Guide de Dépannage - Problèmes de Connexion Firebase

## Problèmes Courants et Solutions

### 1. Erreur "Firebase not initialized"
**Symptôme :** L'application plante au démarrage avec une erreur Firebase
**Solution :**
- Vérifiez que `firebase_options.dart` existe et est correctement configuré
- Assurez-vous que Firebase est initialisé dans `main.dart`
- Vérifiez votre connexion internet

### 2. Erreur "Permission denied" lors de l'accès à Firestore
**Symptôme :** Impossible de lire/écrire dans Firestore
**Solution :**
- Vérifiez les règles de sécurité Firestore dans la console Firebase
- Assurez-vous que l'authentification est activée
- Vérifiez que les règles permettent la lecture/écriture pour les utilisateurs authentifiés

### 3. Erreur "User not found" après connexion
**Symptôme :** L'utilisateur se connecte mais n'est pas trouvé dans Firestore
**Solution :**
- Vérifiez que l'utilisateur a bien été créé dans Firestore lors de l'inscription
- Vérifiez que l'ID utilisateur correspond entre Auth et Firestore
- Vérifiez les logs de l'application pour voir les erreurs

### 4. Erreur de réseau
**Symptôme :** "network-request-failed" ou timeout
**Solution :**
- Vérifiez votre connexion internet
- Vérifiez que les domaines Firebase ne sont pas bloqués
- Essayez de redémarrer l'application

## Configuration Firebase Requise

### 1. Console Firebase
- Projet créé avec l'ID : `rend-e2371`
- Authentification par email/mot de passe activée
- Firestore Database créé

### 2. Règles Firestore Recommandées
```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Permettre l'accès aux utilisateurs authentifiés
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Permettre l'accès aux services pour tous les utilisateurs authentifiés
    match /services/{serviceId} {
      allow read, write: if request.auth != null;
    }
    
    // Permettre l'accès aux rendez-vous pour les utilisateurs authentifiés
    match /appointments/{appointmentId} {
      allow read, write: if request.auth != null;
    }
  }
}
```

### 3. Test de Connexion
L'application inclut maintenant un écran de test qui vérifie :
- L'initialisation de Firebase
- La connexion à Firestore
- Les permissions d'accès

## Logs de Diagnostic

L'application affiche maintenant des logs détaillés dans la console :
- Tentatives de connexion
- Erreurs Firebase Auth
- Opérations Firestore
- Redirections après connexion

## Étapes de Vérification

1. **Démarrez l'application** - Elle affichera d'abord l'écran de test
2. **Vérifiez les logs** dans la console pour voir les erreurs
3. **Testez l'inscription** avec un nouvel utilisateur
4. **Testez la connexion** avec l'utilisateur créé
5. **Vérifiez la redirection** selon le rôle (admin/client)

## Contact Support

Si les problèmes persistent :
1. Vérifiez les logs de l'application
2. Vérifiez la configuration Firebase
3. Testez avec un autre réseau si possible
4. Vérifiez que tous les packages sont à jour 