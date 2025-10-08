import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../employee/employee_home_screen.dart';

class ChangePasswordScreen extends StatefulWidget {
  final String userId;
  const ChangePasswordScreen({Key? key, required this.userId}) : super(key: key);

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  bool _loading = false;

  Future<void> _updatePassword() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _loading = true);
    try {
      await FirebaseAuth.instance.currentUser!
          .updatePassword(_passwordController.text.trim());

      await FirebaseFirestore.instance.collection('users').doc(widget.userId).update({
        'mustChangePassword': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      // Essayer aussi de mettre à jour le document côté entreprise si companyId est connu
      try {
        final global = await FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
        final companyId = global.data()?['companyId'] as String?;
        if (companyId != null && companyId.isNotEmpty) {
          await FirebaseFirestore.instance
              .collection('companies')
              .doc(companyId)
              .collection('users')
              .doc(widget.userId)
              .update({
            'mustChangePassword': false,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      } catch (_) {}

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Mot de passe changé avec succès ')),
      );

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const EmployeeHomeScreen()),
      );
    } catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Erreur : $e')));
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Changer votre mot de passe')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const Text(
                'Pour votre sécurité, veuillez changer votre mot de passe avant de continuer.',
                style: TextStyle(fontSize: 16),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Nouveau mot de passe'),
                validator: (v) =>
                    v != null && v.length >= 6 ? null : '6 caractères minimum',
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _loading ? null : _updatePassword,
                child: _loading
                    ? const CircularProgressIndicator()
                    : const Text('Confirmer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
