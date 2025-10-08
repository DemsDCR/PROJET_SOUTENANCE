import 'package:flutter/material.dart';
import 'dart:async';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'dart:convert';
import 'package:rende_vous/services/auth_service.dart';
import 'package:rende_vous/services/availability_service.dart';
import 'package:rende_vous/services/firebase_initializer.dart';
import 'package:rende_vous/models/appointment_model.dart';
import 'package:rende_vous/models/service_model.dart';
import 'package:rende_vous/models/user_model.dart';
import 'package:rende_vous/screens/client/company_selection_screen.dart';
import 'package:rende_vous/screens/client/client_notifications_screen.dart';
import './business_hours_view.dart';
import '../../services/notification_service.dart';
import 'client_appointments_screen.dart';

class ClientHomeScreen extends StatefulWidget {
  final String selectedCompanyId;
  final String selectedCompanyName;

  const ClientHomeScreen({
    super.key,
    required this.selectedCompanyId,
    required this.selectedCompanyName,
  });

  @override
  State<ClientHomeScreen> createState() => _ClientHomeScreenState();
}

class _ClientHomeScreenState extends State<ClientHomeScreen>
    with TickerProviderStateMixin {
  // Couleurs modernes identiques au dashboard admin
  final Color primaryColor = const Color(0xFF2196F3); // Bleu principal du thème
  final Color accentColor = const Color(0xFF1976D2); // Bleu foncé accent
  final Color backgroundColor = const Color(0xFFF7FAFC); // Gris très clair
  final Color successColor = const Color(0xFF4CAF50);
  final Color warningColor = const Color(0xFFFF9800);
  final Color infoColor = const Color(0xFF2196F3);

  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();

  String clientName = 'Client';
  String clientEmail = '';
  List<ServiceModel> services = [];
  List<UserModel> employees = [];
  UserModel? selectedEmployee; // Variable pour l'employé sélectionné
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  bool _isSearchFocused = false;
  String _searchScope = 'all'; // all | services | employees
  Timer? _searchDebounce;
  List<UserModel> filteredEmployees = [];
  List<AppointmentModel> myAppointments = [];
  List<dynamic> filteredResults = [];

  bool isLoading = true;
  int selectedIndex = 0;
  int unreadNotifications = 0;

  // Variables pour les disponibilités
  List<Map<String, dynamic>> availableSlots = [];
  String? selectedAvailabilityId;

  final List<_NavigationItem> navItems = [
    _NavigationItem('Accueil', Icons.home),
    _NavigationItem('Mes Rendez-vous', Icons.calendar_today),
    _NavigationItem('Prendre RDV', Icons.add_circle),
    _NavigationItem('Services', Icons.design_services),
    _NavigationItem('Nos Experts', Icons.people),
    _NavigationItem('Profil', Icons.person_outline),
    _NavigationItem('Déconnexion', Icons.logout),
  ];

  // Removed unused FirestoreService reference

  late AnimationController _animationController;
  late AnimationController _staggeredController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;
  // affiche la section réservation

  @override
  void initState() {
    super.initState();

    // Optimisation des animations avec des durées réduites
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 400), // Réduit de 800ms à 400ms
      vsync: this,
    );
    _staggeredController = AnimationController(
      duration: const Duration(milliseconds: 600), // Réduit de 1200ms à 600ms
      vsync: this,
    );

    // Utilisation de courbes plus performantes
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2), // Réduit le déplacement
      end: Offset.zero,
    ).animate(
        CurvedAnimation(parent: _animationController, curve: Curves.easeOut));

    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate(
      // Réduit l'échelle
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Démarrer les animations immédiatement
    _animationController.forward();
    _staggeredController.forward();

    _registerFcmToken();
    _loadClientInfo();
    _loadServices();
    _loadEmployees();
    _loadMyAppointments();
    _listenNotifications();
  }

  void _listenNotifications() {
    final user = _authService.currentUser;
    if (user == null || widget.selectedCompanyId.isEmpty) return;

    try {
      // Utiliser le service de notifications pour l'écoute en temps réel
      _notificationService
          .listenToNotifications(
        userId: user.uid,
        companyId: widget.selectedCompanyId,
        unreadOnly: true,
      )
          .listen((notifications) {
        if (mounted) {
          setState(() {
            unreadNotifications = notifications.length;
          });
        }
      }, onError: (error) {
        print(' Erreur lors de l\'écoute des notifications: $error');
        // Réessayer immédiatement sans délai
        if (mounted) {
          _listenNotifications();
        }
      });
    } catch (e) {
      print(
          ' Erreur lors de l\'initialisation de l\'écoute des notifications: $e');
    }
  }

  Future<void> _registerFcmToken() async {
    final user = _authService.currentUser;
    if (user == null) return;

    try {
      // Utiliser le service de notifications pour enregistrer le token
      await _notificationService.registerFcmToken(
        user.uid,
        companyId: widget.selectedCompanyId,
      );

      // Demander les permissions de notification
      await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      print(' Token FCM enregistré et permissions accordées');
    } catch (e) {
      print(' Erreur lors de l\'enregistrement du token FCM: $e');
      // Continuer même en cas d'erreur pour ne pas bloquer l'application
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _staggeredController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _loadClientInfo() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        if (userDoc.exists) {
          setState(() {
            clientName = userDoc.data()?['nom'] ?? 'Client';
            clientEmail = userDoc.data()?['email'] ?? user.email ?? '';
          });
        }
      }
    } catch (e) {
      print('Erreur lors du chargement des infos client: $e');
    }
  }

  Future<void> _loadServices() async {
    try {
      if (widget.selectedCompanyId == null ||
          widget.selectedCompanyId!.isEmpty) {
        setState(() {
          services = [];
        });
        return;
      }

      final snapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.selectedCompanyId)
          .collection('services')
          .get();
      setState(() {
        services = snapshot.docs
            .map((doc) => ServiceModel.fromMap(doc.data(), doc.id))
            .toList();
      });
    } catch (e) {
      print('Erreur lors du chargement des services: $e');
    }
  }

  Future<void> _loadEmployees() async {
    try {
      if (widget.selectedCompanyId == null ||
          widget.selectedCompanyId!.isEmpty) {
        setState(() {
          employees = [];
        });
        return;
      }

      final snapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.selectedCompanyId)
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .get();
      final employeesList = snapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();

      setState(() {
        employees = employeesList;
      });
    } catch (e) {
      print('Erreur lors du chargement des employés: $e');
    }
  }

  Future<void> _loadMyAppointments() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        if (widget.selectedCompanyId == null ||
            widget.selectedCompanyId!.isEmpty) {
          setState(() {
            myAppointments = [];
          });
          return;
        }

        final snapshot = await FirebaseFirestore.instance
            .collection('companies')
            .doc(widget.selectedCompanyId)
            .collection('appointments')
            .where('userId', isEqualTo: user.uid)
            .get();
        setState(() {
          myAppointments = snapshot.docs
              .map((doc) => AppointmentModel.fromMap(doc.data(), doc.id))
              .toList();
        });
      }
    } catch (e) {
      print('Erreur lors du chargement des rendez-vous: $e');
    } finally {
      setState(() {
        isLoading = false;
      });
      // Relancer l'animation après le chargement
      _animationController.forward();
    }
  }
// Méthodes utilitaires de filtrage dynamiques
List<ServiceModel> _visibleServices() {
  if (_searchQuery.isEmpty) return services;
  final q = _searchQuery.toLowerCase();
  return services.where((s) {
    final name = (s.nom).toLowerCase();
    final desc = (s.description ?? '').toLowerCase();
    return name.contains(q) || desc.contains(q);
  }).toList();
}

List<UserModel> _visibleEmployees() {
  if (_searchQuery.isEmpty) return employees;
  final q = _searchQuery.toLowerCase();
  return employees.where((e) {
    final name = e.nom.toLowerCase();
    final spec = (e.specialite ?? '').toLowerCase();
    return name.contains(q) || spec.contains(q);
  }).toList();
}
  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.poppinsTextTheme(Theme.of(context).textTheme),
        colorScheme: ColorScheme.fromSeed(
          seedColor: primaryColor,
          brightness: Brightness.light,
          primary: primaryColor,
          secondary: accentColor,
          background: backgroundColor,
          surface: Colors.white,
        ),
      ),
      child: Scaffold(
        backgroundColor: backgroundColor,
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Espace Client',
                style: GoogleFonts.poppins(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                widget.selectedCompanyName,
                style: GoogleFonts.poppins(
                  color: Colors.white70,
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          backgroundColor: primaryColor,
          elevation: 0,
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(108),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                    padding: const EdgeInsets.all(1.2),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      gradient: _isSearchFocused
                          ? LinearGradient(colors: [accentColor, primaryColor])
                          : LinearGradient(colors: [Colors.white, Colors.white]),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 10,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: TextField(
                        focusNode: _searchFocusNode
                          ..addListener(() {
                            if (mounted) {
                              setState(() => _isSearchFocused = _searchFocusNode.hasFocus);
                            }
                          }),
                        controller: _searchController,
                        onChanged: (value) {
                          _searchDebounce?.cancel();
                          _searchDebounce = Timer(const Duration(milliseconds: 250), () {
                            if (mounted) setState(() => _searchQuery = value.trim());
                          });
                        },
                        style: GoogleFonts.poppins(fontSize: 14),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Rechercher un service ou un employé...',
                          hintStyle: GoogleFonts.poppins(color: Colors.grey.shade600),
                          prefixIcon: const Icon(Icons.search, color: Colors.grey),
                          suffixIcon: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_searchQuery.isNotEmpty)
                                IconButton(
                                  icon: const Icon(Icons.clear, color: Colors.grey),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                ),
                            ],
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(13),
                            borderSide: BorderSide.none,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 0),
                ],
              ),
            ),
          ),
          flexibleSpace: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primaryColor,
                  accentColor,
                  primaryColor.withOpacity(0.8)
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                icon: const Icon(Icons.business_rounded, color: Colors.white),
                onPressed: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const CompanySelectionScreen(),
                    ),
                  );
                },
                tooltip: 'Changer de PME',
              ),
            ),
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined,
                        color: Colors.white),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => ClientNotificationsScreen(
                                companyId: widget.selectedCompanyId)),
                      );
                    },
                    tooltip: 'Notifications',
                  ),
                  if (unreadNotifications > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          unreadNotifications.toString(),
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Container(
              margin: const EdgeInsets.only(right: 16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                icon: const Icon(Icons.logout, color: Colors.white),
                onPressed: () async {
                  try {
                    // Afficher le dialog de chargement
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) =>
                          const Center(child: CircularProgressIndicator()),
                    );

                    // Déconnexion avec gestion d'erreur Firebase
                    try {
                      await _authService.signOut();
                    } catch (firebaseError) {
                      print(
                          'Erreur Firebase lors de la déconnexion: $firebaseError');
                      // Continuer même en cas d'erreur Firebase
                    }

                    if (mounted) {
                      // Fermer le dialog
                      Navigator.of(context).pop();

                      // Nettoyer la navigation et rediriger
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil('/login', (route) => false);
                    }
                  } catch (e) {
                    if (mounted) {
                      // Fermer le dialog en cas d'erreur
                      Navigator.of(context).pop();

                      // Afficher l'erreur et rediriger quand même
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Erreur lors de la déconnexion: $e'),
                          backgroundColor: Colors.red,
                        ),
                      );

                      // Rediriger vers login
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil('/login', (route) => false);
                    }
                  }
                },
                tooltip: 'Déconnexion',
              ),
            ),
          ],
        ),
        drawer: Drawer(
          child: Container(
            color: Colors.white,
            child: Column(
              children: [
                // Section profil client modernisée
                Container(
                  height: 140,
                  decoration: BoxDecoration(
                    color: primaryColor,
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.person_rounded,
                                  size: 32,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      clientName,
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 18,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        'Client',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            clientEmail,
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 13,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                // Menu de navigation modernisé
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: navItems.length,
                    itemBuilder: (context, index) {
                      return Container(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: selectedIndex == index
                              ? accentColor.withOpacity(0.08)
                              : Colors.transparent,
                        ),
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: selectedIndex == index
                                  ? accentColor
                                  : backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              navItems[index].icon,
                              color: selectedIndex == index
                                  ? Colors.white
                                  : Colors.grey[700],
                              size: 20,
                            ),
                          ),
                          title: Text(
                            navItems[index].title,
                            style: TextStyle(
                              fontWeight: selectedIndex == index
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              color: selectedIndex == index
                                  ? accentColor
                                  : Colors.grey[700],
                              fontSize: 15,
                            ),
                          ),
                          selected: selectedIndex == index,
                          onTap: () async {
                            if (index == 7) {
                              // Déconnexion (index ajusté)
                              try {
                                // Afficher le dialog de chargement
                                showDialog(
                                  context: context,
                                  barrierDismissible: false,
                                  builder: (context) => const Center(
                                      child: CircularProgressIndicator()),
                                );

                                // Déconnexion avec gestion d'erreur Firebase
                                try {
                                  await _authService.signOut();
                                } catch (firebaseError) {
                                  print(
                                      'Erreur Firebase lors de la déconnexion: $firebaseError');
                                  // Continuer même en cas d'erreur Firebase
                                }

                                if (mounted) {
                                  // Fermer le dialog
                                  Navigator.of(context).pop();

                                  // Nettoyer la navigation et rediriger
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                      '/login', (route) => false);
                                }
                              } catch (e) {
                                // Gestion d'erreur supplémentaire
                                if (mounted) {
                                  Navigator.of(context).pushNamedAndRemoveUntil(
                                      '/login', (route) => false);
                                }
                              }
                            } else {
                              setState(() => selectedIndex = index);
                              Navigator.pop(context);
                            }
                          },
                        ),
                      );
                    },
                  ),
                ),
                // Bouton pour les horaires PME
                Container(
                  margin:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    color: Colors.transparent,
                  ),
                  child: ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: backgroundColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.access_time_rounded,
                        color: Colors.grey[600],
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Horaires PME',
                      style: TextStyle(
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[700],
                        fontSize: 15,
                      ),
                    ),
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => BusinessHoursView(
                              companyId: widget.selectedCompanyId),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        body: FadeTransition(
          opacity: _fadeAnimation,
          child: SlideTransition(
            position: _slideAnimation,
            child: IndexedStack(
              index: selectedIndex,
              children: [
                _ModernClientDashboardHome(
                  clientName: clientName,
                  clientEmail: clientEmail,
                  myAppointments: myAppointments,
                  services: services,
                  onNavigate: (index) {
                    setState(() {
                      selectedIndex = index;
                    });
                  },
                  isLoading: isLoading,
                  staggeredController: _staggeredController,
                ),
                ClientAppointmentsScreen(
                  companyId: widget.selectedCompanyId,
                  clientId: _authService.currentUser?.uid ?? '',
                ),
                _ModernBookingPage(
                  key: ValueKey(selectedIndex == 2
                      ? DateTime.now().millisecondsSinceEpoch
                      : 'other'),
                  selectedCompanyId: widget.selectedCompanyId,
                  selectedCompanyName: widget.selectedCompanyName,
                ),
                _ModernServicesPage(services: _searchScope == 'employees' ? services : _visibleServices()),
                _ModernEmployeesPage(
                  employees: _searchScope == 'services' ? employees : _visibleEmployees(),
                  onEmployeeSelected: (employee) {
                    setState(() {
                      selectedEmployee = employee;
                    });
                  },
                  onShowBookingDialog: _showBookingDialog,
                ),
                _ModernProfilePage(
                  clientName: clientName,
                  clientEmail: clientEmail,
                  authService: _authService,
                ),
                Container(), // Déconnexion (vide)
              ],
            ),
          ),
        ),
        bottomNavigationBar: _buildModernBottomNav(),
      ),
    );
  }

  Widget _buildModernBottomNav() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: BottomNavigationBar(
        currentIndex: selectedIndex > 4 ? 0 : selectedIndex,
        onTap: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        selectedItemColor: accentColor,
        unselectedItemColor: Colors.grey[500],
        backgroundColor: Colors.transparent,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        unselectedLabelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w500),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Accueil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today_rounded),
            label: 'Mes RDV',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_circle_rounded),
            label: 'Prendre RDV',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.design_services_rounded),
            label: 'Services',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_rounded),
            label: 'Experts',
          ),
        ],
      ),
    );
  }

  // Méthodes utilitaires pour les dialogs
  void _showServicesDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Nos Services',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: services.length,
            itemBuilder: (context, index) {
              final service = services[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.design_services, color: primaryColor),
                  ),
                  title: Text(
                    service.nom,
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${service.prix} FCFA - ${service.duree} min',
                    style: GoogleFonts.poppins(color: Colors.grey[700]),
                  ),
                  trailing: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      setState(() {
                        selectedIndex = 2; // Aller à la page de réservation
                      });
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    child: Text('Réserver'),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showEmployeesDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Nos Experts',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: employees.length,
            itemBuilder: (context, index) {
              final employee = employees[index];
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accentColor.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(Icons.person, color: primaryColor),
                  ),
                  title: Text(
                    employee.nom,
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    employee.specialite ?? 'Expert',
                    style: GoogleFonts.poppins(color: Colors.grey[700]),
                  ),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showBookingDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // En-tête
              Row(
                children: [
                  Icon(
                    Icons.calendar_today,
                    color: const Color(0xFF4CAF50),
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Prendre un rendez-vous',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF4CAF50),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Formulaire de réservation
              Expanded(
                child: SingleChildScrollView(
                  child: _ModernBookingPage(
                    selectedCompanyId: widget.selectedCompanyId,
                    selectedCompanyName: widget.selectedCompanyName,
                    preselectedEmployee: selectedEmployee,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void showEditAppointmentDialog(AppointmentModel appointment) {
    DateTime? newDate = appointment.dateTime;
    TimeOfDay? newTime = appointment.dateTime != null
        ? TimeOfDay(
            hour: appointment.dateTime!.hour,
            minute: appointment.dateTime!.minute)
        : null;
    String? newNotes = appointment.notes;
    final notesController = TextEditingController(text: newNotes ?? '');
    final oldDateTime = appointment.dateTime;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Modifier le rendez-vous',
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold, color: primaryColor)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(Icons.calendar_today),
                  title: Text(newDate != null
                      ? DateFormat('dd/MM/yyyy').format(newDate!)
                      : 'Sélectionner une date'),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: newDate ?? DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(Duration(days: 365)),
                    );
                    if (picked != null) setState(() => newDate = picked);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.access_time),
                  title: Text(newTime != null
                      ? newTime!.format(context)
                      : 'Sélectionner une heure'),
                  onTap: () async {
                    final picked = await showTimePicker(
                      context: context,
                      initialTime: newTime ?? TimeOfDay.now(),
                    );
                    if (picked != null) setState(() => newTime = picked);
                  },
                ),
                TextField(
                  decoration: InputDecoration(labelText: 'Notes'),
                  controller: notesController,
                  onChanged: (val) => newNotes = val,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                notesController.dispose();
                Navigator.pop(context);
              },
              child: Text('Annuler'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (newDate == null || newTime == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content:
                            Text('Veuillez sélectionner la date et l\'heure.')),
                  );
                  return;
                }
                final updatedDateTime = DateTime(newDate!.year, newDate!.month,
                    newDate!.day, newTime!.hour, newTime!.minute);
                final updatedAppointment = AppointmentModel(
                  id: appointment.id,
                  userId: appointment.userId,
                  serviceId: appointment.serviceId,
                  employeeId: appointment.employeeId,
                  companyId: widget.selectedCompanyId ?? '',
                  availabilityId: appointment.availabilityId,
                  dateTime: updatedDateTime,
                  statut: appointment.statut,
                  notes: notesController.text,
                );
                try {
                  await FirebaseFirestore.instance
                      .collection('companies')
                      .doc(widget.selectedCompanyId)
                      .collection('appointments')
                      .doc(updatedAppointment.id)
                      .update(updatedAppointment.toMap());
                  notesController.dispose();
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text('Rendez-vous modifié avec succès !'),
                        backgroundColor: Colors.green),
                  );
                  loadMyAppointments();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                        content: Text(
                            'Erreur lors de la modification : ' + e.toString()),
                        backgroundColor: Colors.red),
                  );
                }
              },
              child: Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  void loadMyAppointments() => _loadMyAppointments();

  void _showCancelAppointmentDialog(AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Annuler le rendez-vous',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: Colors.red,
          ),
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
            onPressed: () async {
              Navigator.pop(context);
              try {
                await FirebaseFirestore.instance
                    .collection('companies')
                    .doc(widget.selectedCompanyId)
                    .collection('appointments')
                    .doc(appointment.id)
                    .delete();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Rendez-vous annulé'),
                      backgroundColor: Colors.red),
                );
                _loadMyAppointments();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                      content: Text(
                          'Erreur lors de l\'annulation : ' + e.toString()),
                      backgroundColor: Colors.red),
                );
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text('Oui, annuler'),
          ),
        ],
      ),
    );
  }

  void _showEditProfileDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Modifier le profil',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        content: Text(
          'Fonctionnalité de modification du profil en cours de développement...',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Changer le mot de passe',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: primaryColor,
          ),
        ),
        content: Text(
          'Fonctionnalité de changement de mot de passe en cours de développement...',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  bool timeOfDayBefore(TimeOfDay a, TimeOfDay b) {
    return a.hour < b.hour || (a.hour == b.hour && a.minute < b.minute);
  }

  TimeOfDay addMinutesToTimeOfDay(TimeOfDay t, int minutes) {
    final total = t.hour * 60 + t.minute + minutes;
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }
}

class _NavigationItem {
  final String title;
  final IconData icon;

  _NavigationItem(this.title, this.icon);
}

class _ShimmerLoading extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const _ShimmerLoading({
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<_ShimmerLoading> createState() => _ShimmerLoadingState();
}

class _ShimmerLoadingState extends State<_ShimmerLoading>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
    _animation = Tween<double>(begin: -2, end: 2).animate(_controller);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment(_animation.value, 0),
              end: Alignment(_animation.value + 1, 0),
              colors: [
                Colors.grey[300]!,
                Colors.grey[100]!,
                Colors.grey[300]!,
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ModernClientDashboardHome extends StatelessWidget {
  final String clientName;
  final String clientEmail;
  final List<AppointmentModel> myAppointments;
  final List<ServiceModel> services;
  final Function(int) onNavigate;
  final bool isLoading;
  final AnimationController staggeredController;

  // Couleurs du dashboard admin
  static const Color primaryColor = Color(0xFF667EEA);
  static const Color secondaryColor = Color(0xFF764BA2);
  static const Color accentColor = Color(0xFFF093FB);
  static const Color successColor = Color(0xFF4CAF50);
  static const Color warningColor = Color(0xFFFF9800);
  static const Color infoColor = Color(0xFF2196F3);

  const _ModernClientDashboardHome({
    required this.clientName,
    required this.clientEmail,
    required this.myAppointments,
    required this.services,
    required this.onNavigate,
    required this.isLoading,
    required this.staggeredController,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Fond dégradé sur toute la page
        Container(
          color: const Color(0xFFF7FAFC),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête de bienvenue modernisé avec animation
              AnimatedBuilder(
                animation: staggeredController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, 20 * (1 - staggeredController.value)),
                    child: Opacity(
                      opacity: staggeredController.value,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(28),
                        decoration: BoxDecoration(
                          color: const Color(0xFF2196F3),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: Color(0xFF2196F3).withOpacity(0.10),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(
                              color: Color(0xFF2196F3).withOpacity(0.08)),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 32,
                              backgroundColor: Colors.white,
                              child: Icon(Icons.person,
                                  color: const Color(0xFF2196F3), size: 32),
                            ),
                            const SizedBox(width: 18),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Bonjour, $clientName !',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 28,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Bienvenue sur votre espace client ',
                                    style: GoogleFonts.poppins(
                                      color: Colors.white,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),
              // Statistiques modernisées avec animation
              AnimatedBuilder(
                animation: staggeredController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, 30 * (1 - staggeredController.value)),
                    child: Opacity(
                      opacity: staggeredController.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mes statistiques',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                              letterSpacing: 0.2,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (isLoading)
                            Row(
                              children: [
                                Expanded(
                                    child: _ShimmerLoading(
                                        width: double.infinity, height: 100)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: _ShimmerLoading(
                                        width: double.infinity, height: 100)),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: _ShimmerLoading(
                                        width: double.infinity, height: 100)),
                              ],
                            )
                          else
                            Row(
                              children: [
                                Expanded(
                                  child: _ModernStatCard(
                                    icon: Icons.calendar_today,
                                    label: 'RDV à venir',
                                    value: myAppointments
                                        .where((app) =>
                                            app.dateTime != null &&
                                            app.dateTime!
                                                .isAfter(DateTime.now()))
                                        .length,
                                    color: primaryColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _ModernStatCard(
                                    icon: Icons.design_services,
                                    label: 'Services',
                                    value: services.length,
                                    color: accentColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _ModernStatCard(
                                    icon: Icons.history,
                                    label: 'RDV passés',
                                    value: myAppointments
                                        .where((app) =>
                                            app.dateTime != null &&
                                            app.dateTime!
                                                .isBefore(DateTime.now()))
                                        .length,
                                    color: warningColor,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 32),
              // Actions rapides modernisées avec animation
              AnimatedBuilder(
                animation: staggeredController,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, 40 * (1 - staggeredController.value)),
                    child: Opacity(
                      opacity: staggeredController.value,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Actions rapides',
                            style: GoogleFonts.poppins(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (isLoading)
                            Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                        child: _ShimmerLoading(
                                            width: double.infinity,
                                            height: 120)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: _ShimmerLoading(
                                            width: double.infinity,
                                            height: 120)),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                        child: _ShimmerLoading(
                                            width: double.infinity,
                                            height: 120)),
                                    const SizedBox(width: 12),
                                    Expanded(
                                        child: _ShimmerLoading(
                                            width: double.infinity,
                                            height: 120)),
                                  ],
                                ),
                              ],
                            )
                          else
                            Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _ModernActionCard(
                                        icon: Icons.add_circle_rounded,
                                        title: 'Prendre RDV',
                                        subtitle: 'Réserver un créneau',
                                        color: primaryColor,
                                        onTap: () {
                                          onNavigate(
                                              2); // Naviguer vers la page de réservation
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _ModernActionCard(
                                        icon: Icons.calendar_today_rounded,
                                        title: 'Mes RDV',
                                        subtitle: 'Voir mes rendez-vous',
                                        color: accentColor,
                                        onTap: () {
                                          onNavigate(
                                              1); // Naviguer vers les rendez-vous
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _ModernActionCard(
                                        icon: Icons.design_services_rounded,
                                        title: 'Services',
                                        subtitle: 'Voir nos services',
                                        color: warningColor,
                                        onTap: () {
                                          onNavigate(
                                              3); // Naviguer vers la page des services
                                        },
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _ModernActionCard(
                                        icon: Icons.people_rounded,
                                        title: 'Nos Experts',
                                        subtitle: 'Connaître l\'équipe',
                                        color: primaryColor,
                                        onTap: () {
                                          onNavigate(
                                              4); // Naviguer vers la page des employés
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModernActionCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _ModernActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  State<_ModernActionCard> createState() => _ModernActionCardState();
}

class _ModernActionCardState extends State<_ModernActionCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late Animation<double> _colorAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _colorAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() => _isHovered = true);
        _controller.forward();
      },
      onExit: (_) {
        setState(() => _isHovered = false);
        _controller.reverse();
      },
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: widget.color),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(_isHovered ? 0.2 : 0.1),
                    spreadRadius: _isHovered ? 2 : 1,
                    blurRadius: _isHovered ? 8 : 6,
                    offset: Offset(0, _isHovered ? 4 : 2),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: widget.onTap,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(widget.icon, color: widget.color, size: 32),
                        const SizedBox(height: 12),
                        Text(
                          widget.title,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.subtitle,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            color: Colors.grey[600],
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ModernBookingPage extends StatefulWidget {
  final String? selectedCompanyId;
  final String? selectedCompanyName;
  final UserModel? preselectedEmployee;

  const _ModernBookingPage({
    Key? key,
    this.selectedCompanyId,
    this.selectedCompanyName,
    this.preselectedEmployee,
  }) : super(key: key);

  @override
  State<_ModernBookingPage> createState() => _ModernBookingPageState();
}

class _ModernBookingPageState extends State<_ModernBookingPage> {
  ServiceModel? selectedService;
  UserModel? selectedEmployee;
  DateTime? selectedDate;
  TimeOfDay? selectedTime;
  String? selectedNotes;

  List<ServiceModel> services = [];
  List<UserModel> employees = [];
  bool isLoading = true;

  // Ajout pour la gestion des créneaux disponibles
  List<TimeOfDay> availableTimes = [];
  bool isLoadingAvailabilities = false;

  // Variables pour les disponibilités
  List<Map<String, dynamic>> availableSlots = [];
  String? selectedAvailabilityId;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      // Charger directement les données de la PME connectée
      if (widget.selectedCompanyId != null &&
          widget.selectedCompanyId!.isNotEmpty) {
        await _loadCompanyData(widget.selectedCompanyId!);
      } else {
        setState(() {
          isLoading = false;
        });
      }
      
      // Si un employé est pré-sélectionné, l'ajouter à la liste et l'utiliser
      if (widget.preselectedEmployee != null) {
        setState(() {
          // Vérifier si l'employé n'est pas déjà dans la liste
          if (!employees.any((emp) => emp.id == widget.preselectedEmployee!.id)) {
            employees.add(widget.preselectedEmployee!);
          }
          selectedEmployee = widget.preselectedEmployee;
        });
      }
    } catch (e) {
      print('Erreur lors du chargement des données: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> _loadCompanyData(String companyId) async {
    try {
      // Charger les services de la PME connectée
      final servicesSnapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('services')
          .get();
      final servicesList = servicesSnapshot.docs
          .map((doc) => ServiceModel.fromMap(doc.data(), doc.id))
          .toList();

      // Charger les employés de la PME connectée
      final employeesSnapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(companyId)
          .collection('users')
          .where('role', isEqualTo: 'employee')
          .get();
      final employeesList = employeesSnapshot.docs
          .map((doc) => UserModel.fromMap(doc.data(), doc.id))
          .toList();

      if (!mounted) return;
      setState(() {
        services = servicesList;
        employees = employeesList;
        isLoading = false;
        // Réinitialiser les sélections
        selectedService = null;
        selectedEmployee = null;
        selectedDate = null;
        selectedTime = null;
        selectedNotes = null;
      });
    } catch (e) {
      print('Erreur lors du chargement des données de la PME: $e');
      if (!mounted) return;
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prendre un rendez-vous',
            style: GoogleFonts.poppins(
              color: const Color(0xFF4CAF50),
              fontSize: 24,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 24),

          // En-tête de la PME connectée
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF4CAF50).withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CAF50).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.business_rounded,
                    color: const Color(0xFF4CAF50),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PME sélectionnée',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        widget.selectedCompanyName ?? 'PME',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Affichage des champs de prise de rendez-vous
          // Indicateur de chargement
          if (isLoading) ...[
            Container(
              padding: const EdgeInsets.all(20),
              child: const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF4CAF50),
                ),
              ),
            ),
          ] else ...[
            // Sélection de service
            DropdownButtonFormField<ServiceModel>(
              decoration: InputDecoration(
                labelText: 'Service',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon:
                    Icon(Icons.design_services, color: const Color(0xFF4CAF50)),
              ),
              value: selectedService,
              items: services.map((service) {
                return DropdownMenuItem(
                  value: service,
                  child: Container(
                    width: double.infinity,
                    child: Text(
                      '${service.nom} - ${service.prix} FCFA',
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(fontSize: 14),
                    ),
                  ),
                );
              }).toList(),
              onChanged: (value) {
                setState(() {
                  selectedService = value;
                  selectedTime = null;
                });
                fetchAvailableTimes();
              },
              isExpanded: true,
            ),
            const SizedBox(height: 16),
            // Sélection de l'employé
            DropdownButtonFormField<UserModel>(
              decoration: InputDecoration(
                labelText: 'Employé',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: Icon(Icons.person, color: const Color(0xFF4CAF50)),
              ),
              value: selectedEmployee != null && employees.any((emp) => emp.id == selectedEmployee!.id) 
                  ? selectedEmployee 
                  : null,
              items: employees.map((employee) {
                return DropdownMenuItem(
                  value: employee,
                  child: Container(
                    width: double.infinity,
                    child: Text(
                      employee.nom,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(fontSize: 14),
                    ),
                  ),
                );
              }).toList(),
              onChanged: selectedService == null
                  ? null
                  : (value) {
                      setState(() {
                        selectedEmployee = value;
                        selectedTime = null;
                      });
                      fetchAvailableTimes();
                    },
              isExpanded: true,
            ),
            const SizedBox(height: 16),
            // Sélection de la date
            AbsorbPointer(
              absorbing: selectedService == null || selectedEmployee == null,
              child: InkWell(
                onTap: selectedService == null || selectedEmployee == null
                    ? null
                    : () async {
                        if (selectedEmployee == null ||
                            selectedEmployee!.id.isEmpty ||
                            selectedEmployee!.id.length < 20) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Aucun employé sélectionné ou identifiant Firestore invalide.')),
                          );
                          return;
                        }

                        final today = DateTime.now();
                        final lastDay = today.add(Duration(days: 30));
                        final availSnapshot = await FirebaseFirestore.instance
                            .collection('companies')
                            .doc(widget.selectedCompanyId)
                            .collection('users')
                            .doc(selectedEmployee!.id)
                            .collection('availabilities')
                            .get();
                        final Set<String> availableDates = {};
                        for (var doc in availSnapshot.docs) {
                          final data = doc.data();
                          final date = data['date'];
                          if (date == null) continue;

                          // Vérifier si c'est un string au format yyyy-MM-dd
                          if (date is String &&
                              RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date)) {
                            availableDates.add(date);
                          }
                        }
                        if (availableDates.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Aucune date disponible ou créneaux mal formés pour cet employé.')),
                          );
                          return;
                        }
                        // Trouver la première date disponible après aujourd'hui
                        DateTime initialDate = today;
                        while (!availableDates.contains(
                                DateFormat('yyyy-MM-dd').format(initialDate)) &&
                            initialDate.isBefore(lastDay)) {
                          initialDate =
                              initialDate.add(const Duration(days: 1));
                        }

                        // Si aucune date valide n'est trouvée, afficher un message
                        if (!availableDates.contains(
                            DateFormat('yyyy-MM-dd').format(initialDate))) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text(
                                    'Aucune date disponible dans la période sélectionnée.')),
                          );
                          return;
                        }

                        final date = await showDatePicker(
                          context: context,
                          initialDate: initialDate,
                          firstDate: today,
                          lastDate: lastDay,
                          selectableDayPredicate: (date) {
                            final dateStr =
                                DateFormat('yyyy-MM-dd').format(date);
                            return availableDates.contains(dateStr);
                          },
                        );
                        if (date != null) {
                          setState(() {
                            selectedDate = date;
                            selectedTime = null;
                          });
                          fetchAvailableTimes();
                        }
                      },
                child: Container(
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_today,
                          color: const Color(0xFF4CAF50)),
                      SizedBox(width: 12),
                      Text(
                        selectedDate != null
                            ? DateFormat('dd/MM/yyyy').format(selectedDate!)
                            : 'Sélectionner une date',
                        style: GoogleFonts.poppins(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            // Affichage des créneaux disponibles
            if (isLoadingAvailabilities)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8.0),
                child: CircularProgressIndicator(),
              )
            else if (selectedEmployee != null && selectedDate != null)
              availableTimes.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text('Aucun créneau disponible pour ce jour.',
                          style: GoogleFonts.poppins(color: Colors.red)),
                    )
                  : DropdownButtonFormField<TimeOfDay>(
                      decoration: InputDecoration(
                        labelText: 'Heure du rendez-vous',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: Icon(Icons.access_time,
                            color: const Color(0xFF4CAF50)),
                      ),
                      value: selectedTime,
                      items: availableTimes
                          .map((t) => DropdownMenuItem(
                                value: t,
                                child: Text(t.format(context)),
                              ))
                          .toList(),
                      onChanged: selectedService != null &&
                              selectedEmployee != null &&
                              selectedDate != null
                          ? (t) {
                              setState(() {
                                selectedTime = t;
                                // Récupérer l'ID de disponibilité correspondant
                                if (t != null) {
                                  final timeStr =
                                      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                                  final slot = availableSlots.firstWhere(
                                    (slot) => slot['time'] == timeStr,
                                    orElse: () => <String, dynamic>{},
                                  );
                                  selectedAvailabilityId =
                                      slot['availabilityId'] as String?;
                                }
                              });
                            }
                          : null,
                      isExpanded: true,
                    ),
            const SizedBox(height: 16),
            // Notes
            TextField(
              decoration: InputDecoration(
                labelText: 'Notes (optionnel)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                prefixIcon: Icon(Icons.note, color: const Color(0xFF4CAF50)),
              ),
              maxLines: 3,
              onChanged: (value) {
                selectedNotes = value;
              },
            ),
            const SizedBox(height: 24),
            // Bouton de confirmation
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: selectedService != null &&
                        selectedEmployee != null &&
                        selectedDate != null &&
                        selectedTime != null
                    ? () => createAppointment(context)
                    : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4CAF50),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                child: Text('Confirmer le rendez-vous',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  @override
  void dispose() {
    // Dispose of any resources used by the animation controller
    super.dispose();
  }

  Future<void> fetchAvailableTimes() async {
    setState(() {
      isLoadingAvailabilities = true;
      availableTimes = [];
      availableSlots = [];
      selectedAvailabilityId = null;
    });

    if (selectedEmployee == null || selectedDate == null) {
      if (!mounted) return;
      setState(() {
        isLoadingAvailabilities = false;
      });
      return;
    }

    try {
      final availabilityService = AvailabilityService();
      final result = await availabilityService.getAvailableSlots(
        widget.selectedCompanyId!,
        selectedEmployee!.id,
        selectedDate!,
      );

      final slots = result['slots'] as List<String>;
      final availabilities =
          result['availabilities'] as List<Map<String, dynamic>>;

      if (slots.isEmpty) {
        if (!mounted) return;
        setState(() {
          availableTimes = [];
          availableSlots = [];
          isLoadingAvailabilities = false;
        });
        return;
      }

      // Convertir les créneaux en TimeOfDay et stocker les informations
      // Utiliser un Set pour éviter les doublons
      final Set<TimeOfDay> uniqueTimes = {};
      final List<Map<String, dynamic>> slotsWithInfo = [];

      for (final timeSlot in slots) {
        final timeParts = timeSlot.split(':');
        if (timeParts.length == 2) {
          final hour = int.tryParse(timeParts[0]);
          final minute = int.tryParse(timeParts[1]);
          if (hour != null && minute != null) {
            final timeOfDay = TimeOfDay(hour: hour, minute: minute);

            // Vérifier que le créneau n'est pas déjà ajouté
            if (!uniqueTimes.contains(timeOfDay)) {
              uniqueTimes.add(timeOfDay);

              // Trouver l'ID de disponibilité correspondant à ce créneau
              String? availabilityId;
              for (final availability in availabilities) {
                // Gérer le cas où timeSlots peut être une chaîne JSON ou une liste
                List<String> timeSlots = [];
                final timeSlotsData = availability['timeSlots'];

                if (timeSlotsData is List) {
                  timeSlots =
                      timeSlotsData.map((slot) => slot.toString()).toList();
                } else if (timeSlotsData is String) {
                  try {
                    // Essayer de parser la chaîne JSON
                    final List<dynamic> parsed = jsonDecode(timeSlotsData);
                    timeSlots = parsed.map((slot) => slot.toString()).toList();
                  } catch (e) {
                    print(' Erreur lors du parsing JSON de timeSlots: $e');
                    // Si le parsing échoue, essayer de traiter comme une chaîne simple
                    timeSlots = [timeSlotsData];
                  }
                }

                if (timeSlots.contains(timeSlot)) {
                  availabilityId = availability['id'] as String;
                  break;
                }
              }

              // Créer un map avec les informations du créneau
              slotsWithInfo.add({
                'time': timeSlot,
                'availabilityId': availabilityId ?? '',
              });
            }
          }
        }
      }

      // Convertir le Set en List et trier
      final times = uniqueTimes.toList()
        ..sort((a, b) => a.hour.compareTo(b.hour));

      if (!mounted) return;
      setState(() {
        availableTimes = times;
        availableSlots = slotsWithInfo;
        isLoadingAvailabilities = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        isLoadingAvailabilities = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Erreur lors de la récupération des créneaux : $e'),
            backgroundColor: Colors.red),
      );
    }
  }

  Future<void> createAppointment(BuildContext context) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Utilisateur non connecté.'),
              backgroundColor: Colors.red),
        );
        return;
      }
      if (widget.selectedCompanyId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Aucune PME sélectionnée.'),
              backgroundColor: Colors.red),
        );
        return;
      }

      if (selectedService == null ||
          selectedEmployee == null ||
          selectedDate == null ||
          selectedTime == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Veuillez remplir tous les champs.'),
              backgroundColor: Colors.red),
        );
        return;
      }

      final appointmentDateTime = DateTime(
        selectedDate!.year,
        selectedDate!.month,
        selectedDate!.day,
        selectedTime!.hour,
        selectedTime!.minute,
      );

      // Générer un ID unique pour le rendez-vous
      final generatedId =
          FirebaseFirestore.instance.collection('appointments').doc().id;

      final appointment = AppointmentModel(
        id: generatedId,
        userId: user.uid,
        serviceId: selectedService!.id,
        employeeId: selectedEmployee!.id,
        companyId: widget.selectedCompanyId!,
        availabilityId: selectedAvailabilityId ?? '',
        dateTime: appointmentDateTime,
        statut: 'En attente',
        notes: selectedNotes,
      );

      // Utiliser le service FirebaseInitializer qui gère les notifications
      final firebaseInitializer = FirebaseInitializer();
      final appointmentId = await firebaseInitializer.createAppointment(appointment);
      
      if (appointmentId != null) {
        print('✅ Rendez-vous créé avec notifications: $appointmentId');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Rendez-vous créé avec succès ! L\'employé a été notifié.'),
          backgroundColor: const Color(0xFF4CAF50),
        ),
      );
      } else {
        throw Exception('Erreur lors de la création du rendez-vous');
      }

      setState(() {
        selectedService = null;
        selectedEmployee = null;
        selectedDate = null;
        selectedTime = null;
        selectedNotes = null;
        availableTimes = [];
      });

      // Recharger les rendez-vous pour afficher le nouveau
      // Note: Les rendez-vous seront rechargés lors du retour à l'écran principal
    } catch (e) {
      print('Erreur lors de la création du rendez-vous: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la création: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  bool timeOfDayBefore(TimeOfDay a, TimeOfDay b) {
    return a.hour < b.hour || (a.hour == b.hour && a.minute < b.minute);
  }

  TimeOfDay addMinutesToTimeOfDay(TimeOfDay t, int minutes) {
    final total = t.hour * 60 + t.minute + minutes;
    return TimeOfDay(hour: total ~/ 60, minute: total % 60);
  }
}

class _ModernProfilePage extends StatelessWidget {
  final String clientName;
  final String clientEmail;
  final AuthService authService;

  const _ModernProfilePage({
    required this.clientName,
    required this.clientEmail,
    required this.authService,
  });

  void _showEditProfileDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Modifier le profil',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2196F3),
          ),
        ),
        content: Text(
          'Fonctionnalité de modification du profil en cours de développement...',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Changer le mot de passe',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: const Color(0xFF2196F3),
          ),
        ),
        content: Text(
          'Fonctionnalité de changement de mot de passe en cours de développement...',
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Fond dégradé
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF2196F3).withOpacity(0.12),
                const Color(0xFF1976D2).withOpacity(0.10),
                Colors.white
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête modernisé
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFF2196F3), const Color(0xFF1976D2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2196F3).withOpacity(0.10),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border:
                      Border.all(color: Color(0xFF2196F3).withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.white.withOpacity(0.18),
                      child: const Icon(Icons.person_rounded,
                          color: Colors.white, size: 32),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Mon profil',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Gérez vos informations',
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Informations du profil
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF2196F3).withOpacity(0.15),
                      blurRadius: 15,
                      offset: const Offset(0, 6),
                      spreadRadius: 1,
                    ),
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                  border: Border.all(
                      color: Color(0xFF2196F3).withOpacity(0.1), width: 1),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      CircleAvatar(
                        radius: 50,
                        backgroundColor:
                            const Color(0xFF2196F3).withOpacity(0.1),
                        child: Icon(Icons.person_rounded,
                            size: 50, color: const Color(0xFF2196F3)),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        clientName,
                        style: GoogleFonts.poppins(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        clientEmail,
                        style: GoogleFonts.poppins(
                          color: Colors.grey[700],
                        ),
                      ),
                      const SizedBox(height: 24),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2196F3).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.edit_rounded,
                              color: Color(0xFF2196F3)),
                        ),
                        title: Text('Modifier le profil'),
                        onTap: () {
                          _showEditProfileDialog(context);
                        },
                      ),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF2196F3).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.security_rounded,
                              color: Color(0xFF2196F3)),
                        ),
                        title: Text('Changer le mot de passe'),
                        onTap: () {
                          _showChangePasswordDialog(context);
                        },
                      ),
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.logout_rounded,
                              color: Colors.red),
                        ),
                        title: Text('Se déconnecter',
                            style: TextStyle(color: Colors.red)),
                        onTap: () async {
                          try {
                            // Afficher le dialog de chargement
                            showDialog(
                              context: context,
                              barrierDismissible: false,
                              builder: (context) => const Center(
                                  child: CircularProgressIndicator()),
                            );

                            // Déconnexion
                            await authService.signOut();

                            if (Navigator.of(context).mounted) {
                              // Fermer le dialog
                              Navigator.of(context).pop();

                              // Nettoyer la navigation et rediriger
                              Navigator.of(context).pushNamedAndRemoveUntil(
                                  '/login', (route) => false);
                            }
                          } catch (e) {
                            if (Navigator.of(context).mounted) {
                              // Fermer le dialog en cas d'erreur
                              Navigator.of(context).pop();

                              // Afficher l'erreur et rediriger quand même
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content:
                                      Text('Erreur lors de la déconnexion: $e'),
                                  backgroundColor: Colors.red,
                                ),
                              );

                              // Rediriger vers login
                              Navigator.of(context).pushNamedAndRemoveUntil(
                                  '/login', (route) => false);
                            }
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ModernStatCard extends StatefulWidget {
  final IconData icon;
  final String label;
  final int value;
  final Color color;

  const _ModernStatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  State<_ModernStatCard> createState() => _ModernStatCardState();
}

class _ModernStatCardState extends State<_ModernStatCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _pulseAnimation;
  late Animation<double> _scaleAnimation;
  int _previousValue = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.elasticOut),
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
  }

  @override
  void didUpdateWidget(_ModernStatCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != _previousValue) {
      _previousValue = widget.value;
      _controller.forward().then((_) => _controller.reverse());
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Transform.scale(
          scale: _scaleAnimation.value,
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Color(0xFF2196F3).withOpacity(0.10),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
              border: Border.all(color: Color(0xFF2196F3).withOpacity(0.08)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2196F3).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(widget.icon,
                          size: 20, color: const Color(0xFF2196F3)),
                    ),
                    const Spacer(),
                    Transform.scale(
                      scale: _pulseAnimation.value,
                      child: Text(
                        '${widget.value}',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFF2196F3),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  widget.label,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ModernServicesPage extends StatefulWidget {
  final List<ServiceModel> services;

  const _ModernServicesPage({
    required this.services,
  });

  @override
  State<_ModernServicesPage> createState() => _ModernServicesPageState();
}

class _ModernServicesPageState extends State<_ModernServicesPage>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
          parent: _animationController, curve: Curves.easeOut), // Plus rapide
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2), // Réduit le déplacement
      end: Offset.zero,
    ).animate(CurvedAnimation(
        parent: _animationController, curve: Curves.easeOut)); // Plus rapide
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _showServiceDetails(BuildContext context, ServiceModel service) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          service.nom,
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFF9800),
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Prix: ${service.prix} FCFA',
              style: GoogleFonts.poppins(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text(
              'Durée: ${service.duree} minutes',
              style: GoogleFonts.poppins(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            if (service.description != null &&
                service.description!.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                'Description:',
                style: GoogleFonts.poppins(
                    fontSize: 14, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                service.description!,
                style: GoogleFonts.poppins(fontSize: 14),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Fermer'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Navigation vers la page de réservation
              Navigator.of(context).pushNamed('/client', arguments: 2);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9800),
              foregroundColor: Colors.white,
            ),
            child: Text('Réserver ce service'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(
        position: _slideAnimation,
        child: Stack(children: [
          // Fond dégradé
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFFF9800).withOpacity(0.12),
                  const Color(0xFFF57C00).withOpacity(0.10),
                  Colors.white
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // En-tête modernisé
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFFF9800),
                        const Color(0xFFF57C00)
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF9800).withOpacity(0.10),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    border:
                        Border.all(color: Color(0xFF2196F3).withOpacity(0.08)),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 32,
                        backgroundColor: Colors.white.withOpacity(0.18),
                        child: const Icon(Icons.design_services_rounded,
                            color: Colors.white, size: 32),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nos Services',
                              style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Découvrez nos prestations',
                              style: GoogleFonts.poppins(
                                color: Colors.white70,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 32),
                // Liste des services
                if (widget.services.isEmpty)
                  Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.design_services_outlined,
                            size: 64, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'Aucun service disponible',
                          style: GoogleFonts.poppins(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: widget.services.map((service) {
                      return Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF9800).withOpacity(0.15),
                              blurRadius: 15,
                              offset: const Offset(0, 6),
                              spreadRadius: 1,
                            ),
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                          border: Border.all(
                              color: Color(0xFF2196F3).withOpacity(0.08)),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              // Afficher les détails du service
                              _showServiceDetails(context, service);
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(0xFFFF9800)
                                              .withOpacity(0.1),
                                          const Color(0xFFFF9800)
                                              .withOpacity(0.05)
                                        ],
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.design_services_rounded,
                                      size: 24,
                                      color: Color(0xFFFF9800),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          service.nom,
                                          style: GoogleFonts.poppins(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${service.prix} FCFA - ${service.duree} min',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                        if (service.description != null &&
                                            service.description!.isNotEmpty)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 4),
                                            child: Text(
                                              service.description!,
                                              style: GoogleFonts.poppins(
                                                fontSize: 11,
                                                color: Colors.grey[600],
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFF9800)
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                          color: Color(0xFF2196F3)
                                              .withOpacity(0.3)),
                                    ),
                                    child: Text(
                                      'Voir détails',
                                      style: GoogleFonts.poppins(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: const Color(0xFFFF9800),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          )
        ]),
      ),
    );
  }
}

class _ModernEmployeesPage extends StatelessWidget {
  final List<UserModel> employees;
  final Function(UserModel) onEmployeeSelected;
  final VoidCallback onShowBookingDialog;

  const _ModernEmployeesPage({
    required this.employees,
    required this.onEmployeeSelected,
    required this.onShowBookingDialog,
  });

  void _showEmployeeDetails(BuildContext context, UserModel employee) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: const Color(0xFF9C27B0).withOpacity(0.1),
              child: Text(
                employee.nom.substring(0, 1).toUpperCase(),
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9C27B0),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                employee.nom,
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9C27B0),
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF9C27B0).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.work_outline,
                    color: const Color(0xFF9C27B0),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Spécialité: ${employee.specialite ?? 'Expert'}',
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF9C27B0),
                    ),
                  ),
                ],
              ),
            ),
            if (employee.email != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.email_outlined,
                      color: Colors.grey[600],
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        employee.email!,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF4CAF50).withOpacity(0.3),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: const Color(0xFF4CAF50),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cliquez sur "Réserver" pour prendre un rendez-vous avec cet expert',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: const Color(0xFF4CAF50),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Fermer',
              style: GoogleFonts.poppins(
                color: Colors.grey[600],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              // Sélectionner automatiquement cet employé et ouvrir le formulaire de RDV
              onEmployeeSelected(employee);
              // Ouvrir le formulaire de prise de rendez-vous
              onShowBookingDialog();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF9C27B0),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Réserver avec cet expert',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Fond dégradé
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                const Color(0xFF9C27B0).withOpacity(0.12),
                const Color(0xFF7B1FA2).withOpacity(0.10),
                Colors.white
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        SingleChildScrollView(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // En-tête modernisé
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(28),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFF9C27B0), const Color(0xFF7B1FA2)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF9C27B0).withOpacity(0.10),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border:
                      Border.all(color: Color(0xFF2196F3).withOpacity(0.08)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 32,
                      backgroundColor: Colors.white.withOpacity(0.18),
                      child: const Icon(Icons.people_rounded,
                          color: Colors.white, size: 32),
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Nos Experts',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Rencontrez notre équipe',
                            style: GoogleFonts.poppins(
                              color: Colors.white70,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Liste des employés
              if (employees.isEmpty)
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline,
                          size: 64, color: Colors.grey[400]),
                      const SizedBox(height: 16),
                      Text(
                        'Aucun expert disponible',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700],
                        ),
                      ),
                    ],
                  ),
                )
              else
                Column(
                  children: employees.map((employee) {
                    return Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF9C27B0).withOpacity(0.15),
                            blurRadius: 15,
                            offset: const Offset(0, 6),
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                        border: Border.all(
                            color: Color(0xFF2196F3).withOpacity(0.08)),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            // Afficher les détails de l'expert
                            _showEmployeeDetails(context, employee);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor:
                                      const Color(0xFF9C27B0).withOpacity(0.1),
                                  child: Text(
                                    employee.nom.substring(0, 1).toUpperCase(),
                                    style: GoogleFonts.poppins(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: const Color(0xFF9C27B0),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        employee.nom,
                                        style: GoogleFonts.poppins(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        employee.specialite ?? 'Expert',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                      if (employee.email != null)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            employee.email!,
                                            style: GoogleFonts.poppins(
                                              fontSize: 11,
                                              color: Colors.grey[600],
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF9C27B0)
                                        .withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                        color:
                                            Color(0xFF2196F3).withOpacity(0.3)),
                                  ),
                                  child: Text(
                                    'Voir détails',
                                    style: GoogleFonts.poppins(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF9C27B0),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onSelected;
  const _SearchChip({required this.label, required this.selected, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    // supprimé: composant de chip de recherche non utilisé
    return const SizedBox.shrink();
  }
}
