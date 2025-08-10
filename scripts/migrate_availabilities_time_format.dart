import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/intl.dart';

Future<void> main() async {
  await Firebase.initializeApp();
  final firestore = FirebaseFirestore.instance;
  final snapshot = await firestore.collection('availabilities').get();
  final time24 = DateFormat('HH:mm');
  final time12 = DateFormat('h:mm a');

  for (final doc in snapshot.docs) {
    final data = doc.data();
    bool needsUpdate = false;
    String? newStart;
    String? newEnd;
    String? newDate;

    // START
    final start = data['start'];
    if (start is String && !RegExp(r'^\d{2}:\d{2}$').hasMatch(start)) {
      try {
        final dt = time12.parse(start);
        newStart = time24.format(dt);
        needsUpdate = true;
      } catch (_) {
        // ignore
      }
    }
    // END
    final end = data['end'];
    if (end is String && !RegExp(r'^\d{2}:\d{2}$').hasMatch(end)) {
      try {
        final dt = time12.parse(end);
        newEnd = time24.format(dt);
        needsUpdate = true;
      } catch (_) {
        // ignore
      }
    }
    // DATE
    final date = data['date'];
    if (date != null) {
      if (date is Timestamp) {
        // Convertir Timestamp en string yyyy-MM-dd
        final dt = date.toDate();
        newDate = DateFormat('yyyy-MM-dd').format(dt);
        needsUpdate = true;
      } else if (date is String && !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
        // Essayer de parser et reformater
        try {
          DateTime dt;
          if (date.contains('/')) {
            // Format type dd/MM/yyyy
            dt = DateFormat('dd/MM/yyyy').parse(date);
          } else {
            dt = DateTime.parse(date);
          }
          newDate = DateFormat('yyyy-MM-dd').format(dt);
          needsUpdate = true;
        } catch (_) {
          // ignore
        }
      }
    }
    if (needsUpdate) {
      await doc.reference.update({
        if (newStart != null) 'start': newStart,
        if (newEnd != null) 'end': newEnd,
        if (newDate != null) 'date': newDate,
      });
      print('Updated ${doc.id}: start=$newStart, end=$newEnd, date=$newDate');
    }
  }
  print('Migration terminée.');
} 