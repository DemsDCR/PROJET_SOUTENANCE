import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../models/availability_model.dart';
import '../../services/availability_service.dart';
import '../../services/auth_service.dart';

class EmployeeAvailabilityScreen extends StatefulWidget {
  final String companyId;

  const EmployeeAvailabilityScreen({
    Key? key,
    required this.companyId,
  }) : super(key: key);

  @override
  State<EmployeeAvailabilityScreen> createState() => _EmployeeAvailabilityScreenState();
}

class _EmployeeAvailabilityScreenState extends State<EmployeeAvailabilityScreen> {
  final AvailabilityService _availabilityService = AvailabilityService();
  final AuthService _authService = AuthService();
  
  List<AvailabilityModel> availabilities = [];
  bool _isLoading = true;
  bool _showAddForm = false;

  @override
  void initState() {
    super.initState();
    _loadAvailabilities();
  }

  Future<void> _loadAvailabilities() async {
    setState(() => _isLoading = true);
    
    try {
      final user = _authService.currentUser;
      if (user != null) {
        print(' Chargement des disponibilités pour l\'employé ${user.uid} dans l\'entreprise ${widget.companyId}');
        
        // Utiliser le Stream pour les disponibilités
        _availabilityService.getEmployeeAvailabilities(widget.companyId, user.uid).listen((snapshot) {
          if (mounted) {
            try {
              final userAvailabilities = snapshot.docs
                  .map((doc) => AvailabilityModel.fromFirestore(doc))
                  .where((availability) => availability.timeSlots.isNotEmpty) // Filtrer seulement les créneaux avec des slots
                  .toList();
              
              print(' ${userAvailabilities.length} disponibilités chargées');
              
              // Trier côté client pour éviter le problème d'index Firestore
              userAvailabilities.sort((a, b) => a.date.compareTo(b.date));
              
              setState(() {
                availabilities = userAvailabilities;
                _isLoading = false;
              });
            } catch (e) {
              print(' Erreur lors du traitement des disponibilités: $e');
              setState(() => _isLoading = false);
            }
          }
        }, onError: (error) {
          print(' Erreur lors de l\'écoute des disponibilités: $error');
          if (mounted) {
            setState(() => _isLoading = false);
          }
        });
      }
    } catch (e) {
      print(' Erreur lors du chargement des disponibilités: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Mes disponibilités',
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
            Expanded(child: _buildAvailabilitiesList()),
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
              Icons.schedule,
              size: 32,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Gérer mes disponibilités',
            style: GoogleFonts.poppins(
              color: Colors.white,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Définissez vos horaires de travail pour chaque jour de la semaine',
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
        onAvailabilityAdded: _loadAvailabilities,
      ),
    );
  }

  Widget _buildAvailabilitiesList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (availabilities.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.schedule_outlined,
              size: 64,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              'Aucune disponibilité définie',
              style: GoogleFonts.poppins(
                fontSize: 18,
                color: Colors.grey[600],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Ajoutez vos horaires de travail',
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
      itemCount: availabilities.length,
      itemBuilder: (context, index) {
        final availability = availabilities[index];
        return _AvailabilityCard(
          availability: availability,
          onEdit: () => _editAvailability(availability),
          onDelete: () => _deleteAvailability(availability),
          onToggle: () => _toggleAvailability(availability),
        );
      },
    );
  }

  Future<void> _editAvailability(AvailabilityModel availability) async {
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => _EditAvailabilityDialog(availability: availability),
    );

    if (result != null) {
      try {
        final user = _authService.currentUser;
        if (user != null) {
          await _availabilityService.updateAvailabilityWithEmployeeId(
            companyId: availability.companyId,
            employeeId: user.uid,
            availabilityId: availability.id,
            timeSlots: result['timeSlots'] as List<String>,
          );
          _loadAvailabilities();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Disponibilité mise à jour'),
                backgroundColor: Colors.green,
              ),
            );
          }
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
      }
    }
  }

  Future<void> _deleteAvailability(AvailabilityModel availability) async {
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
        final user = _authService.currentUser;
        if (user != null) {
          // Utiliser la nouvelle méthode multi-PME
          await _availabilityService.deleteAvailabilityWithEmployeeId(
            companyId: availability.companyId,
            employeeId: user.uid,
            availabilityId: availability.id,
          );
          _loadAvailabilities();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Disponibilité supprimée'),
                backgroundColor: Colors.green,
              ),
            );
          }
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
      }
    }
  }

  Future<void> _toggleAvailability(AvailabilityModel availability) async {
    try {
      final user = _authService.currentUser;
      if (user != null) {
        // Toggle : vider ou remplir les créneaux
        final newTimeSlots = availability.timeSlots.isEmpty 
            ? ['09:00', '10:00', '11:00', '14:00', '15:00', '16:00'] // Créneaux par défaut
            : <String>[]; // Vider les créneaux
        
        await _availabilityService.updateAvailabilityWithEmployeeId(
          companyId: availability.companyId,
          employeeId: user.uid,
          availabilityId: availability.id,
          timeSlots: newTimeSlots,
        );
        _loadAvailabilities();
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
    }
  }
}

class _AddAvailabilityForm extends StatefulWidget {
  final String companyId;
  final VoidCallback onAvailabilityAdded;

  const _AddAvailabilityForm({
    required this.companyId,
    required this.onAvailabilityAdded,
  });

  @override
  State<_AddAvailabilityForm> createState() => _AddAvailabilityFormState();
}

class _AddAvailabilityFormState extends State<_AddAvailabilityForm> {
  final _formKey = GlobalKey<FormState>();
  final AvailabilityService _availabilityService = AvailabilityService();
  final AuthService _authService = AuthService();
  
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
    return endMinutes > startMinutes && !_isLoading;
  }

  Future<void> _submitAvailability() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_canSubmit()) return;

    setState(() => _isLoading = true);

    try {
      final user = _authService.currentUser;
      if (user == null) throw Exception('Utilisateur non connecté');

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
      
      final availabilityData = {
        'date': selectedDate,
        'startTime': '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}',
        'endTime': '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}',
        'timeSlots': timeSlots,
        'dayOfWeek': selectedDayOfWeek,
        'isAvailable': true,
      };
      
      await _availabilityService.createAvailability(
        widget.companyId,
        user.uid,
        availabilityData,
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

class _AvailabilityCard extends StatelessWidget {
  final AvailabilityModel availability;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggle;

  const _AvailabilityCard({
    required this.availability,
    required this.onEdit,
    required this.onDelete,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final dayLabel = _getDayLabel(availability.date);
    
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
      child: ListTile(
        contentPadding: const EdgeInsets.all(20),
        leading: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: availability.timeSlots.isNotEmpty 
                ? Colors.green.shade100 
                : Colors.red.shade100,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            availability.timeSlots.isNotEmpty ? Icons.check : Icons.close,
            color: availability.timeSlots.isNotEmpty ? Colors.green : Colors.red,
          ),
        ),
        title: Text(
          dayLabel,
          style: GoogleFonts.poppins(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Text(
          '${availability.timeSlots.length} créneaux disponibles',
          style: GoogleFonts.poppins(
            fontSize: 16,
            color: Colors.grey[600],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              icon: Icon(
                availability.timeSlots.isNotEmpty ? Icons.visibility_off : Icons.visibility,
                color: availability.timeSlots.isNotEmpty ? Colors.orange : Colors.green,
              ),
              onPressed: onToggle,
            ),
            IconButton(
              icon: const Icon(Icons.edit, color: Color(0xFF2196F3)),
              onPressed: onEdit,
            ),
            IconButton(
              icon: const Icon(Icons.delete, color: Colors.red),
              onPressed: onDelete,
            ),
          ],
        ),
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
}

class _EditAvailabilityDialog extends StatefulWidget {
  final AvailabilityModel availability;

  const _EditAvailabilityDialog({required this.availability});

  @override
  State<_EditAvailabilityDialog> createState() => _EditAvailabilityDialogState();
}

class _EditAvailabilityDialogState extends State<_EditAvailabilityDialog> {
  late String selectedDayOfWeek;
  late TimeOfDay startTime;
  late TimeOfDay endTime;

  @override
  void initState() {
    super.initState();
    // Utiliser la date pour déterminer le jour de la semaine
    final date = widget.availability.date;
    final weekday = date.weekday;
    
    // Convertir le numéro du jour en string
    final dayMap = {
      1: 'monday',
      2: 'tuesday', 
      3: 'wednesday',
      4: 'thursday',
      5: 'friday',
      6: 'saturday',
      7: 'sunday',
    };
    selectedDayOfWeek = dayMap[weekday] ?? 'monday';
    
    // Utiliser le premier et dernier créneau pour les heures
    if (widget.availability.timeSlots.isNotEmpty) {
      final firstSlot = widget.availability.timeSlots.first;
      final lastSlot = widget.availability.timeSlots.last;
      
      final startParts = firstSlot.split(':');
      startTime = TimeOfDay(
        hour: int.parse(startParts[0]),
        minute: int.parse(startParts[1]),
      );
      
      final endParts = lastSlot.split(':');
      endTime = TimeOfDay(
        hour: int.parse(endParts[0]),
        minute: int.parse(endParts[1]),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Modifier la disponibilité'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Sélection du jour
          DropdownButtonFormField<String>(
            decoration: const InputDecoration(labelText: 'Jour'),
            value: selectedDayOfWeek,
            items: [
              {'value': 'monday', 'label': 'Lundi'},
              {'value': 'tuesday', 'label': 'Mardi'},
              {'value': 'wednesday', 'label': 'Mercredi'},
              {'value': 'thursday', 'label': 'Jeudi'},
              {'value': 'friday', 'label': 'Vendredi'},
              {'value': 'saturday', 'label': 'Samedi'},
              {'value': 'sunday', 'label': 'Dimanche'},
            ].map((day) {
              return DropdownMenuItem(
                value: day['value'],
                child: Text(day['label']!),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => selectedDayOfWeek = value!);
            },
          ),
          
          const SizedBox(height: 16),
          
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
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Début: ${startTime.format(context)}'),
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
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text('Fin: ${endTime.format(context)}'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () {
            // Générer les nouveaux créneaux horaires
            final startMinutes = startTime.hour * 60 + startTime.minute;
            final endMinutes = endTime.hour * 60 + endTime.minute;
            final intervalMinutes = 60; // Créneaux d'1 heure
            
            final timeSlots = <String>[];
            for (int minutes = startMinutes; minutes < endMinutes; minutes += intervalMinutes) {
              final hour = (minutes ~/ 60).toString().padLeft(2, '0');
              final minute = (minutes % 60).toString().padLeft(2, '0');
              timeSlots.add('$hour:$minute');
            }
            
            Navigator.pop(context, {'timeSlots': timeSlots});
          },
          child: Text('Sauvegarder'),
        ),
      ],
    );
  }
}
