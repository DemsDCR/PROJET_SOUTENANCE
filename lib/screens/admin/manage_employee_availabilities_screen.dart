import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/user_model.dart';
import '../../models/availability_model.dart';
import '../../services/availability_service.dart';

class ManageEmployeeAvailabilitiesScreen extends StatefulWidget {
  final String companyId;

  const ManageEmployeeAvailabilitiesScreen({
    Key? key,
    required this.companyId,
  }) : super(key: key);

  @override
  State<ManageEmployeeAvailabilitiesScreen> createState() => _ManageEmployeeAvailabilitiesScreenState();
}

class _ManageEmployeeAvailabilitiesScreenState extends State<ManageEmployeeAvailabilitiesScreen> {
  final AvailabilityService _availabilityService = AvailabilityService();
  
  List<UserModel> employees = [];
  Map<String, List<AvailabilityModel>> employeeAvailabilities = {};
  bool _isLoading = true;
  String? selectedEmployeeId;
  bool _showAddForm = false;

  @override
  void initState() {
    super.initState();
    _loadEmployees();
  }

  Future<void> _loadEmployees() async {
    setState(() => _isLoading = true);
    
    try {
      // Charger les employés de la PME
      final snapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId)
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .get();

      final employeesList = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();

      setState(() {
        employees = employeesList;
        _isLoading = false;
      });

      // Charger les disponibilités pour chaque employé
      for (final employee in employeesList) {
        await _loadEmployeeAvailabilities(employee.id);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _loadEmployeeAvailabilities(String employeeId) async {
    try {
      // Utiliser le Stream au lieu de Future pour les disponibilités
      _availabilityService.getEmployeeAvailabilities(widget.companyId, employeeId).listen((snapshot) {
        if (mounted) {
          final availabilities = snapshot.docs
              .map((doc) => AvailabilityModel.fromFirestore(doc))
              .toList();
          
          setState(() {
            employeeAvailabilities[employeeId] = availabilities;
          });
        }
      });
    } catch (e) {
      print('Erreur lors du chargement des disponibilités pour $employeeId: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Gérer les disponibilités',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        backgroundColor: const Color(0xFF2196F3),
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(_showAddForm ? Icons.close : Icons.add),
            onPressed: () {
              setState(() => _showAddForm = !_showAddForm);
            },
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF7FAFC), Colors.white],
          ),
        ),
        child: Column(
          children: [
            _buildHeaderCard(),
            if (_showAddForm) _buildAddForm(),
            Expanded(child: _buildEmployeesList()),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2196F3).withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.people,
              size: 32,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Gestion des disponibilités',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Gérez les horaires de travail de vos employés',
            style: GoogleFonts.poppins(
              color: Colors.white70,
              fontSize: 14,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildAddForm() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: _AddAvailabilityForm(
        companyId: widget.companyId,
        employees: employees,
        onAvailabilityAdded: () {
          if (selectedEmployeeId != null) {
            _loadEmployeeAvailabilities(selectedEmployeeId!);
          }
        },
      ),
    );
  }

  Widget _buildEmployeesList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (employees.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'Aucun employé trouvé',
              style: GoogleFonts.poppins(
                fontSize: 18,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ajoutez des employés pour gérer leurs disponibilités',
              style: GoogleFonts.poppins(
                fontSize: 14,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: employees.length,
      itemBuilder: (context, index) {
        final employee = employees[index];
        final availabilities = employeeAvailabilities[employee.id] ?? [];
        
        return _EmployeeAvailabilityCard(
          employee: employee,
          availabilities: availabilities,
          onRefresh: () => _loadEmployeeAvailabilities(employee.id),
        );
      },
    );
  }
}

class _AddAvailabilityForm extends StatefulWidget {
  final String companyId;
  final List<UserModel> employees;
  final VoidCallback onAvailabilityAdded;

  const _AddAvailabilityForm({
    required this.companyId,
    required this.employees,
    required this.onAvailabilityAdded,
  });

  @override
  State<_AddAvailabilityForm> createState() => _AddAvailabilityFormState();
}

class _AddAvailabilityFormState extends State<_AddAvailabilityForm> {
  final _formKey = GlobalKey<FormState>();
  final AvailabilityService _availabilityService = AvailabilityService();
  
  UserModel? selectedEmployee;
  String selectedDayOfWeek = 'monday';
  TimeOfDay startTime = const TimeOfDay(hour: 9, minute: 0);
  TimeOfDay endTime = const TimeOfDay(hour: 17, minute: 0);
  bool _isLoading = false;

  final List<Map<String, String>> daysOfWeek = [
    {'value': 'monday', 'label': 'Lundi'},
    {'value': 'tuesday', 'label': 'Mardi'},
    {'value': 'wednesday', 'label': 'Mercredi'},
    {'value': 'thursday', 'label': 'Jeudi'},
    {'value': 'friday', 'label': 'Vendredi'},
    {'value': 'saturday', 'label': 'Samedi'},
    {'value': 'sunday', 'label': 'Dimanche'},
  ];

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nouvelle disponibilité',
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 20),
          
          // Sélection de l'employé
          DropdownButtonFormField<UserModel>(
            decoration: InputDecoration(
              labelText: 'Employé *',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.person, color: Color(0xFF2196F3)),
            ),
            value: selectedEmployee,
            items: widget.employees.map((employee) {
              return DropdownMenuItem(
                value: employee,
                child: Text(employee.nom),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => selectedEmployee = value);
            },
            validator: (value) {
              if (value == null) return 'Veuillez sélectionner un employé';
              return null;
            },
          ),
          
          const SizedBox(height: 20),
          
          // Sélection du jour
          DropdownButtonFormField<String>(
            decoration: InputDecoration(
              labelText: 'Jour de la semaine',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              prefixIcon: const Icon(Icons.calendar_today, color: Color(0xFF2196F3)),
            ),
            value: selectedDayOfWeek,
            items: daysOfWeek.map((day) {
              return DropdownMenuItem(
                value: day['value'],
                child: Text(day['label']!),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => selectedDayOfWeek = value!);
            },
          ),
          
          const SizedBox(height: 20),
          
          // Sélection des heures
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: startTime,
                    );
                    if (time != null) {
                      setState(() => startTime = time);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time, color: Color(0xFF2196F3)),
                        const SizedBox(width: 12),
                        Text(
                          'Début: ${startTime.format(context)}',
                          style: GoogleFonts.poppins(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              
              const SizedBox(width: 16),
              
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final time = await showTimePicker(
                      context: context,
                      initialTime: endTime,
                    );
                    if (time != null) {
                      setState(() => endTime = time);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time, color: Color(0xFF2196F3)),
                        const SizedBox(width: 12),
                        Text(
                          'Fin: ${endTime.format(context)}',
                          style: GoogleFonts.poppins(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          // Bouton d'ajout
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _canSubmit() ? _submitAvailability : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2196F3),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : Text(
                      'Ajouter',
                      style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  bool _canSubmit() {
    final startMinutes = startTime.hour * 60 + startTime.minute;
    final endMinutes = endTime.hour * 60 + endTime.minute;
    return selectedEmployee != null && endMinutes > startMinutes && !_isLoading;
  }

  Future<void> _submitAvailability() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_canSubmit()) return;

    setState(() => _isLoading = true);

    try {
      // Générer des créneaux horaires basés sur l'heure de début et de fin
      final startMinutes = startTime.hour * 60 + startTime.minute;
      final endMinutes = endTime.hour * 60 + endTime.minute;
      final intervalMinutes = 60; // Créneaux d'1 heure
      
      final timeSlots = <String>[];
      for (int minutes = startMinutes; minutes < endMinutes; minutes += intervalMinutes) {
        final hour = (minutes ~/ 60).toString().padLeft(2, '0');
        final minute = (minutes % 60).toString().padLeft(2, '0');
        timeSlots.add('$hour:$minute');
      }

      // Créer la disponibilité pour la date sélectionnée
      final selectedDate = _getDateForDayOfWeek(selectedDayOfWeek);
      
      await _availabilityService.createAvailability(
        widget.companyId,
        selectedEmployee!.id,
        {
          'date': selectedDate,
          'timeSlots': timeSlots,
        },
      );
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Disponibilité ajoutée'),
            backgroundColor: Colors.green,
          ),
        );
        
        // Réinitialiser le formulaire
        setState(() {
          selectedEmployee = null;
          selectedDayOfWeek = 'monday';
          startTime = const TimeOfDay(hour: 9, minute: 0);
          endTime = const TimeOfDay(hour: 17, minute: 0);
        });
        
        widget.onAvailabilityAdded();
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
        setState(() => _isLoading = false);
      }
    }
  }

  // Méthode pour obtenir la date du prochain jour de la semaine sélectionné
  DateTime _getDateForDayOfWeek(String dayOfWeek) {
    final now = DateTime.now();
    final days = {
      'monday': 1,
      'tuesday': 2,
      'wednesday': 3,
      'thursday': 4,
      'friday': 5,
      'saturday': 6,
      'sunday': 7,
    };
    
    final targetDay = days[dayOfWeek] ?? 1;
    final currentDay = now.weekday;
    final daysToAdd = (targetDay - currentDay + 7) % 7;
    
    return DateTime(now.year, now.month, now.day + daysToAdd);
  }
}

class _EmployeeAvailabilityCard extends StatelessWidget {
  final UserModel employee;
  final List<AvailabilityModel> availabilities;
  final VoidCallback onRefresh;

  const _EmployeeAvailabilityCard({
    required this.employee,
    required this.availabilities,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ExpansionTile(
        title: Row(
          children: [
            CircleAvatar(
              backgroundColor: const Color(0xFF2196F3),
              child: Text(
                employee.nom[0].toUpperCase(),
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    employee.nom,
                    style: GoogleFonts.poppins(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${availabilities.length} disponibilités définies',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        children: [
          if (availabilities.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Aucune disponibilité définie',
                style: GoogleFonts.poppins(
                  color: Colors.grey[500],
                  fontStyle: FontStyle.italic,
                ),
              ),
            )
          else
            ...availabilities.map((availability) => _AvailabilityItem(
              availability: availability,
              onRefresh: onRefresh,
            )),
        ],
      ),
    );
  }
}

class _AvailabilityItem extends StatelessWidget {
  final AvailabilityModel availability;
  final VoidCallback onRefresh;

  const _AvailabilityItem({
    required this.availability,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    final dayLabel = _getDayLabel(availability.date);
    
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: availability.timeSlots.isNotEmpty 
              ? Colors.green.shade100 
              : Colors.red.shade100,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          availability.timeSlots.isNotEmpty ? Icons.check : Icons.close,
          color: availability.timeSlots.isNotEmpty ? Colors.green : Colors.red,
          size: 20,
        ),
      ),
      title: Text(
        dayLabel,
        style: GoogleFonts.poppins(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        '${availability.timeSlots.length} créneaux disponibles',
        style: GoogleFonts.poppins(color: Colors.grey[600]),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              availability.timeSlots.isNotEmpty ? Icons.visibility_off : Icons.visibility,
              color: availability.timeSlots.isNotEmpty ? Colors.orange : Colors.green,
              size: 20,
            ),
            onPressed: () => _toggleAvailability(context),
          ),
          IconButton(
            icon: const Icon(Icons.delete, color: Colors.red, size: 20),
            onPressed: () => _deleteAvailability(context),
          ),
        ],
      ),
    );
  }

  String _getDayLabel(DateTime date) {
    switch (date.weekday) {
      case 1:
        return 'Lundi ${date.day}/${date.month}';
      case 2:
        return 'Mardi ${date.day}/${date.month}';
      case 3:
        return 'Mercredi ${date.day}/${date.month}';
      case 4:
        return 'Jeudi ${date.day}/${date.month}';
      case 5:
        return 'Vendredi ${date.day}/${date.month}';
      case 6:
        return 'Samedi ${date.day}/${date.month}';
      case 7:
        return 'Dimanche ${date.day}/${date.month}';
      default:
        return '${date.day}/${date.month}/${date.year}';
    }
  }

  Future<void> _toggleAvailability(BuildContext context) async {
    try {
      final availabilityService = AvailabilityService();
      
      // Toggle : vider ou remplir les créneaux
      final newTimeSlots = availability.timeSlots.isEmpty 
          ? ['09:00', '10:00', '11:00', '14:00', '15:00', '16:00'] // Créneaux par défaut
          : <String>[]; // Vider les créneaux
      
      await availabilityService.updateAvailability(
        companyId: availability.companyId,
        availabilityId: availability.id,
        timeSlots: newTimeSlots,
      );
      onRefresh();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteAvailability(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la disponibilité'),
        content: const Text(
          'Êtes-vous sûr de vouloir supprimer cette disponibilité ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        final availabilityService = AvailabilityService();
        await availabilityService.deleteAvailability(
          companyId: availability.companyId,
          availabilityId: availability.id,
        );
        onRefresh();
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Disponibilité supprimée'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Erreur: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }
}
