// Configuration FCM pour Firebase Cloud Messaging
// 
// ATTENTION: Ne jamais commiter ce fichier avec des clés réelles dans un dépôt public
// Utilisez des variables d'environnement ou un fichier .env pour les clés sensibles
//
// Pour sécuriser votre application:
// 1. Créez un fichier .env à la racine du projet
// 2. Ajoutez: FCM_SERVER_KEY=votre_clé_fcm_ici
// 3. Ajoutez .env au .gitignore
// 4. Utilisez flutter_dotenv pour charger les variables

// Clé FCM Firebase - À remplacer par votre clé réelle
// En production, utilisez une variable d'environnement
const String fcmServerKey = String.fromEnvironment(
  'FCM_SERVER_KEY',
  defaultValue: 'VOTRE_CLE_FCM_ICI', // Remplacez par votre vraie clé FCM
);

// Configuration des topics FCM par défaut
class FCMTopics {
  static const String general = 'general';
  static const String appointments = 'appointments';
  static const String urgent = 'urgent';
  static const String company = 'company'; // Préfixe pour les notifications d'entreprise
}

// Configuration des priorités de notification
class NotificationPriority {
  static const String low = 'low';
  static const String normal = 'normal';
  static const String high = 'high';
  static const String urgent = 'urgent';
} 