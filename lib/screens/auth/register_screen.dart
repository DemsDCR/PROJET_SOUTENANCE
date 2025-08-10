import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:animate_do/animate_do.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../models/user_model.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({Key? key}) : super(key: key);

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nomController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  String _selectedRole = 'client';
  bool _isLoading = false;
  String? _error;

  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();

  @override
  void dispose() {
    _nomController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() {
        _error = 'Les mots de passe ne correspondent pas.';
      });
      return;
    }
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final userCredential = await _authService.createUserWithEmailAndPassword(
        _emailController.text.trim(),
        _passwordController.text.trim(),
      );
      final user = userCredential.user;
      if (user != null) {
        final userModel = UserModel(
          id: user.uid,
          nom: _nomController.text.trim(),
          email: _emailController.text.trim(),
          role: _selectedRole,
        );
        await _firestoreService.createUser(userModel);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Compte créé avec succès !'), backgroundColor: Colors.green),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
        );
      }
    } on FirebaseAuthException catch (e) {
      String errorMessage = 'Erreur lors de l\'inscription';
      if (e.code == 'weak-password') errorMessage = 'Le mot de passe est trop faible.';
      if (e.code == 'email-already-in-use') errorMessage = 'Cet email est déjà utilisé.';
      if (e.code == 'invalid-email') errorMessage = 'Format d\'email invalide.';
      setState(() {
        _error = errorMessage;
      });
    } catch (e) {
      setState(() {
        _error = 'Erreur inattendue. Veuillez réessayer.';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.blue),
      prefixIcon: Icon(icon, color: Colors.blue),
      filled: true,
      fillColor: Colors.blue.shade50,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF1976D2), Color(0xFF42A5F5)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: FadeInUp(
              duration: const Duration(milliseconds: 100),
              child: Card(
                elevation: 12,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text( 'Inscription',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black),
                        ),
                        const SizedBox(height: 20),
                        FadeInDown(
                          delay: const Duration(milliseconds: 200),
                          child: Icon(
                            Icons.person_add_alt_1,
                            size: 80,
                            color: Colors.blue[800],
                          ),
                        ),
                        const SizedBox(height: 20),

                        if (_error != null)
                          FadeIn(
                            delay: const Duration(milliseconds: 300),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: Colors.red.shade100,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _error!,
                                style: TextStyle(color: Colors.red.shade900),
                              ),
                            ),
                          ),

                        FadeInRight(
                          delay: const Duration(milliseconds: 400),
                          child: TextFormField(
                            controller: _nomController,
                            decoration: _inputDecoration('Nom', Icons.person),
                            validator: (value) => value == null || value.trim().isEmpty
                                ? 'Veuillez entrer votre nom'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 16),

                        FadeInRight(
                          delay: const Duration(milliseconds: 500),
                          child: TextFormField(
                            controller: _emailController,
                            decoration: _inputDecoration('Email', Icons.email),
                            keyboardType: TextInputType.emailAddress,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Veuillez entrer votre email';
                              }
                              if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}')
                                  .hasMatch(value.trim())) {
                                return 'Email invalide';
                              }
                              return null;
                            },
                          ),
                        ),
                        const SizedBox(height: 16),

                        FadeInRight(
                          delay: const Duration(milliseconds: 600),
                          child: DropdownButtonFormField<String>(
                            value: _selectedRole,
                            decoration: _inputDecoration('Rôle', Icons.work),
                            items: const [
                              DropdownMenuItem(value: 'client', child: Text('Client')),
                              DropdownMenuItem(value: 'employee', child: Text('Employé')),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() {
                                  _selectedRole = value;
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(height: 16),

                        FadeInRight(
                          delay: const Duration(milliseconds: 700),
                          child: TextFormField(
                            controller: _passwordController,
                            decoration: _inputDecoration('Mot de passe', Icons.lock),
                            obscureText: true,
                            validator: (value) => value == null || value.length < 6
                                ? 'Le mot de passe doit contenir au moins 6 caractères'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 16),

                        FadeInRight(
                          delay: const Duration(milliseconds: 800),
                          child: TextFormField(
                            controller: _confirmPasswordController,
                            decoration: _inputDecoration('Confirmer le mot de passe', Icons.lock_outline),
                            obscureText: true,
                            validator: (value) => value == null || value.isEmpty
                                ? 'Veuillez confirmer le mot de passe'
                                : null,
                          ),
                        ),
                        const SizedBox(height: 24),

                        FadeInUp(
                          delay: const Duration(milliseconds: 900),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue[800],
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              onPressed: _isLoading ? null : _register,
                              child: _isLoading
                                  ? const CircularProgressIndicator(color: Colors.white)
                                  : const Text(
                                      'S\'inscrire',
                                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        FadeIn(
                          delay: const Duration(milliseconds: 1000),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text('Déjà un compte ?'),
                              TextButton(
                                onPressed: () => Navigator.pushReplacement(
                                  context,
                                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                                ),
                                child: const Text(
                                  'Se connecter',
                                  style: TextStyle(color: Colors.blue),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
