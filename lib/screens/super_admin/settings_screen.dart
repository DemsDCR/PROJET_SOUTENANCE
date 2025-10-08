// import 'package:flutter/material.dart';
// import 'package:google_fonts/google_fonts.dart';

// class SettingsScreen extends StatefulWidget {
//   const SettingsScreen({Key? key}) : super(key: key);

//   @override
//   State<SettingsScreen> createState() => _SettingsScreenState();
// }

// class _SettingsScreenState extends State<SettingsScreen> {
//   bool _notificationsEnabled = true;
//   bool _autoBackupEnabled = true;
//   bool _maintenanceMode = false;
//   String _selectedLanguage = 'Français';
//   String _selectedTheme = 'Clair';

//   final Color primaryColor = const Color(0xFF2196F3);
//   final Color successColor = const Color(0xFF4CAF50);
//   final Color warningColor = const Color(0xFFFF9800);

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: const Color(0xFFF7FAFC),
//       body: Container(
//         decoration: const BoxDecoration(
//           gradient: LinearGradient(
//             begin: Alignment.topCenter,
//             end: Alignment.bottomCenter,
//             colors: [Color(0xFFF7FAFC), Colors.white],
//           ),
//         ),
//         child: SafeArea(
//           child: SingleChildScrollView(
//             padding: const EdgeInsets.all(24),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 // En-tête avec titre
//                 Container(
//                   width: double.infinity,
//                   padding: const EdgeInsets.all(24),
//                   decoration: BoxDecoration(
//                     gradient: LinearGradient(
//                       colors: [primaryColor, primaryColor.withOpacity(0.8)],
//                       begin: Alignment.topLeft,
//                       end: Alignment.bottomRight,
//                     ),
//                     borderRadius: BorderRadius.circular(20),
//                     boxShadow: [
//                       BoxShadow(
//                         color: primaryColor.withOpacity(0.3),
//                         blurRadius: 20,
//                         offset: const Offset(0, 10),
//                       ),
//                     ],
//                   ),
//                   child: Column(
//                     children: [
//                       Container(
//                         padding: const EdgeInsets.all(16),
//                         decoration: BoxDecoration(
//                           color: Colors.white.withOpacity(0.2),
//                           borderRadius: BorderRadius.circular(16),
//                         ),
//                         child: const Icon(
//                           Icons.settings_rounded,
//                           size: 32,
//                           color: Colors.white,
//                         ),
//                       ),
//                       const SizedBox(height: 16),
//                       Text(
//                         'Configuration Système',
//                         style: GoogleFonts.poppins(
//                           color: Colors.white,
//                           fontSize: 24,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                       const SizedBox(height: 8),
//                       Text(
//                         'Paramètres et préférences du système',
//                         style: GoogleFonts.poppins(
//                           color: Colors.white.withOpacity(0.9),
//                           fontSize: 14,
//                         ),
//                         textAlign: TextAlign.center,
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 24),
                

//                 _buildGeneralSettings(),
//                 const SizedBox(height: 24),
//                 _buildSecuritySettings(),
//                 const SizedBox(height: 24),
//                 _buildSystemSettings(),
//                 const SizedBox(height: 24),
//                 _buildAdvancedSettings(),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }



//   Widget _buildGeneralSettings() {
//     return _buildSettingsSection(
//       title: 'Paramètres Généraux',
//       icon: Icons.tune,
//       children: [
//         _buildSettingTile(
//           title: 'Notifications',
//           subtitle: 'Activer les notifications système',
//           icon: Icons.notifications,
//           trailing: Switch(
//             value: _notificationsEnabled,
//             onChanged: (value) {
//               setState(() => _notificationsEnabled = value);
//               _showSnackBar('Notifications ${value ? 'activées' : 'désactivées'}');
//             },
//             activeColor: successColor,
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Langue',
//           subtitle: 'Choisir la langue de l\'interface',
//           icon: Icons.language,
//           trailing: DropdownButton<String>(
//             value: _selectedLanguage,
//             underline: Container(),
//             items: ['Français', 'English', 'Español'].map((String value) {
//               return DropdownMenuItem<String>(
//                 value: value,
//                 child: Text(value),
//               );
//             }).toList(),
//             onChanged: (String? newValue) {
//               if (newValue != null) {
//                 setState(() => _selectedLanguage = newValue);
//                 _showSnackBar('Langue changée vers $newValue');
//               }
//             },
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Thème',
//           subtitle: 'Choisir le thème de l\'interface',
//           icon: Icons.palette,
//           trailing: DropdownButton<String>(
//             value: _selectedTheme,
//             underline: Container(),
//             items: ['Clair', 'Sombre', 'Auto'].map((String value) {
//               return DropdownMenuItem<String>(
//                 value: value,
//                 child: Text(value),
//               );
//             }).toList(),
//             onChanged: (String? newValue) {
//               if (newValue != null) {
//                 setState(() => _selectedTheme = newValue);
//                 _showSnackBar('Thème changé vers $newValue');
//               }
//             },
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildSecuritySettings() {
//     return _buildSettingsSection(
//       title: 'Sécurité',
//       icon: Icons.security,
//       children: [
//         _buildSettingTile(
//           title: 'Mode Maintenance',
//           subtitle: 'Mettre la plateforme en maintenance',
//           icon: Icons.build,
//           trailing: Switch(
//             value: _maintenanceMode,
//             onChanged: (value) {
//               setState(() => _maintenanceMode = value);
//               _showSnackBar('Mode maintenance ${value ? 'activé' : 'désactivé'}');
//             },
//             activeColor: warningColor,
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Sauvegarde Automatique',
//           subtitle: 'Sauvegarder automatiquement les données',
//           icon: Icons.backup,
//           trailing: Switch(
//             value: _autoBackupEnabled,
//             onChanged: (value) {
//               setState(() => _autoBackupEnabled = value);
//               _showSnackBar('Sauvegarde automatique ${value ? 'activée' : 'désactivée'}');
//             },
//             activeColor: successColor,
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Audit de Sécurité',
//           subtitle: 'Voir les logs de sécurité',
//           icon: Icons.security,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Audit de sécurité ouvert'),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildSystemSettings() {
//     return _buildSettingsSection(
//       title: 'Système',
//       icon: Icons.computer,
//       children: [
//         _buildSettingTile(
//           title: 'Performance',
//           subtitle: 'Optimiser les performances',
//           icon: Icons.speed,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Optimisation des performances lancée'),
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Mise à Jour',
//           subtitle: 'Vérifier les mises à jour',
//           icon: Icons.update,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Vérification des mises à jour...'),
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Stockage',
//           subtitle: 'Gérer l\'espace de stockage',
//           icon: Icons.storage,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Gestion du stockage ouverte'),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildAdvancedSettings() {
//     return _buildSettingsSection(
//       title: 'Paramètres Avancés',
//       icon: Icons.code,
//       children: [
//         _buildSettingTile(
//           title: 'API Keys',
//           subtitle: 'Gérer les clés API',
//           icon: Icons.key,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Gestion des clés API ouverte'),
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Webhooks',
//           subtitle: 'Configurer les webhooks',
//           icon: Icons.webhook,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Configuration des webhooks ouverte'),
//           ),
//         ),
//         _buildSettingTile(
//           title: 'Logs Système',
//           subtitle: 'Voir les logs système',
//           icon: Icons.list_alt,
//           trailing: IconButton(
//             icon: const Icon(Icons.arrow_forward_ios),
//             onPressed: () => _showSnackBar('Logs système ouverts'),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _buildSettingsSection({
//     required String title,
//     required IconData icon,
//     required List<Widget> children,
//   }) {
//     return Container(
//       width: double.infinity,
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(20),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.grey.withOpacity(0.1),
//             blurRadius: 20,
//             offset: const Offset(0, 10),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Padding(
//             padding: const EdgeInsets.all(24),
//             child: Row(
//               children: [
//                 Container(
//                   padding: const EdgeInsets.all(12),
//                   decoration: BoxDecoration(
//                     color: primaryColor.withOpacity(0.1),
//                     borderRadius: BorderRadius.circular(12),
//                   ),
//                   child: Icon(icon, color: primaryColor, size: 24),
//                 ),
//                 const SizedBox(width: 16),
//                 Text(
//                   title,
//                   style: GoogleFonts.poppins(
//                     fontSize: 20,
//                     fontWeight: FontWeight.bold,
//                     color: Colors.grey[800],
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           ...children,
//           const SizedBox(height: 16),
//         ],
//       ),
//     );
//   }

//   Widget _buildSettingTile({
//     required String title,
//     required String subtitle,
//     required IconData icon,
//     required Widget trailing,
//   }) {
//     return Container(
//       margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
//       padding: const EdgeInsets.all(16),
//       decoration: BoxDecoration(
//         color: Colors.grey[50],
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: Colors.grey.shade200),
//       ),
//       child: Row(
//         children: [
//           Container(
//             padding: const EdgeInsets.all(8),
//             decoration: BoxDecoration(
//               color: primaryColor.withOpacity(0.1),
//               borderRadius: BorderRadius.circular(8),
//             ),
//             child: Icon(icon, color: primaryColor, size: 20),
//           ),
//           const SizedBox(width: 16),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   title,
//                   style: GoogleFonts.poppins(
//                     fontSize: 16,
//                     fontWeight: FontWeight.w600,
//                     color: Colors.grey[800],
//                   ),
//                 ),
//                 Text(
//                   subtitle,
//                   style: GoogleFonts.poppins(
//                     fontSize: 14,
//                     color: Colors.grey[600],
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           trailing,
//         ],
//       ),
//     );
//   }

//   void _showSnackBar(String message) {
//     ScaffoldMessenger.of(context).showSnackBar(
//       SnackBar(
//         content: Text(message),
//         backgroundColor: primaryColor,
//         behavior: SnackBarBehavior.floating,
//         shape: RoundedRectangleBorder(
//           borderRadius: BorderRadius.circular(10),
//         ),
//       ),
//     );
//   }
// }
