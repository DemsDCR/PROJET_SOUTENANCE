import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

Future<void> main() async {
  // Initialisation de Firebase
  await Firebase.initializeApp();
  final firestore = FirebaseFirestore.instance;

  final snapshot = await firestore.collection('availabilities').get();
  print('Nombre de créneaux à supprimer : ${snapshot.docs.length}');
  for (final doc in snapshot.docs) {
    await firestore.collection('availabilities').doc(doc.id).delete();
    print('Supprimé : ${doc.id}');
  }
  print('Suppression terminée.');
} 