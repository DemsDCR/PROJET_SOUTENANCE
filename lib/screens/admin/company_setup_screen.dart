import 'package:flutter/material.dart';
import 'package:rende_vous/models/user_model.dart';
import '../../models/company_model.dart';
import '../../services/company_service.dart';
import '../../services/auth_service.dart';
import '../admin/admin_dashboard_screen.dart';

class CompanySetupScreen extends StatefulWidget {
  const CompanySetupScreen({Key? key}) : super(key: key);

  @override
  State<CompanySetupScreen> createState() => _CompanySetupScreenState();
}

class _CompanySetupScreenState extends State<CompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _addressController = TextEditingController();
  
  final CompanyService _companyService = CompanyService();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Créer votre entreprise'),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 32),
                    _buildCompanyForm(),
                    const SizedBox(height: 32),
                    _buildSubmitButton(),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
          padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                Colors.blue[700]!,
                Colors.blue[900]!,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
            borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                color: Colors.blue.withOpacity(0.3),
                                  blurRadius: 20,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
          child: Row(
                              children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                                  child: const Icon(
                  Icons.business,
                                    color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bienvenue !',
                      style: TextStyle(
                                    color: Colors.white,
                        fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                    const SizedBox(height: 4),
                                Text(
                      'Créez votre entreprise pour commencer',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                                    fontSize: 16,
                                  ),
                    ),
                  ],
                ),
                                ),
                              ],
                            ),
                          ),
        const SizedBox(height: 16),
        const Text(
                            'Informations de l\'entreprise',
          style: TextStyle(
            fontSize: 20,
                              fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Remplissez les informations ci-dessous pour créer votre entreprise. '
          'Vous pourrez les modifier plus tard depuis votre tableau de bord.',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
            height: 1.5,
          ),
        ),
      ],
    );
  }

  Widget _buildCompanyForm() {
    return Column(
      children: [
        _buildTextField(
                            controller: _nameController,
          label: 'Nom de l\'entreprise',
          hint: 'Ex: Cabinet Médical Martin',
          icon: Icons.business,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Le nom de l\'entreprise est requis';
                              }
                              if (value.trim().length < 3) {
                                return 'Le nom doit contenir au moins 3 caractères';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
        _buildTextField(
                            controller: _descriptionController,
          label: 'Description',
          hint: 'Décrivez brièvement votre activité',
          icon: Icons.description,
                            maxLines: 3,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'La description est requise';
                              }
                              if (value.trim().length < 10) {
                                return 'La description doit contenir au moins 10 caractères';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 20),
        _buildTextField(
                            controller: _addressController,
          label: 'Adresse',
          hint: 'Ex: 123 Rue de la Paix, 75001 Paris',
          icon: Icons.location_on,
          maxLines: 2,
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'L\'adresse est requise';
                              }
            if (value.trim().length < 10) {
              return 'L\'adresse doit contenir au moins 10 caractères';
                              }
                              return null;
                            },
                          ),
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        const SizedBox(height: 8),
                          TextFormField(
          controller: controller,
          maxLines: maxLines,
          validator: validator,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey[400]),
            prefixIcon: Icon(icon, color: Colors.blue[700]),
            filled: true,
            fillColor: Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.blue[700]!, width: 2),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.red[400]!, width: 2),
            ),
            focusedErrorBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: Colors.red[400]!, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
                                      ),
                                    ),
                                  ),
                                ],
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
                            width: double.infinity,
                            height: 56,
                            child: ElevatedButton(
        onPressed: _isLoading ? null : _createCompany,
                              style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue[700],
                                foregroundColor: Colors.white,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
          elevation: 4,
          shadowColor: Colors.blue.withOpacity(0.4),
                              ),
                              child: _isLoading
                                  ? const SizedBox(
                height: 24,
                width: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
            : const Text(
                'Créer l\'entreprise',
                style: TextStyle(
                  fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
      ),
    );
  }

  Future<void> _createCompany() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Récupérer l'utilisateur actuel
      final currentUser = _authService.currentUser;
      if (currentUser == null) {
        throw Exception('Utilisateur non connecté');
      }

      // Créer l'entreprise
      final company = CompanyModel(
        id: '', // Sera généré par Firestore
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
        address: _addressController.text.trim(),
        adminId: currentUser.uid,
        createdAt: DateTime.now(),
        status: 'pending',
      );

      final companyId = await _companyService.createCompany(company);

      // Ajouter l'utilisateur à l'entreprise
      final userModel = UserModel(
        id: currentUser.uid,
        nom: currentUser.displayName ?? 'Admin',
        email: currentUser.email ?? '',
        role: 'admin',
        
      );

      await _companyService.addUserToCompany(companyId, userModel);

      // Mettre à jour l'utilisateur dans la collection globale
      await _authService.updateUserCompanyId(companyId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Entreprise créée et en attente de confirmation par le super admin.'),
            backgroundColor: Colors.green,
          ),
        );

        // Rediriger vers le dashboard admin
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(
            builder: (context) => const AdminDashboardScreen(),
          ),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
