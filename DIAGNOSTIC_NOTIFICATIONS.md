# 🔍 Guide de Diagnostic - Système de Notifications

## 🚨 **Problème identifié**
Vous avez pris un rendez-vous mais l'employé ne voit pas la notification. Voici comment diagnostiquer et corriger le problème.

## 📋 **Étapes de diagnostic**

### **1. Vérifier les logs de debug**
Après avoir pris un rendez-vous, regardez les logs dans la console pour voir :
```
🔍 Création d'un rendez-vous...
  - EmployeeID: [ID_EMPLOYE]
  - UserID: [ID_CLIENT]
  - ServiceID: [ID_SERVICE]
  - DateTime: [DATE]
✅ Créneau disponible, création du rendez-vous...
✅ Rendez-vous créé avec l'ID: [ID_RDV]
🔔 Envoi des notifications...
  - User document exists: true/false
  - Employee document exists: true/false
  - Service document exists: true/false
📤 sendFcmNotificationToUser appelé pour userId: [ID_EMPLOYE]
  - FCM Token: Présent/Absent
💾 Enregistrement de la notification dans Firestore...
✅ Notification enregistrée dans Firestore avec l'ID: [ID_NOTIF]
```

### **2. Vérifications à faire**

#### **A. L'employé existe-t-il dans Firestore ?**
- Connectez-vous à la console Firebase
- Allez dans Firestore > Collection `users`
- Vérifiez qu'il y a un document avec `role: "employee"`

#### **B. L'employé a-t-il un FCM Token ?**
- Dans le document de l'employé, vérifiez le champ `fcmToken`
- S'il est absent, l'employé doit se connecter à l'app pour générer un token

#### **C. Les notifications sont-elles créées dans Firestore ?**
- Allez dans Firestore > Collection `notifications`
- Vérifiez s'il y a des documents avec `userId` correspondant à l'employé

### **3. Tests à effectuer**

#### **Test 1 : Créer une notification de test**
1. Connectez-vous en tant qu'employé
2. Cliquez sur l'icône 🐛 (bug) dans la barre d'outils
3. Vérifiez si la notification apparaît

#### **Test 2 : Vérifier la page de notifications**
1. Cliquez sur l'icône de notifications (🔔)
2. Vérifiez si la page se charge correctement
3. Vérifiez s'il y a des notifications listées

#### **Test 3 : Vérifier les permissions**
1. Assurez-vous que l'employé a accordé les permissions de notification
2. Vérifiez que l'app a accès aux notifications

## 🔧 **Solutions possibles**

### **Problème 1 : Employé non trouvé**
```
❌ Employee document exists: false
```
**Solution :**
- Vérifiez que l'employé est bien enregistré dans Firestore
- Vérifiez que le `employeeId` dans le rendez-vous correspond à un document existant

### **Problème 2 : FCM Token manquant**
```
❌ FCM Token manquant pour l'utilisateur: [ID]
```
**Solution :**
- L'employé doit se connecter à l'app pour générer un token FCM
- Vérifiez que Firebase Messaging est bien configuré

### **Problème 3 : Erreur FCM**
```
❌ Erreur FCM: [ERREUR]
```
**Solution :**
- Vérifiez que la clé serveur FCM est correcte dans `fcm_config.dart`
- Vérifiez que Firebase Cloud Messaging est activé

### **Problème 4 : Erreur Firestore**
```
❌ Erreur lors de l'enregistrement dans Firestore: [ERREUR]
```
**Solution :**
- Vérifiez les règles de sécurité Firestore
- Vérifiez que l'app a les permissions d'écriture

## 🧪 **Scripts de debug disponibles**

### **Vérifier toutes les notifications**
```dart
NotificationDebugger.checkAllNotifications();
```

### **Vérifier les employés**
```dart
NotificationDebugger.checkEmployees();
```

### **Créer une notification de test**
```dart
NotificationDebugger.createTestNotification(employeeId);
```

### **Vérifier la structure**
```dart
NotificationDebugger.checkNotificationsStructure();
```

## 📱 **Test complet du système**

### **Étape 1 : Préparer l'environnement**
1. Connectez-vous en tant qu'employé
2. Vérifiez que l'employé a un FCM Token
3. Notez l'ID de l'employé

### **Étape 2 : Créer un rendez-vous**
1. Connectez-vous en tant que client
2. Prenez un rendez-vous avec l'employé
3. Vérifiez les logs de debug

### **Étape 3 : Vérifier les résultats**
1. Retournez à l'interface employé
2. Vérifiez le badge de notifications
3. Cliquez sur l'icône de notifications
4. Vérifiez que la notification apparaît

## 🎯 **Points de vérification**

### **Dans Firestore :**
- ✅ Collection `users` avec employé
- ✅ Collection `appointments` avec rendez-vous
- ✅ Collection `notifications` avec notification
- ✅ FCM Token présent pour l'employé

### **Dans l'app :**
- ✅ Permissions de notification accordées
- ✅ Firebase Messaging configuré
- ✅ Interface de notifications fonctionnelle
- ✅ Badge de notifications mis à jour

### **Dans les logs :**
- ✅ Création du rendez-vous réussie
- ✅ Récupération des documents utilisateur/service
- ✅ Envoi FCM réussi
- ✅ Enregistrement Firestore réussi

## 🚀 **Si tout fonctionne mais que l'employé ne voit rien**

1. **Vérifiez l'ID de l'employé** : Assurez-vous que l'`employeeId` dans le rendez-vous correspond bien à l'ID de l'employé connecté

2. **Vérifiez les permissions** : L'employé doit avoir accordé les permissions de notification

3. **Redémarrez l'app** : Parfois, les listeners de notifications ne se mettent pas à jour

4. **Vérifiez la connexion** : Assurez-vous que l'app est connectée à Internet

## 📞 **Support**

Si le problème persiste après ces vérifications, fournissez :
- Les logs de debug complets
- L'ID de l'employé
- L'ID du rendez-vous créé
- Une capture d'écran de la console Firebase 