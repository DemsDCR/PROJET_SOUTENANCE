import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/company_model.dart';
import '../../models/user_model.dart';
import '../../services/company_service.dart';
import '../../services/firestore_service.dart';

class CompanyManagementScreen extends StatefulWidget {
  final CompanyModel company;

  const CompanyManagementScreen({Key? key, required this.company}) : super(key: key);

  @override
  State<CompanyManagementScreen> createState() => _CompanyManagementScreenState();
}

class _CompanyManagementScreenState extends State<CompanyManagementScreen> {
  final CompanyService _companyService = CompanyService();
  final FirestoreService _firestoreService = FirestoreService();
  
  bool _isLoading = false;
  bool _isDataValid = false;
  String _selectedStatus = 'active';

  @override
  void initState() {
    super.initState();
    _selectedStatus = widget.company.status;
    // Validation des données de manière sûre
    _validateCompanyData();
  }

  void _validateCompanyData() {
    // Vérifier que l'entreprise a des données valides
    if (widget.company.id.isNotEmpty && widget.company.name.isNotEmpty) {
      setState(() {
        _isDataValid = true;
      });
    } else {
      setState(() {
        _isDataValid = false;
      });
    }
  }



  @override
  Widget build(BuildContext context) {
    // Attendre que les données soient validées
    if (!_isDataValid) {
      return Scaffold(
        backgroundColor: Colors.grey.shade100,
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(
                'Validation des données...',
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // En-tête avec titre et actions
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade700, Colors.blue.shade600],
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
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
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
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Gérer ${widget.company.name}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Gestion complète de l\'entreprise',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.9),
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.white),
                              onPressed: _showDeleteConfirmation,
                              tooltip: 'Supprimer l\'entreprise',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildCompanyInfoCard(),
                  const SizedBox(height: 24),
                  _buildStatusManagementCard(),
                  const SizedBox(height: 24),
                  _buildCompanyUsersSection(),
                  const SizedBox(height: 24),
                  _buildCompanyServicesSection(),
                  const SizedBox(height: 24),
                  _buildCompanyAppointmentsSection(),
                ],
              ),
            ),
    );
  }

  Widget _buildCompanyInfoCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
                children: [
                Icon(Icons.business, size: 32, color: Colors.blue[700]),
                const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                        widget.company.name,
                        style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                        widget.company.description,
                        style: TextStyle(
                          fontSize: 16,
                          color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildInfoRow(Icons.location_on, 'Adresse', widget.company.address),
            _buildInfoRow(Icons.person, 'Admin ID', widget.company.adminId),
            _buildInfoRow(
              Icons.calendar_today,
              'Créée le',
              _formatDate(widget.company.createdAt),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildStatusManagementCard() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.settings, size: 24, color: Colors.blue[700]),
                const SizedBox(width: 12),
                Text(
                  'Gestion du statut',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: _selectedStatus,
                    decoration: const InputDecoration(
                      labelText: 'Statut',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'active',
                        child: Row(
                          children: [
                            Icon(Icons.check_circle, color: Colors.green),
                            const SizedBox(width: 8),
                            const Text('Active'),
                          ],
                        ),
                      ),
                      DropdownMenuItem(
                        value: 'suspended',
                        child: Row(
                          children: [
                            Icon(Icons.pause_circle, color: Colors.orange),
                            const SizedBox(width: 8),
                            const Text('Suspendue'),
                          ],
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedStatus = value!);
                    },
                  ),
                ),
                const SizedBox(width: 16),
                ElevatedButton.icon(
                  onPressed: _isLoading ? null : _updateCompanyStatus,
                  icon: const Icon(Icons.save),
                  label: const Text('Mettre à jour'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue[700],
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyUsersSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
                    child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
                      children: [
                Icon(Icons.people, size: 24, color: Colors.blue[700]),
                const SizedBox(width: 8),
                const Text(
                  'Utilisateurs de l\'entreprise',
                  style: TextStyle(
                            fontSize: 18,
                    fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
            const SizedBox(height: 16),
            StreamBuilder<List<UserModel>>(
              stream: _companyService.getCompanyUsers(widget.company.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Text('Erreur: ${snapshot.error}');
                }

                final users = snapshot.data ?? [];

                if (users.isEmpty) {
                  return const Text('Aucun utilisateur trouvé');
                }
                
                return Column(
                  children: users.map((user) => _buildUserTile(user)).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyServicesSection() {
    return Card(
      elevation: 2,
                child: Padding(
        padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                Icon(Icons.miscellaneous_services, size: 24, color: Colors.blue[700]),
                const SizedBox(width: 8),
                const Text(
                  'Services de l\'entreprise',
                  style: TextStyle(
                                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
            StreamBuilder<List<dynamic>>(
              stream: _companyService.getCompanyServices(widget.company.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Text('Erreur: ${snapshot.error}');
                }

                final services = snapshot.data ?? [];

                if (services.isEmpty) {
                  return const Text('Aucun service trouvé');
                }

                return Column(
                  children: services.map((service) => _buildServiceTile(service)).toList(),
                );
              },
                          ),
                        ],
                      ),
      ),
    );
  }

  Widget _buildCompanyAppointmentsSection() {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
                      Row(
                        children: [
                Icon(Icons.calendar_month, size: 24, color: Colors.blue[700]),
                const SizedBox(width: 8),
                const Text(
                  'Rendez-vous de l\'entreprise',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
            StreamBuilder<List<dynamic>>(
              stream: _companyService.getCompanyAppointments(widget.company.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Text('Erreur: ${snapshot.error}');
                }

                final appointments = snapshot.data ?? [];

                if (appointments.isEmpty) {
                  return const Text('Aucun rendez-vous trouvé');
                }

                return Column(
                  children: appointments.map((appointment) => _buildAppointmentTile(appointment)).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Colors.grey[600]),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                value,
                style: const TextStyle(fontSize: 16),
                              ),
                            ],
                          ),
                        ],
                      ),
    );
  }

  Widget _buildUserTile(UserModel user) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: Colors.blue[100],
        child: Text(
          user.nom[0].toUpperCase(),
          style: TextStyle(color: Colors.blue[800]),
        ),
      ),
      title: Text(user.nom),
      subtitle: Text('${user.role} - ${user.email}'),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: _getRoleColor(user.role).withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          user.role,
          style: TextStyle(
            color: _getRoleColor(user.role),
            fontSize: 12,
            fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
  }

  Widget _buildServiceTile(Map<String, dynamic> service) {
    return ListTile(
      leading: Icon(Icons.miscellaneous_services, color: Colors.green[700]),
      title: Text(service['nom'] ?? 'Sans nom'),
      subtitle: Text(service['description'] ?? 'Aucune description'),
      trailing: Text(
        '${service['prix']?.toString() ?? '0'} FCFA',
        style: const TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 16,
        ),
      ),
    );
  }

  Widget _buildAppointmentTile(Map<String, dynamic> appointment) {
    return ListTile(
      leading: Icon(Icons.calendar_today, color: Colors.orange[700]),
      title: Text('Rendez-vous #${appointment['id'] ?? 'N/A'}'),
      subtitle: Text(appointment['statut'] ?? 'Statut inconnu'),
      trailing: Text(
        appointment['dateTime'] != null 
            ? _formatDate((appointment['dateTime'] as Timestamp).toDate())
            : 'Date non définie',
        style: const TextStyle(fontSize: 12),
      ),
    );
  }

  Color _getRoleColor(String role) {
    switch (role.toLowerCase()) {
      case 'admin':
        return Colors.red;
      case 'employee':
        return Colors.blue;
      case 'client':
        return Colors.green;
      default:
        return Colors.grey;
    }
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _updateCompanyStatus() async {
    if (_selectedStatus == widget.company.status) return;

    setState(() => _isLoading = true);

    try {
      await _companyService.updateCompanyStatus(
        widget.company.id,
        _selectedStatus,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Statut mis à jour vers $_selectedStatus'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la mise à jour: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _showDeleteConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirmer la suppression'),
        content: Text(
          'Êtes-vous sûr de vouloir supprimer l\'entreprise "${widget.company.name}" ?\n\n'
          'Cette action est irréversible et supprimera toutes les données associées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deleteCompany();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteCompany() async {
    setState(() => _isLoading = true);

    try {
      await _companyService.deleteCompany(widget.company.id);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Entreprise "${widget.company.name}" supprimée'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Retour au dashboard
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }
}
