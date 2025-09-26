import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/appointment_model.dart';
import '../../models/service_model.dart';
import '../../models/user_model.dart';
import 'package:intl/intl.dart';
import '../../services/multi_pme_data_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class ClientAppointmentsScreen extends StatefulWidget {
  final String companyId;
  final String clientId;
  
  const ClientAppointmentsScreen({
    super.key,
    required this.companyId,
    required this.clientId,
  });

  @override
  State<ClientAppointmentsScreen> createState() => _ClientAppointmentsScreenState();
}

class _ClientAppointmentsScreenState extends State<ClientAppointmentsScreen> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;
  
  final MultiPmeDataService _dataService = MultiPmeDataService();
  
  List<AppointmentModel> allAppointments = [];
  List<AppointmentModel> filteredAppointments = [];
  List<ServiceModel> services = [];
  List<UserModel> employees = [];
  
  String selectedStatus = 'Tous';
  String selectedDateFilter = 'Tous';
  DateTime? selectedDate;
  bool isLoading = true;
  
  final List<String> statusOptions = ['Tous', 'En attente', 'Confirmé', 'Annulé', 'Terminé'];
  final List<String> dateFilterOptions = ['Tous', 'Aujourd\'hui', 'Cette semaine', 'Ce mois', 'Date spécifique'];

  @override
  void initState() {
    super.initState();
    
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _slideController = AnimationController(
      duration: const Duration(milliseconds: 600),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    _fadeController.forward();
    _slideController.forward();
    _pulseController.repeat(reverse: true);
    
    _loadData();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      setState(() => isLoading = true);
      
      // Utiliser la même logique que l'écran d'accueil client qui fonctionne
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final snapshot = await FirebaseFirestore.instance
            .collection('companies')
            .doc(widget.companyId)
            .collection('appointments')
            .where('userId', isEqualTo: user.uid)
            .get();
        
        final appointments = snapshot.docs
            .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
            .toList();
        
        // Charger les services et employés pour les détails
        final companyServices = await _dataService.getCompanyServices(widget.companyId);
        final companyEmployees = await _dataService.getCompanyEmployees(widget.companyId);
        
        setState(() {
          allAppointments = appointments;
          filteredAppointments = appointments;
          services = companyServices;
          employees = companyEmployees;
          isLoading = false;
        });
        
        _filterAppointments();
      }
      
    } catch (e) {
      setState(() => isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors du chargement: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 8),
          ),
        );
      }
    }
  }

  void _filterAppointments() {
    setState(() {
      filteredAppointments = allAppointments.where((appointment) {
        // Filtre par statut
        bool statusMatch = selectedStatus == 'Tous' || appointment.statut.toLowerCase() == selectedStatus.toLowerCase();
        
        // Filtre par date
        bool dateMatch = true;
        if (selectedDateFilter == 'Aujourd\'hui') {
          final today = DateTime.now();
          final appointmentDate = appointment.dateTime;
          dateMatch = appointmentDate != null && 
              appointmentDate.year == today.year && 
              appointmentDate.month == today.month && 
              appointmentDate.day == today.day;
        } else if (selectedDateFilter == 'Cette semaine') {
          final now = DateTime.now();
          final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
          final endOfWeek = startOfWeek.add(const Duration(days: 6));
          final appointmentDate = appointment.dateTime;
          dateMatch = appointmentDate != null && 
              appointmentDate.isAfter(startOfWeek.subtract(const Duration(days: 1))) && 
              appointmentDate.isBefore(endOfWeek.add(const Duration(days: 1)));
        } else if (selectedDateFilter == 'Ce mois') {
          final now = DateTime.now();
          final appointmentDate = appointment.dateTime;
          dateMatch = appointmentDate != null && 
              appointmentDate.year == now.year && 
              appointmentDate.month == now.month;
        } else if (selectedDateFilter == 'Date spécifique' && selectedDate != null) {
          final appointmentDate = appointment.dateTime;
          dateMatch = appointmentDate != null && 
              appointmentDate.year == selectedDate!.year && 
              appointmentDate.month == selectedDate!.month && 
              appointmentDate.day == selectedDate!.day;
        }
        
        return statusMatch && dateMatch;
      }).toList();
    });
  }

  Future<void> _cancelAppointment(AppointmentModel appointment) async {
    try {
      setState(() => isLoading = true);
      
      // Mettre à jour le statut à "Annulé"
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .update({
        'statut': 'Annulé',
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      // Mettre à jour la liste locale
      setState(() {
        final index = allAppointments.indexWhere((a) => a.id == appointment.id);
        if (index != -1) {
          allAppointments[index] = appointment.copyWith(statut: 'Annulé');
        }
        _filterAppointments();
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rendez-vous annulé'),
          backgroundColor: Colors.orange,
        ),
      );
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de l\'annulation: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  String _getServiceName(String serviceId) {
    final service = services.firstWhere(
      (s) => s.id == serviceId,
      orElse: () => ServiceModel(id: '', nom: 'Service inconnu', prix: 0, duree: 0, companyId: '', description: ''),
    );
    return service.nom;
  }

  String _getEmployeeName(String employeeId) {
    final employee = employees.firstWhere(
      (e) => e.id == employeeId,
      orElse: () => UserModel(id: '', nom: 'Employé inconnu', email: '', role: '', companyId: ''),
    );
    return employee.nom;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: Colors.grey[50],
        appBar: AppBar(
          title: FadeTransition(
            opacity: _fadeController,
            child: Text(
              'Mes Rendez-vous',
              style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          elevation: 0,
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              Tab(
                icon: Icon(Icons.today),
                text: 'À venir (${allAppointments.where((a) => a.dateTime != null && a.dateTime!.isAfter(DateTime.now()) && a.statut != 'Annulé').length})',
              ),
              Tab(
                icon: Icon(Icons.history),
                text: 'Historique (${allAppointments.where((a) => a.dateTime != null && (a.dateTime!.isBefore(DateTime.now()) || a.statut == 'Annulé')).length})',
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: _loadData,
              tooltip: 'Actualiser',
            ),
          ],
        ),
        body: SafeArea(
          child: isLoading
              ? const Center(child: CircularProgressIndicator())
              : TabBarView(
                  children: [
                    _buildUpcomingAppointmentsTab(),
                    _buildHistoryTab(),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildUpcomingAppointmentsTab() {
    final upcomingAppointments = allAppointments
        .where((a) => a.dateTime != null && a.dateTime!.isAfter(DateTime.now()) && a.statut != 'Annulé')
        .toList();
    
    if (upcomingAppointments.isEmpty) {
      return _buildEmptyState(
        icon: Icons.event_busy,
        title: 'Aucun rendez-vous à venir',
        subtitle: 'Prenez un nouveau rendez-vous !',
      );
    }

    return Column(
      children: [
        _buildFilters(),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _loadData,
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: upcomingAppointments.length,
              itemBuilder: (context, index) {
                final appointment = upcomingAppointments[index];
                return _buildAppointmentCard(appointment, index, upcomingAppointments.length);
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistoryTab() {
    final historyAppointments = allAppointments
        .where((a) => a.dateTime != null && (a.dateTime!.isBefore(DateTime.now()) || a.statut == 'Annulé'))
        .toList();
    
    if (historyAppointments.isEmpty) {
      return _buildEmptyState(
        icon: Icons.history,
        title: 'Aucun historique',
        subtitle: 'Vos rendez-vous passés apparaîtront ici',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: historyAppointments.length,
        itemBuilder: (context, index) {
          final appointment = historyAppointments[index];
          return _buildAppointmentCard(appointment, index, historyAppointments.length);
        },
      ),
    );
  }

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.all(8),
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Filtres',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selectedStatus,
                      isExpanded: true,
                      items: statusOptions.map((status) => DropdownMenuItem(
                        value: status,
                        child: Text(status, style: GoogleFonts.poppins()),
                      )).toList(),
                      onChanged: (value) {
                        setState(() => selectedStatus = value!);
                        _filterAppointments();
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: selectedDateFilter,
                      isExpanded: true,
                      items: dateFilterOptions.map((filter) => DropdownMenuItem(
                        value: filter,
                        child: Text(filter, style: GoogleFonts.poppins()),
                      )).toList(),
                      onChanged: (value) {
                        setState(() => selectedDateFilter = value!);
                        if (value == 'Date spécifique') {
                          _selectDate();
                        } else {
                          selectedDate = null;
                          _filterAppointments();
                        }
                      },
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (selectedDateFilter == 'Date spécifique' && selectedDate != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(Icons.calendar_today, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    'Date sélectionnée: ${DateFormat('dd/MM/yyyy').format(selectedDate!)}',
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCard(AppointmentModel appointment, int index, int total) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.3),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: _slideController,
        curve: Interval(
          index / total,
          (index + 1) / total,
          curve: Curves.easeOutCubic,
        ),
      )),
      child: FadeTransition(
        opacity: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: _fadeController,
          curve: Interval(
            index / total,
            (index + 1) / total,
            curve: Curves.easeInOut,
          ),
        )),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.1),
                spreadRadius: 1,
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.calendar_today, color: Theme.of(context).colorScheme.primary, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getServiceName(appointment.serviceId),
                          style: GoogleFonts.poppins(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'avec ${_getEmployeeName(appointment.employeeId)}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getStatusColor(appointment.statut).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      appointment.statut,
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: _getStatusColor(appointment.statut),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(Icons.access_time, size: 16, color: Colors.grey[600]),
                  const SizedBox(width: 8),
                  Text(
                    appointment.dateTime != null 
                        ? DateFormat('dd/MM/yyyy à HH:mm').format(appointment.dateTime!)
                        : 'Date non définie',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              if (appointment.notes != null && appointment.notes!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(Icons.note, size: 16, color: Colors.grey[600]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        appointment.notes!,
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (appointment.statut == 'En attente' || appointment.statut == 'Confirmé') ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => _showCancelConfirmation(appointment),
                      child: Text(
                        'Annuler',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({required IconData icon, required String title, required String subtitle}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 64,
            color: Colors.grey[400],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 18,
              color: Colors.grey[600],
              fontWeight: FontWeight.w600,
            ),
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

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() => selectedDate = picked);
      _filterAppointments();
    }
  }

  void _showCancelConfirmation(AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.cancel, color: Colors.orange),
            const SizedBox(width: 8),
            Text('Annuler le rendez-vous', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'Êtes-vous sûr de vouloir annuler ce rendez-vous ?',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Non'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _cancelAppointment(appointment);
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: Text('Oui, annuler', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmé':
        return Colors.green;
      case 'en_attente':
      case 'en attente':
        return Colors.orange;
      case 'annulé':
        return Colors.red;
      case 'terminé':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}
