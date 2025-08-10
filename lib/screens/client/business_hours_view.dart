import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class BusinessHoursView extends StatelessWidget {
  const BusinessHoursView({Key? key}) : super(key: key);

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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('horaires_pme').snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Text(
                'Aucun horaire déclaré.',
                style: GoogleFonts.poppins(fontSize: 16, color: Colors.grey[600]),
              ),
            );
          }
          // Trie les horaires selon l'ordre des jours
          final horaires = snapshot.data!.docs
              .map((doc) => doc.data() as Map<String, dynamic>)
              .toList();
          horaires.sort((a, b) =>
              daysOrder.indexOf(a['jour'] ?? '') - daysOrder.indexOf(b['jour'] ?? ''));

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ...horaires.map((data) {
                final jour = (data['jour'] ?? 'Jour').toString();
                final ouverture = (data['open'] ?? '').toString();
                final fermeture = (data['close'] ?? '').toString();
                final isClosed = (ouverture.isEmpty || fermeture.isEmpty || ouverture == fermeture);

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
} 