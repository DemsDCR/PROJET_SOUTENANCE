# Application de Gestion de Rendez-vous - PME Sénégalaise

## 🎯 Description
Application Flutter moderne pour la gestion de rendez-vous dans le contexte d'une PME sénégalaise. Interface adaptée avec couleurs et design local.

## 🚀 Fonctionnalités

### 👨‍💼 **Interface Admin**
- Dashboard moderne avec statistiques
- Gestion des employés (CRUD complet)
- Gestion des services (CRUD complet)
- Gestion des rendez-vous
- Navigation par drawer

### 👤 **Interface Client**
- Accueil personnalisé avec nom du client
- Prise de rendez-vous intuitive
- Consultation des services disponibles
- Gestion des rendez-vous personnels
- Interface moderne et responsive

### 👷 **Interface Employé**
- Dashboard employé avec rendez-vous du jour
- Gestion des rendez-vous assignés
- Profil employé avec informations
- Consultation des services
- Navigation par drawer

## 🔐 **Comptes de Test**

### **Admin**
- **Email**: `admin@pme.com`
- **Mot de passe**: `admin123`
- **Rôle**: Administrateur

### **Clients**
- **Email**: `moussa@example.com`
- **Mot de passe**: `client123`
- **Rôle**: Client

- **Email**: `fatou@example.com`
- **Mot de passe**: `client123`
- **Rôle**: Client

- **Email**: `ousmane@example.com`
- **Mot de passe**: `client123`
- **Rôle**: Client

### **Employés**
- **Email**: `mamadou@pme.com`
- **Mot de passe**: `employee123`
- **Rôle**: Employé

- **Email**: `fatou@pme.com`
- **Mot de passe**: `employee123`
- **Rôle**: Employé

- **Email**: `ousmane@pme.com`
- **Mot de passe**: `employee123`
- **Rôle**: Employé

- **Email**: `aissatou@pme.com`
- **Mot de passe**: `employee123`
- **Rôle**: Employé

## 🔐 **Utilisation des comptes Firebase existants**

L'application utilise automatiquement les comptes clients existants dans votre Firebase. 

### **Comment ça fonctionne :**
1. **Authentification Firebase Auth** : L'utilisateur se connecte avec email/mot de passe
2. **Recherche dans Firestore** : Le système cherche l'utilisateur dans la collection `users`
3. **Navigation automatique** : Redirection vers l'interface appropriée selon le rôle

### **Structure attendue dans Firestore :**
```json
{
  "users": {
    "user_id": {
      "nom": "Nom de l'utilisateur",
      "email": "email@example.com", 
      "role": "client" // ou "admin"
    }
  }
}
```

### **Test avec vos comptes existants :**
1. Lancez l'application : `flutter run -d chrome`
2. Connectez-vous avec un compte client existant de votre Firebase
3. L'application vous redirigera automatiquement vers l'interface client

### **Vérification des utilisateurs :**
- Connectez-vous en tant qu'admin
- Cliquez sur "Voir utilisateurs existants" dans le dashboard
- Vous verrez tous les utilisateurs chargés depuis votre Firebase

## 🛠️ **Installation et Test**

### **1. Installation des dépendances**
```bash
flutter pub get
```

### **2. Lancement de l'application**
```bash
flutter run -d chrome
```

### **3. Initialisation des données**
1. Connectez-vous en tant qu'admin avec `admin@pme.com` / `admin123`
2. Dans le dashboard admin, cliquez sur "Créer comptes de test"
3. Les comptes clients seront créés automatiquement

### **4. Test de la navigation client**
1. Déconnectez-vous de l'admin
2. Connectez-vous avec un compte client (ex: `moussa@example.com` / `client123`)
3. Vous serez automatiquement redirigé vers l'interface client

## 🎨 **Design et Interface**

### **Couleurs**
- **Bleu principal**: `#64B5F6`
- **Bleu accent**: `#42A5F5`
- **Orange**: `#FFA726`

### **Typographie**
- **Police**: Google Fonts (Poppins)
- **Style**: Moderne et professionnel

## 🔥 **Technologies utilisées**
- **Frontend**: Flutter
- **Backend**: Firebase (Auth + Firestore)
- **Design**: Material 3
- **Charts**: fl_chart
- **Dates**: intl

## 📱 **Fonctionnalités Client**

### **Prise de rendez-vous**
- Sélection du service
- Choix de l'expert
- Sélection de la date et heure
- Validation en temps réel

### **Gestion des RDV**
- Vue d'ensemble des rendez-vous
- Statuts visuels (confirmé, en attente, annulé)
- Détails complets

### **Services**
- Catalogue des services disponibles
- Prix et durée affichés
- Prise de RDV directe

## 🔧 **Structure du projet**
```
lib/
├── models/
│   ├── user_model.dart
│   ├── service_model.dart
│   ├── employee_model.dart
│   └── appointment_model.dart
├── screens/
│   ├── auth/
│   │   ├── login_screen.dart
│   │   └── register_screen.dart
│   ├── admin/
│   │   ├── admin_dashboard_screen.dart
│   │   ├── add_employee_screen.dart
│   │   └── add_service_screen.dart
│   └── client/
│       └── client_home_screen.dart
├── services/
│   ├── firestore_service.dart
│   └── firebase_initializer.dart
└── main.dart
```

## 🎯 **Navigation automatique**
L'application détecte automatiquement le rôle de l'utilisateur et redirige vers l'interface appropriée :
- **Admin** → Dashboard admin
- **Client** → Interface client
- **Employé** → Interface employé

## 📊 **Base de données Firebase**
Collections automatiquement initialisées :
- `users` : Utilisateurs (admin/clients)
- `employees` : Employés de la PME
- `services` : Services proposés
- `appointments` : Rendez-vous

## 🚀 **Prêt pour production**
L'application est complète et prête pour un déploiement en production avec toutes les fonctionnalités essentielles pour une PME sénégalaise.
