# Collections Firebase pour l'Application de Gestion de Rendez-vous

## 📊 **Collections Principales**

### 1. **Collection `users`**
**Description :** Utilisateurs de l'application (clients et administrateurs)
```javascript
{
  "id": "user_id",
  "nom": "Nom complet",
  "email": "email@example.com",
  "role": "client" | "admin"
}
```

### 2. **Collection `employees`**
**Description :** Employés de la PME
```javascript
{
  "id": "employee_id",
  "nom": "Nom de l'employé",
  "email": "email@example.com",
  "poste": "Poste occupé",
  "telephone": "Numéro de téléphone",
  "specialite": "Spécialité/domaine",
  "isActive": true/false
}
```

### 3. **Collection `services`**
**Description :** Services offerts par la PME
```javascript
{
  "id": "service_id",
  "nom": "Nom du service",
  "description": "Description du service",
  "duree": 60, // en minutes
  "prix": 5000 // en FCFA
}
```

### 4. **Collection `appointments`**
**Description :** Rendez-vous des clients
```javascript
{
  "id": "appointment_id",
  "userId": "ID du client",
  "employeeId": "ID de l'employé",
  "serviceId": "ID du service",
  "dateTime": "Timestamp",
  "statut": "confirmé" | "en_attente" | "annulé" | "terminé",
  "notes": "Notes additionnelles"
}
```

## 🔗 **Relations entre Collections**

### **Relations Principales :**
1. **Client → Rendez-vous** : Un client peut avoir plusieurs rendez-vous
2. **Employé → Rendez-vous** : Un employé peut avoir plusieurs rendez-vous
3. **Service → Rendez-vous** : Un service peut être associé à plusieurs rendez-vous
4. **Admin → Tout** : L'admin peut gérer toutes les entités

### **Structure des Relations :**
```
users (clients)
├── appointments (leurs rendez-vous)
    ├── employees (employé assigné)
    └── services (service demandé)

employees
├── appointments (leurs rendez-vous)
    ├── users (clients)
    └── services (services fournis)

services
├── appointments (rendez-vous utilisant ce service)
    ├── users (clients)
    └── employees (employés)
```

## 🔐 **Règles de Sécurité Firestore**

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // Utilisateurs - lecture/écriture pour soi-même
    match /users/{userId} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
    
    // Employés - lecture pour tous, écriture pour admin
    match /employees/{employeeId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin';
    }
    
    // Services - lecture pour tous, écriture pour admin
    match /services/{serviceId} {
      allow read: if request.auth != null;
      allow write: if request.auth != null && 
        get(/databases/$(database)/documents/users/$(request.auth.uid)).data.role == 'admin';
    }
    
    // Rendez-vous - lecture/écriture pour utilisateurs authentifiés
    match /appointments/{appointmentId} {
      allow read, write: if request.auth != null;
    }
  }
}
```

## 📈 **Index Recommandés**

### **Pour les Rendez-vous :**
- `userId` (pour filtrer par client)
- `employeeId` (pour filtrer par employé)
- `dateTime` (pour trier par date)
- `statut` (pour filtrer par statut)

### **Pour les Employés :**
- `isActive` (pour filtrer les employés actifs)
- `specialite` (pour filtrer par spécialité)

### **Pour les Services :**
- `prix` (pour trier par prix)
- `duree` (pour trier par durée)

## 🚀 **Initialisation des Données**

### **Créer un Admin :**
```javascript
// Dans la collection 'users'
{
  "id": "admin_uid",
  "nom": "Administrateur",
  "email": "admin@pme.com",
  "role": "admin"
}
```

### **Ajouter des Employés :**
```javascript
// Dans la collection 'employees'
{
  "id": "emp_001",
  "nom": "Mamadou Diallo",
  "email": "mamadou@pme.com",
  "poste": "Consultant",
  "telephone": "+221 77 123 45 67",
  "specialite": "Conseil en gestion",
  "isActive": true
}
```

### **Ajouter des Services :**
```javascript
// Dans la collection 'services'
{
  "id": "service_001",
  "nom": "Consultation Gestion",
  "description": "Conseil en gestion d'entreprise",
  "duree": 60,
  "prix": 15000
}
```

## 📱 **Fonctionnalités de l'Application**

### **Pour l'Admin :**
- ✅ Gérer les employés (CRUD)
- ✅ Gérer les services (CRUD)
- ✅ Voir tous les rendez-vous
- ✅ Statistiques et rapports

### **Pour les Clients :**
- ✅ Voir les services disponibles
- ✅ Prendre des rendez-vous
- ✅ Voir leurs rendez-vous
- ✅ Annuler/modifier leurs RDV

### **Pour les Employés :**
- ✅ Voir leurs rendez-vous
- ✅ Marquer les RDV comme terminés
- ✅ Voir leur planning

Cette structure permet une gestion complète des rendez-vous dans une PME avec des rôles bien définis ! 🎯 