import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class BusinessHoursView extends StatelessWidget {
  final String companyId; // Ajout du companyId requis
  
  const BusinessHoursView({
    Key? key,
    required this.companyId,
  }) : super(key: key);

  static const List<String> daysOrder = [
    'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Horaires PME'),
        backgroundColor: const Color(0xFF64B5F6),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('companies')
            .doc(companyId)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Column(
                children: [
                  Icon(Icons.business_outlined, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'PME non trouvée',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            );
          }
          
          final companyData = snapshot.data!.data() as Map<String, dynamic>?;
          final businessHours = companyData?['businessHours'] as Map<String, dynamic>? ?? {};
          
          if (businessHours.isEmpty) {
            return Center(
              child: Column(
                children: [
                  Icon(Icons.access_time, size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    'Aucun horaire configuré',
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey[600],
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Cette PME n\'a pas encore configuré ses horaires d\'ouverture',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[500],
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          // Créer une liste des jours avec leurs horaires
          final List<Map<String, dynamic>> horaires = [];
          
          for (final day in daysOrder) {
            final dayKey = _getDayKey(day);
            final dayData = businessHours[dayKey] as Map<String, dynamic>?;
            
            if (dayData != null) {
              horaires.add({
                'jour': day,
                'open': dayData['open'] ?? '',
                'close': dayData['close'] ?? '',
                'isOpen': dayData['isOpen'] ?? false,
              });
            } else {
              horaires.add({
                'jour': day,
                'open': '',
                'close': '',
                'isOpen': false,
              });
            }
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...horaires.map((data) {
                final jour = (data['jour'] ?? 'Jour').toString();
                final ouverture = (data['open'] ?? '').toString();
                final fermeture = (data['close'] ?? '').toString();
                final isOpen = data['isOpen'] ?? false;
                final isClosed = !isOpen || (ouverture.isEmpty && fermeture.isEmpty);

                return Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  child: ListTile(
                    leading: Icon(
                      Icons.access_time,
                      color: isClosed ? Colors.red : const Color(0xFF64B5F6),
                    ),
                    title: Text(
                      jour,
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        color: isClosed ? Colors.red : Colors.black,
                      ),
                    ),
                    subtitle: isClosed
                        ? Text(
                            'Fermé',
                            style: GoogleFonts.poppins(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : Text(
                            'Ouverture: $ouverture\nFermeture: $fermeture',
                            style: GoogleFonts.poppins(),
                          ),
                  ),
                );
              }),
              const SizedBox(height: 16),
              Text(
                'Les horaires sont susceptibles d\'être modifiés par l\'administration.',
                style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
  
  /// Convertir le nom français du jour en clé pour la base de données
  String _getDayKey(String dayName) {
    switch (dayName) {
      case 'Lundi': return 'monday';
      case 'Mardi': return 'tuesday';
      case 'Mercredi': return 'wednesday';
      case 'Jeudi': return 'thursday';
      case 'Vendredi': return 'friday';
      case 'Samedi': return 'saturday';
      case 'Dimanche': return 'sunday';
      default: return dayName.toLowerCase();
    }
  }
} 