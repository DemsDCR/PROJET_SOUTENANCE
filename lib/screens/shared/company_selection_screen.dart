import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/company_model.dart';
import '../../services/company_service.dart';
import '../../services/auth_service.dart';
import '../client/client_home_screen.dart';
import '../employee/employee_home_screen.dart';

class CompanySelectionScreen extends StatefulWidget {
  final String userRole; // 'client' ou 'employee'

  const CompanySelectionScreen({
    Key? key,
    required this.userRole,
  }) : super(key: key);

  @override
  State<CompanySelectionScreen> createState() => _CompanySelectionScreenState();
}

class _CompanySelectionScreenState extends State<CompanySelectionScreen> {
  final CompanyService _companyService = CompanyService();
  final AuthService _authService = AuthService();
  
  bool _isLoading = false;
  CompanyModel? _selectedCompany;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Choisir une entreprise'),
        backgroundColor: Colors.blue[800],
        foregroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeader(),
                Expanded(
                  child: _buildCompanyList(),
                ),
                if (_selectedCompany != null) _buildContinueButton(),
              ],
            ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
            Colors.blue[700]!,
            Colors.blue[900]!,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                          ),
                          child: Column(
                            children: [
          Icon(
            widget.userRole == 'client' ? Icons.person : Icons.work,
            size: 48,
                                  color: Colors.white,
                                ),
          const SizedBox(height: 16),
                              Text(
            widget.userRole == 'client' 
                ? 'Choisissez une entreprise'
                : 'Rejoignez une entreprise',
            style: const TextStyle(
                                  color: Colors.white,
              fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
          const SizedBox(height: 8),
                              Text(
            widget.userRole == 'client'
                ? 'Sélectionnez l\'entreprise dont vous souhaitez voir les services'
                : 'Choisissez l\'entreprise où vous souhaitez travailler',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
                                  fontSize: 16,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
    );
  }

  Widget _buildCompanyList() {
    return StreamBuilder<List<CompanyModel>>(
      stream: _companyService.getAllCompanies(),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
                            }
                            
                            if (snapshot.hasError) {
                              return Center(
                                child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.error_outline, size: 64, color: Colors.red[300]),
                                    const SizedBox(height: 16),
                                    Text(
                  'Erreur: ${snapshot.error}',
                  style: const TextStyle(fontSize: 16),
                  textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              );
                            }
                            
        final companies = snapshot.data ?? [];
                            
                            if (companies.isEmpty) {
                              return Center(
                                child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.business_outlined, size: 64, color: Colors.grey[400]),
                                    const SizedBox(height: 16),
                const Text(
                  'Aucune entreprise disponible',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                                    ),
                                    const SizedBox(height: 8),
                const Text(
                  'Aucune entreprise n\'est actuellement active sur la plateforme',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                  textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              );
                            }
                            
        // Filtrer seulement les entreprises actives
        final activeCompanies = companies.where((c) => c.status == 'active').toList();

        if (activeCompanies.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.pause_circle_outline, size: 64, color: Colors.orange[400]),
                const SizedBox(height: 16),
                const Text(
                  'Aucune entreprise active',
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Toutes les entreprises sont actuellement suspendues',
                  style: TextStyle(fontSize: 14, color: Colors.grey),
                  textAlign: TextAlign.center,
                                            ),
                                          ],
                                        ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: activeCompanies.length,
          itemBuilder: (context, index) {
            final company = activeCompanies[index];
            return _buildCompanyCard(company);
          },
        );
      },
    );
  }

  Widget _buildCompanyCard(CompanyModel company) {
    final isSelected = _selectedCompany?.id == company.id;
    
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: isSelected ? 4 : 2,
      shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(16),
        side: isSelected 
            ? BorderSide(color: Colors.blue[700]!, width: 2)
            : BorderSide.none,
      ),
                                          child: InkWell(
                                            onTap: () {
                                              setState(() {
                                                _selectedCompany = company;
                                              });
                                            },
        borderRadius: BorderRadius.circular(16),
        child: Container(
                                              padding: const EdgeInsets.all(20),
                                                    decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: isSelected ? Colors.blue[50] : Colors.white,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                                                  Container(
                                                    padding: const EdgeInsets.all(12),
                                                    decoration: BoxDecoration(
                      color: isSelected ? Colors.blue[100] : Colors.grey[100],
                                                      borderRadius: BorderRadius.circular(12),
                                                    ),
                                                    child: Icon(
                      Icons.business,
                      color: isSelected ? Colors.blue[700] : Colors.grey[600],
                                                      size: 24,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 16),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          company.name,
                          style: TextStyle(
                                                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.blue[800] : Colors.black87,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          company.description,
                          style: TextStyle(
                                                            fontSize: 14,
                            color: isSelected ? Colors.blue[600] : Colors.grey[600],
                                                          ),
                                                          maxLines: 2,
                                                          overflow: TextOverflow.ellipsis,
                                                        ),
                      ],
                    ),
                  ),
                  if (isSelected)
                    Icon(
                      Icons.check_circle,
                      color: Colors.blue[700],
                      size: 24,
                    ),
                ],
              ),
              const SizedBox(height: 16),
                                                        Row(
                                                          children: [
                                                            Icon(
                    Icons.location_on,
                                                              size: 16,
                    color: isSelected ? Colors.blue[600] : Colors.grey[600],
                                                            ),
                                                            const SizedBox(width: 4),
                                                            Expanded(
                                                              child: Text(
                                                                company.address,
                      style: TextStyle(
                                                                  fontSize: 12,
                        color: isSelected ? Colors.blue[600] : Colors.grey[600],
                                                                ),
                      maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                              ),
                                                            ),
                                                          ],
                                                        ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 16,
                    color: isSelected ? Colors.blue[600] : Colors.grey[600],
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Créée le ${_formatDate(company.createdAt)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? Colors.blue[600] : Colors.grey[600],
                                                    ),
                                                  ),
                                                ],
                                              ),
            ],
                                          ),
                                        ),
                                      ),
                                    );
  }

  Widget _buildContinueButton() {
    if (_selectedCompany == null) return const SizedBox.shrink();
    
    return Container(
      padding: const EdgeInsets.all(24),
      child: SizedBox(
                          width: double.infinity,
                          height: 56,
                          child: ElevatedButton(
          onPressed: _isLoading ? null : _continueWithCompany,
                            style: ElevatedButton.styleFrom(
            backgroundColor: Colors.blue[700],
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
            elevation: 4,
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
                                : Text(
                  widget.userRole == 'client'
                      ? 'Voir les services de ${_selectedCompany!.name}'
                      : 'Rejoindre ${_selectedCompany!.name}',
                  style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                  textAlign: TextAlign.center,
                                  ),
                          ),
                        ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _continueWithCompany() async {
    if (_selectedCompany == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print(' Début du processus de continuation avec la PME: ${_selectedCompany!.name}');
      
      if (widget.userRole == 'employee') {
        print('👷 Ajout de l\'employé à la PME...');
        // Pour les employés : les ajouter à la collection users de la PME
        await _addEmployeeToCompany(_selectedCompany!.id);
        print(' Employé ajouté avec succès à la PME');
      }
      
      print(' Mise à jour du companyId de l\'utilisateur...');
      // Mettre à jour l'utilisateur avec le companyId
      await _authService.updateUserCompanyId(_selectedCompany!.id);
      print(' CompanyId mis à jour avec succès');

      if (mounted) {
        print(' Redirection vers l\'écran approprié...');
        // Rediriger vers l'écran approprié selon le rôle
        if (widget.userRole == 'client') {
          print('👤 Redirection vers ClientHomeScreen');
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) => ClientHomeScreen(
                selectedCompanyId: _selectedCompany!.id, 
                selectedCompanyName: _selectedCompany!.name,
              ),
            ),
            (route) => false,
          );
        } else if (widget.userRole == 'employee') {
          print('👷 Redirection vers EmployeeHomeScreen');
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(
              builder: (context) => EmployeeHomeScreen(),
            ),
            (route) => false,
          );
        }
        print(' Redirection effectuée avec succès');
      }
    } catch (e) {
      print(' Erreur lors de la continuation: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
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

  /// Ajouter l'employé à la collection users de la PME sélectionnée
  Future<void> _addEmployeeToCompany(String companyId) async {
    try {
      print(' Début de l\'ajout de l\'employé à la PME $companyId');
      
      final currentUser = _authService.currentUser;
      if (currentUser == null) {
        throw Exception('Utilisateur non connecté');
      }
      print(' Utilisateur connecté: ${currentUser.uid}');

      print(' Récupération des informations utilisateur...');
      // Récupérer les informations de l'utilisateur depuis la collection principale
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      if (!userDoc.exists) {
        throw Exception('Profil utilisateur non trouvé');
      }
      print(' Profil utilisateur récupéré');

      final userData = userDoc.data()!;
      print('📋 Données utilisateur: nom=${userData['nom']}, email=${userData['email']}');
      
      print(' Création du profil employé dans la PME...');
      // Créer le profil employé dans la PME
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .doc(currentUser.uid)
          .set({
        'nom': userData['nom'] ?? '',
        'email': userData['email'] ?? '',
        'role': 'employee',
        'companyId': companyId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'specialite': userData['specialite'] ?? 'Expert',
        'isActive': true,
      });

      print(' Employé ajouté avec succès à la PME $companyId');
    } catch (e) {
      print(' Erreur lors de l\'ajout de l\'employé à la PME: $e');
      rethrow;
    }
  }
}
