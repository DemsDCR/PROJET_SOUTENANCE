import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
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
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.blue[800],
        centerTitle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
        ),
        title: Text(
          "Sélection PME",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            fontSize: 20,
            color: Colors.blue[800],
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildCompanyList()),
              ],
            ),
      floatingActionButton: _selectedCompany != null
          ? FloatingActionButton.extended(
              onPressed: _isLoading ? null : _continueWithCompany,
              backgroundColor: Colors.blue[700],
              icon: const Icon(Icons.arrow_forward, color: Colors.white),
              label: Text(
                widget.userRole == 'client'
                    ? 'Voir ${_selectedCompany!.name}'
                    : 'Rejoindre ${_selectedCompany!.name}',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          : null,
    );
  }
  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade600, Colors.blue.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius:
            const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white.withOpacity(0.15),
            child: Icon(
              widget.userRole == 'client' ? Icons.person : Icons.work,
              size: 36,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            widget.userRole == 'client'
                ? 'Choisissez une entreprise'
                : 'Rejoignez une entreprise',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 6),
          Text(
            widget.userRole == 'client'
                ? "Sélectionnez l'entreprise dont vous voulez voir les services"
                : "Choisissez l'entreprise où vous souhaitez travailler",
            style: GoogleFonts.poppins(
              color: Colors.white.withOpacity(0.9),
              fontSize: 14,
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
          return _buildEmptyState(
              icon: Icons.error_outline,
              title: 'Erreur de chargement',
              subtitle: '${snapshot.error}');
        }

        final companies = snapshot.data ?? [];
        final activeCompanies =
            companies.where((c) => c.status == 'active').toList();

        if (companies.isEmpty) {
          return _buildEmptyState(
            icon: Icons.business_outlined,
            title: 'Aucune entreprise disponible',
            subtitle: "Aucune entreprise n'est actuellement active",
          );
        }

        if (activeCompanies.isEmpty) {
          return _buildEmptyState(
            icon: Icons.pause_circle_outline,
            title: 'Aucune entreprise active',
            subtitle: 'Toutes les entreprises sont suspendues',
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
  Widget _buildEmptyState(
      {required IconData icon,
      required String title,
      required String subtitle}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey[400]),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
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

  Widget _buildCompanyCard(CompanyModel company) {
    final isSelected = _selectedCompany?.id == company.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: isSelected ? 6 : 2,
      shadowColor: Colors.blue.withOpacity(0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: isSelected
            ? BorderSide(color: Colors.blue.shade600, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => setState(() => _selectedCompany = company),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor:
                        isSelected ? Colors.blue[50] : Colors.grey[100],
                    child: Icon(
                      Icons.business,
                      color: isSelected ? Colors.blue[700] : Colors.grey[600],
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      company.name,
                      style: GoogleFonts.poppins(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color:
                            isSelected ? Colors.blue[800] : Colors.black87,
                      ),
                    ),
                  ),
                  if (isSelected)
                    Icon(Icons.check_circle,
                        color: Colors.blue[700], size: 28),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                company.description,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  color: isSelected ? Colors.blue[600] : Colors.grey[700],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.location_on,
                      size: 16,
                      color: isSelected ? Colors.blue[600] : Colors.grey[500]),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      company.address,
                      style: GoogleFonts.poppins(
                        fontSize: 13,
                        color:
                            isSelected ? Colors.blue[600] : Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.calendar_today,
                      size: 16,
                      color: isSelected ? Colors.blue[600] : Colors.grey[500]),
                  const SizedBox(width: 4),
                  Text(
                    'Créée le ${_formatDate(company.createdAt)}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color:
                          isSelected ? Colors.blue[600] : Colors.grey[600],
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
  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _continueWithCompany() async {
    if (_selectedCompany == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print(
          ' Début du processus de continuation avec la PME: ${_selectedCompany!.name}');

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
      print(
          '📋 Données utilisateur: nom=${userData['nom']}, email=${userData['email']}');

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
