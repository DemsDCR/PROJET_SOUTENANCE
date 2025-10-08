import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/appointment_model.dart';
import '../../models/service_model.dart';
import 'package:intl/intl.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart';
// FCM direct push invocation removed for stability; server-side/service hook can be added later
import '../../services/auth_service.dart';
import '../../services/multi_pme_data_service.dart';
import '../../services/notification_service.dart';
import 'employee_notifications_screen.dart';

class EmployeeHomeScreen extends StatefulWidget {
  const EmployeeHomeScreen({super.key, });

  @override
  State<EmployeeHomeScreen> createState() => _EmployeeHomeScreenState();
}

class _EmployeeHomeScreenState extends State<EmployeeHomeScreen> with TickerProviderStateMixin {
  // Couleurs modernes identiques au dashboard client
  final Color primaryColor = const Color(0xFF2196F3); // Bleu principal du thème
  final Color accentColor = const Color(0xFF1976D2); // Bleu foncé accent
  final Color backgroundColor = const Color(0xFFF7FAFC); // Gris très clair (même que client)
  final Color successColor = const Color(0xFF4CAF50);
  final Color warningColor = const Color(0xFFFF9800);
  final Color infoColor = const Color(0xFF2196F3);
  
  // Couleurs spécifiques du dashboard client pour la cohérence
  static const Color clientPrimaryColor = Color(0xFF667EEA);
  static const Color clientSecondaryColor = Color(0xFF764BA2);
  static const Color clientAccentColor = Color(0xFFF093FB);
  
  final AuthService _authService = AuthService();
  final MultiPmeDataService _dataService = MultiPmeDataService();
  final NotificationService _notificationService = NotificationService();
  
  String employeeName = 'Employé';
  String employeeEmail = '';
  String employeeId = '';
  String employeeSpecialite = '';
  String companyId = ''; // Ajout du companyId
  
  List<AppointmentModel> todayAppointments = [];
  List<AppointmentModel> upcomingAppointments = [];
  List<ServiceModel> myServices = [];
  
  bool isLoading = true;
  int selectedIndex = 0;
  int unreadNotifications = 0;
  bool isNotificationAnimating = false;

  final List<_NavigationItem> navItems = [
    _NavigationItem("Accueil", Icons.home),
    _NavigationItem("Mes Rendez-vous", Icons.calendar_today),
    _NavigationItem("Mon Profil", Icons.person),
    _NavigationItem("Mes Disponibilités", Icons.access_time),
    _NavigationItem("Calendrier", Icons.calendar_month),
    _NavigationItem("Déconnexion", Icons.logout),
  ];

  late AnimationController _animationController;
  late AnimationController _staggeredController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;
  late Animation<double> _scaleAnimation;

  DateTime? selectedDate;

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
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut), // Plus rapide que easeInOut
    );
    
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.2), // Réduit le déplacement
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOut));
    
    _scaleAnimation = Tween<double>(begin: 0.9, end: 1.0).animate( // Réduit l'échelle
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );
    
    // Initialiser les données et écouter les notifications
    _initializeData();
    
    // Démarrer les animations immédiatement
    _animationController.forward();
    _staggeredController.forward();

    _registerFcmToken();

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        print('Notification reçue en premier plan: ${message.notification!.title}');
        
        // Feedback visuel avec SnackBar coloré
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.white),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        message.notification!.title ?? 'Nouvelle notification',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      if (message.notification!.body != null)
                        Text(
                          message.notification!.body!,
                          style: TextStyle(fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF2196F3),
            duration: Duration(seconds: 4),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
        
        // Mettre à jour le compteur de notifications
        _listenNotifications();
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      print('Notification cliquée: ${message.data}');
    });

    _requestNotificationPermission();
  }

  void _listenNotifications() {
    final user = _authService.currentUser;
    if (user == null || companyId.isEmpty) return;
    
    print(' Écoute des notifications pour l\'employé: ${user.uid} dans company: $companyId');
    
    // Utiliser le service de notifications unifié
    _notificationService.listenToNotifications(
      userId: user.uid,
      companyId: companyId,
    ).listen(
      (notifications) {
        final newCount = notifications.where((n) => !n.read).length;
        print('Notifications non lues: $newCount');
        
        if (newCount > unreadNotifications) {
          // Nouvelle notification reçue
          setState(() {
            unreadNotifications = newCount;
            isNotificationAnimating = true;
          });
          print('Nouvelle notification reçue! Total: $newCount');
          
          // Arrêter l'animation immédiatement pour de meilleures performances
          if (mounted) {
            setState(() {
              isNotificationAnimating = false;
            });
          }
        } else {
          setState(() {
            unreadNotifications = newCount;
          });
        }
      },
      onError: (error) {
        print(' Erreur lors de l\'écoute des notifications: $error');
        // Fallback vers l'ancienne méthode si le service échoue
        _listenNotificationsFallback();
      },
    );
  }
  
  // Méthode de fallback si le service de notifications échoue
  void _listenNotificationsFallback() {
    final user = _authService.currentUser;
    if (user == null || companyId.isEmpty) return;
    
    FirebaseFirestore.instance
      .collection('companies')
      .doc(companyId)
      .collection('notifications')
      .where('userId', isEqualTo: user.uid)
      .where('read', isEqualTo: false)
      .snapshots()
      .listen((snapshot) {
        final newCount = snapshot.docs.length;
        setState(() {
          unreadNotifications = newCount;
        });
      });
  }
  
  // Initialiser les données de base
  Future<void> _initializeData() async {
    try {
      // Charger les informations de base de l'employé
      await _loadEmployeeInfo();
      
      // Écouter les notifications
      _listenNotifications();
      
      print(' Données initialisées pour l\'employé');
    } catch (e) {
      print(' Erreur lors de l\'initialisation des données: $e');
    }
  }

  @override
  void dispose() {
    _animationController.dispose();
    _staggeredController.dispose();
    super.dispose();
  }



  Future<void> _requestNotificationPermission() async {
    await FirebaseMessaging.instance.requestPermission();
  }

  Future<void> _registerFcmToken() async {
    final user = _authService.currentUser;
    if (user == null) return;
    
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token != null) {
        // Mettre à jour le token FCM dans la collection users principale
        await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
          'fcmToken': token,
        });
        print(' Token FCM enregistré pour l\'employé: ${user.uid}');
      }
    } catch (e) {
      print(' Erreur lors de l\'enregistrement du token FCM: $e');
    }
  }

 Future<void> _loadEmployeeInfo() async {
  try {
    print(' Début du chargement des infos employé...');
    
    setState(() => isLoading = true);

    final user = _authService.currentUser;
    if (user == null) {
      print(' Aucun utilisateur connecté');
      setState(() => isLoading = false);
      return;
    }

    // Récupérer le profil global
    final globalUserDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    if (!globalUserDoc.exists) {
      throw Exception('Profil utilisateur non trouvé dans la collection globale');
    }

    final globalUserData = globalUserDoc.data()!;
    final role = globalUserData['role'] as String?;
    final globalCompanyId = globalUserData['companyId'] as String?;

    if (role != 'employee' && role != 'admin') {
      throw Exception('Utilisateur non autorisé: rôle $role');
    }

    if (globalCompanyId == null || globalCompanyId.isEmpty) {
      throw Exception('Aucune entreprise associée à cet employé');
    }
      
      // 2. Rechercher l'employé dans les entreprises
      String? foundCompanyId;
      Map<String, dynamic>? foundEmployeeData;
      
      if (globalCompanyId != null && globalCompanyId.isNotEmpty) {
        // L'utilisateur a déjà un companyId, vérifier s'il existe
        print(' Vérification de l\'entreprise existante: $globalCompanyId');
        
            final employeeDoc = await FirebaseFirestore.instance
        .collection('companies')
        .doc(globalCompanyId)
        .collection('users')
        .doc(user.uid)
        .get();
            
            if (employeeDoc.exists) {
          foundCompanyId = globalCompanyId;
          foundEmployeeData = employeeDoc.data()!;
          print(' Employé trouvé dans l\'entreprise existante: $globalCompanyId');
              } else {
          print(' Employé non trouvé dans l\'entreprise $globalCompanyId, recherche dans toutes les entreprises...');
        }if (!employeeDoc.exists) {
      throw Exception('Employé non trouvé dans l\'entreprise $globalCompanyId');
    }

      }
      
      // 3. Si pas trouvé, rechercher dans toutes les entreprises
      if (foundCompanyId == null) {
        print(' Recherche dans toutes les entreprises...');
        
          final companiesSnapshot = await FirebaseFirestore.instance
              .collection('companies')
            .limit(50)
              .get();

        for (var companyDoc in companiesSnapshot.docs) {
            try {
              final employeeDoc = await FirebaseFirestore.instance
                  .collection('companies')
                  .doc(companyDoc.id)
                  .collection('users')
                  .doc(user.uid)
                  .get();
              
              if (employeeDoc.exists) {
              foundCompanyId = companyDoc.id;
              foundEmployeeData = employeeDoc.data()!;
              print(' Employé trouvé dans l\'entreprise: ${companyDoc.data()['name'] ?? 'Inconnue'} ($foundCompanyId)');
              break;
            }
            } catch (e) {
              print(' Erreur lors de la vérification de ${companyDoc.id}: $e');
            continue;
          }
        }
      }

      // 4. Traitement du résultat
      if (foundCompanyId != null && foundEmployeeData != null) {
        print(' Traitement des informations employé trouvées...');
        
        // Mettre à jour le companyId dans la collection globale si nécessaire
        if (globalCompanyId != foundCompanyId) {
          print(' Mise à jour du companyId global: $globalCompanyId → $foundCompanyId');
              await FirebaseFirestore.instance
                  .collection('users')
                  .doc(user.uid)
                  .update({
                'companyId': foundCompanyId,
                'updatedAt': FieldValue.serverTimestamp(),
              });
        }
        
        // Mettre à jour l'état local
          setState(() {
            employeeName = foundEmployeeData!['nom'] ?? 'Employé';
            employeeEmail = foundEmployeeData!['email'] ?? user.email ?? '';
            employeeId = user.uid;
            employeeSpecialite = foundEmployeeData!['specialite'] ?? '';
            companyId = foundCompanyId!;
          });
        
        print(' Infos employé chargées: $employeeName, $employeeSpecialite, $companyId');
        
        // Charger les données associées
        await _loadAppointments();
        await _loadServices();
        
        // Fin du chargement réussi
        if (mounted) {
          setState(() {
            isLoading = false;
          });
        }
        return;
      }
      
      // 5. Gestion de l'erreur - Employé non trouvé
      print(' Employé non trouvé dans aucune entreprise');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
        
        // Afficher un message d'erreur avec options
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Problème de connexion'),
                ],
              ),
              content: Text(
                'Votre compte employé n\'est associé à aucune entreprise. '
                'Veuillez contacter votre administrateur ou essayer de vous reconnecter.',
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    _loadEmployeeInfo(); // Réessayer
                  },
                  child: Text('Réessayer'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    Navigator.of(context).pop();
                    await _authService.signOut();
                    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: Text('Déconnexion'),
                ),
              ],
            );
          },
        );
      }
      
    } catch (e) {
      print(' Erreur lors du chargement des infos employé: $e');
      if (mounted) {
        setState(() {
          isLoading = false;
        });
        
        // Afficher un message d'erreur avec option de réessayer
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors du chargement: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 8),
            action: SnackBarAction(
              label: 'Réessayer',
              textColor: Colors.white,
              onPressed: () => _loadEmployeeInfo(),
            ),
          ),
        );
      }
    }
  }



  Future<void> _loadAppointments() async {
    try {
      if (employeeId.isEmpty || companyId.isEmpty) {
        print(' employeeId ou companyId manquant, impossible de charger les rendez-vous');
        return;
      }
      
      print(' Chargement des rendez-vous pour l\'employé $employeeId dans l\'entreprise $companyId');
      
      // Utiliser le service multi-PME pour récupérer les rendez-vous
      final allAppointments = await _dataService.getEmployeeAppointments(employeeId, companyId);
      
      if (allAppointments.isEmpty) {
        print(' Aucun rendez-vous trouvé');
        setState(() {
          todayAppointments = [];
          upcomingAppointments = [];
        });
        return;
      }
      
      print(' ${allAppointments.length} rendez-vous récupérés');
      
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      
      setState(() {
        todayAppointments = allAppointments
            .where((appointment) {
              if (appointment.dateTime == null) return false;
              final appointmentDate = DateTime(
                appointment.dateTime!.year,
                appointment.dateTime!.month,
                appointment.dateTime!.day,
              );
              return appointmentDate.isAtSameMomentAs(today);
            })
            .toList();
        
        upcomingAppointments = allAppointments
            .where((appointment) {
              if (appointment.dateTime == null) return false;
              return appointment.dateTime!.isAfter(now);
            })
            .toList();
      });
      
    } catch (e) {
      print(' Erreur lors du chargement des rendez-vous: $e');
      setState(() {
        todayAppointments = [];
        upcomingAppointments = [];
      });
    }
  }



  Future<void> _loadServices() async {
    try {
      if (companyId.isEmpty) {
        print(' companyId manquant, impossible de charger les services');
        return;
      }
      
      print(' Chargement des services pour l\'entreprise: $companyId');
      
      // Utiliser le service multi-PME pour récupérer les services
      final services = await _dataService.getCompanyServices(companyId);
      
      print(' ${services.length} services récupérés');
      
      setState(() {
        myServices = services;
      });
      
    } catch (e) {
      print(' Erreur lors du chargement des services: $e');
      setState(() {
        myServices = [];
      });
    }
  }



  Future<void> _refreshAppointments() async {
    await _loadAppointments();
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
          title: Text(
            'Espace Employé',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
              fontSize: 20,
              color: Colors.white,
            ),
          ),
          backgroundColor: primaryColor,
          elevation: 0,
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                borderRadius: BorderRadius.circular(12),
              ),
              child: IconButton(
                icon: const Icon(Icons.refresh, color: Colors.white),
                onPressed: () async {
                  setState(() { isLoading = true; });
                  await _loadEmployeeInfo();
                  setState(() { isLoading = false; });
                },
                tooltip: 'Actualiser',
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
                    icon: AnimatedContainer(
                      duration: Duration(milliseconds: 300),
                      transform: isNotificationAnimating 
                        ? (Matrix4.identity()..scale(1.2))
                        : Matrix4.identity(),
                      child: Icon(
                        Icons.notifications_outlined, 
                        color: isNotificationAnimating ? Colors.yellow : Colors.white,
                      ),
                    ),
                    onPressed: () async {
                      final result = await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => EmployeeNotificationsScreen(companyId: companyId)),
                      );
                      
                      // Recharger les notifications quand on revient
                      if (result == true) {
                        _listenNotifications();
                      }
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
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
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
                    builder: (context) => const Center(child: CircularProgressIndicator()),
                  );
                    
                    // Déconnexion
                    await _authService.signOut();
                    
                  if (mounted) {
                      // Fermer le dialog
                      Navigator.of(context).pop();
                      
                      // Nettoyer la navigation et rediriger
                      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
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
                      Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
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
                // Section profil employé modernisée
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
                                  Icons.work_rounded,
                                  size: 28,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      employeeName,
                                      style: GoogleFonts.poppins(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 10,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.2),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        employeeSpecialite.isNotEmpty ? employeeSpecialite : 'Employé',
                                        style: GoogleFonts.poppins(
                                          color: Colors.white,
                                          fontSize: 18,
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
                            employeeEmail,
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
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: selectedIndex == index ? accentColor.withOpacity(0.08) : Colors.transparent,
                        ),
                        child: ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: selectedIndex == index ? accentColor : backgroundColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              navItems[index].icon,
                              color: selectedIndex == index ? Colors.white : Colors.grey[700],
                              size: 20,
                            ),
                          ),
                          title: Text(
                            navItems[index].title,
                            style: TextStyle(
                              fontWeight: selectedIndex == index ? FontWeight.w600 : FontWeight.w500,
                              color: selectedIndex == index ? accentColor : Colors.grey[700],
                              fontSize: 15,
                            ),
                          ),
                          selected: selectedIndex == index,
                          onTap: () async {
                            if (index == navItems.length - 1) { // Déconnexion
                              try {
                                // Afficher le dialog de chargement
                              showDialog(
                                context: context,
                                barrierDismissible: false,
                                builder: (context) => const Center(child: CircularProgressIndicator()),
                              );
                                
                                // Déconnexion
                                await _authService.signOut();
                                
                              if (mounted) {
                                  // Fermer le dialog
                                  Navigator.of(context).pop();
                                  
                                  // Nettoyer la navigation et rediriger
                                  Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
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
                                  Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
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
                _ModernEmployeeDashboardHome(
                  employeeName: employeeName,
                  employeeSpecialite: employeeSpecialite,
                  todayAppointments: todayAppointments,
                  upcomingAppointments: upcomingAppointments,
                  onNavigateToAppointments: () {
                    setState(() => selectedIndex = 1);
                  },
                  onNavigateToProfile: () {
                    setState(() => selectedIndex = 2);
                  },
                  onNavigateToServices: () {
                    setState(() => selectedIndex = 3);
                  },
                  isLoading: isLoading,
                  staggeredController: _staggeredController,
                  delay: 0.0,
                ),
                _ModernAppointmentsPage(
                  todayAppointments: todayAppointments,
                  upcomingAppointments: upcomingAppointments,
                  onRefresh: _loadAppointments,
                ),
                _ModernProfilePage(
                  employeeName: employeeName,
                  employeeEmail: employeeEmail,
                  employeeSpecialite: employeeSpecialite,
                ),
                _AvailabilityPage(employeeId: employeeId, companyId: companyId, mainColor: primaryColor),
                _ModernCalendarPage(employeeId: employeeId, companyId: companyId, primaryColor: primaryColor),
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
        selectedItemColor: primaryColor,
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
            icon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.access_time_rounded),
            label: 'Disponibilités',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_month_rounded),
            label: 'Calendrier',
          ),
        ],
      ),
    );
  }
}

class _NavigationItem {
  final String title;
  final IconData icon;
  _NavigationItem(this.title, this.icon);
}

class _ModernEmployeeDashboardHome extends StatefulWidget {
  final String employeeName;
  final String employeeSpecialite;
  final List<AppointmentModel> todayAppointments;
  final List<AppointmentModel> upcomingAppointments;
  final VoidCallback onNavigateToAppointments;
  final VoidCallback onNavigateToProfile;
  final VoidCallback onNavigateToServices;
  final bool isLoading;
  final AnimationController staggeredController;
  final double delay;

  const _ModernEmployeeDashboardHome({
    required this.employeeName,
    required this.employeeSpecialite,
    required this.todayAppointments,
    required this.upcomingAppointments,
    required this.onNavigateToAppointments,
    required this.onNavigateToProfile,
    required this.onNavigateToServices,
    required this.isLoading,
    required this.staggeredController,
    this.delay = 0.0,
  });

  @override
  State<_ModernEmployeeDashboardHome> createState() => _ModernEmployeeDashboardHomeState();
}

class _ModernEmployeeDashboardHomeState extends State<_ModernEmployeeDashboardHome> with TickerProviderStateMixin {
  // Couleurs spécifiques du dashboard client pour la cohérence
  static const Color clientPrimaryColor = Color(0xFF667EEA);
  static const Color clientSecondaryColor = Color(0xFF764BA2);
  static const Color clientAccentColor = Color(0xFFF093FB);
  
  late AnimationController _pulseController;
  late AnimationController _hoverController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _hoverAnimation;

  @override
  void initState() {
    super.initState();
    
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _pulseAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _hoverAnimation = Tween<double>(
      begin: 1.0,
      end: 1.02,
    ).animate(CurvedAnimation(
      parent: _hoverController,
      curve: Curves.easeInOut,
    ));

    _pulseController.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Afficher l'indicateur de chargement si nécessaire
    if (widget.isLoading) {
      return Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF667EEA).withOpacity(0.12),
              const Color(0xFFF093FB).withOpacity(0.10),
              Colors.white
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(
                  Theme.of(context).colorScheme.primary,
                ),
                strokeWidth: 3,
              ),
              const SizedBox(height: 24),
              Text(
                'Chargement des informations...',
                style: GoogleFonts.poppins(
                  fontSize: 16,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Stack(
      children: [
        // Fond dégradé sur toute la page - même style que le dashboard client
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                clientPrimaryColor.withOpacity(0.12),
                clientSecondaryColor.withOpacity(0.10),
                clientAccentColor.withOpacity(0.08),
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
              // Header stylisé
              SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.5),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: widget.staggeredController,
                  curve: Interval(
                    widget.delay.clamp(0.0, 0.95),
                    (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: widget.staggeredController,
                    curve: Interval(
                      widget.delay.clamp(0.0, 0.95),
                      (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                      curve: Curves.easeInOut,
                    )),
                  ),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                                radius: 32,
                                backgroundColor: Colors.white,
                          child: Icon(Icons.work, color: Theme.of(context).colorScheme.primary, size: 32),
                        ),
                        const SizedBox(width: 18),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Bonjour, ${widget.employeeName} !',
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 0.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                widget.employeeSpecialite,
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
                ),
              ),
              const SizedBox(height: 32),
              
              // Statistiques modernes
              SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: widget.staggeredController,
                  curve: Interval(
                    widget.delay.clamp(0.0, 0.95),
                    (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: widget.staggeredController,
                    curve: Interval(
                      widget.delay.clamp(0.0, 0.95),
                      (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                      curve: Curves.easeInOut,
                    )),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Statistiques',
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _ModernStatCard(
                              icon: Icons.calendar_today,
                              value: '${widget.todayAppointments.length}',
                              label: 'RDV Aujourd\'hui',
                              color: Theme.of(context).colorScheme.primary,
                              delay: widget.delay,
                              controller: widget.staggeredController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ModernStatCard(
                              icon: Icons.schedule,
                              value: '${widget.upcomingAppointments.length}',
                              label: 'RDV à venir',
                              color: Theme.of(context).colorScheme.secondary,
                              delay: widget.delay + 0.1,
                              controller: widget.staggeredController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ModernStatCard(
                              icon: Icons.check_circle,
                              value: '0',
                              label: 'Terminés',
                              color: Colors.green,
                              delay: widget.delay + 0.2,
                              controller: widget.staggeredController,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              
              // Actions rapides modernes
              SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: widget.staggeredController,
                  curve: Interval(
                    widget.delay.clamp(0.0, 0.95),
                    (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: widget.staggeredController,
                    curve: Interval(
                      widget.delay.clamp(0.0, 0.95),
                      (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                      curve: Curves.easeInOut,
                    )),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Actions rapides',
                        style: GoogleFonts.poppins(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: _ModernActionCard(
                              icon: Icons.calendar_today,
                              title: 'Mes rendez-vous',
                              subtitle: 'Voir mes RDV',
                              color: Theme.of(context).colorScheme.primary,
                              onTap: widget.onNavigateToAppointments,
                              delay: widget.delay,
                              controller: widget.staggeredController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ModernActionCard(
                              icon: Icons.person,
                              title: 'Mon profil',
                              subtitle: 'Gérer profil',
                              color: Theme.of(context).colorScheme.secondary,
                              onTap: widget.onNavigateToProfile,
                              delay: widget.delay + 0.1,
                              controller: widget.staggeredController,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _ModernActionCard(
                              icon: Icons.design_services,
                              title: 'Disponibilités',
                              subtitle: 'Ajouter disponibilités',
                              color: Colors.orange,
                              onTap: widget.onNavigateToServices,
                              delay: widget.delay + 0.2,
                              controller: widget.staggeredController,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _ModernActionCard(
                              icon: Icons.settings,
                              title: 'Paramètres',
                              subtitle: 'Configuration',
                              color: Colors.green,
                              onTap: () {},
                              delay: widget.delay + 0.3,
                              controller: widget.staggeredController,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              
              // Rendez-vous d'aujourd'hui
              SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: widget.staggeredController,
                  curve: Interval(
                    widget.delay.clamp(0.0, 0.95),
                    (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: widget.staggeredController,
                    curve: Interval(
                      widget.delay.clamp(0.0, 0.95),
                      (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                      curve: Curves.easeInOut,
                    )),
                  ),
                  child: _buildTodayAppointments(widget.todayAppointments),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTodayAppointments(List<AppointmentModel> filtered) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Rendez-vous aujourd\'hui',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: widget.onNavigateToAppointments,
              child: Text(
                'Voir tout',
                style: TextStyle(color: Theme.of(context).colorScheme.primary),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.calendar_today_outlined,
                  size: 48,
                  color: Colors.grey[400],
                ),
                const SizedBox(height: 16),
                Text(
                  'Aucun rendez-vous',
                  style: GoogleFonts.poppins(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[600],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Aucun rendez-vous pour aujourd\'hui.',
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          )
        else
          Column(
            children: filtered.asMap().entries.map((entry) {
              final index = entry.key;
              final appointment = entry.value;
              return SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.3),
                  end: Offset.zero,
                ).animate(CurvedAnimation(
                  parent: widget.staggeredController,
                  curve: Interval(
                    (widget.delay + (index * 0.1)).clamp(0.0, 0.95),
                    (widget.delay + (index * 0.1) + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                    curve: Curves.easeOutCubic,
                  ),
                )),
                child: FadeTransition(
                  opacity: Tween<double>(
                    begin: 0.0,
                    end: 1.0,
                  ).animate(CurvedAnimation(
                    parent: widget.staggeredController,
                    curve: Interval(
                      (widget.delay + (index * 0.1)).clamp(0.0, 0.95),
                      (widget.delay + (index * 0.1) + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
                      curve: Curves.easeInOut,
                    )),
                  ),
                  child: _ModernAppointmentCard(
                    appointment: appointment,
                    onTap: () => widget.onNavigateToAppointments(),
                  ),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }
}

class _ModernStatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final double delay;
  final AnimationController controller;

  const _ModernStatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    required this.delay,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.5),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: controller,
        curve: Interval(
          delay.clamp(0.0, 0.95),
          (delay + 0.3).clamp(delay.clamp(0.0, 0.95) + 0.01, 1.0),
          curve: Curves.easeOutCubic,
        ),
      )),
      child: FadeTransition(
        opacity: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: controller,
          curve: Interval(
            delay.clamp(0.0, 0.95),
            (delay + 0.3).clamp(delay.clamp(0.0, 0.95) + 0.01, 1.0),
            curve: Curves.easeInOut,
          )),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.18),
                spreadRadius: 2,
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
            border: Border.all(color: color.withOpacity(0.12), width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    boxShadow: [
                      BoxShadow(
                        color: color.withOpacity(0.18),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(icon, size: 28, color: Colors.white),
                ),
                const SizedBox(height: 12),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[800],
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ModernActionCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  final double delay;
  final AnimationController controller;

  const _ModernActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
    required this.delay,
    required this.controller,
  });

  @override
  State<_ModernActionCard> createState() => _ModernActionCardState();
}

class _ModernActionCardState extends State<_ModernActionCard> with SingleTickerProviderStateMixin {
  late AnimationController _hoverController;
  late Animation<double> _scaleAnimation;
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _hoverController = AnimationController(
      duration: const Duration(milliseconds: 200),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _hoverController,
      curve: Curves.easeInOut,
    ));
  }

  @override
  void dispose() {
    _hoverController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 0.5),
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: widget.controller,
        curve: Interval(
          widget.delay.clamp(0.0, 0.95),
          (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
          curve: Curves.easeOutCubic,
        ),
      )),
      child: FadeTransition(
        opacity: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(CurvedAnimation(
          parent: widget.controller,
          curve: Interval(
            widget.delay.clamp(0.0, 0.95),
            (widget.delay + 0.3).clamp(widget.delay.clamp(0.0, 0.95) + 0.01, 1.0),
            curve: Curves.easeInOut,
          )),
        ),
        child: AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: GestureDetector(
                onTap: widget.onTap,
                onTapDown: (_) {
                  setState(() => _isHovered = true);
                  _hoverController.forward();
                },
                onTapUp: (_) {
                  setState(() => _isHovered = false);
                  _hoverController.reverse();
                },
                onTapCancel: () {
                  setState(() => _isHovered = false);
                  _hoverController.reverse();
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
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
                  child: Column(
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
            );
          },
        ),
      ),
    );
  }
}

class _ModernAppointmentCard extends StatelessWidget {
  final AppointmentModel appointment;
  final VoidCallback onTap;
  final bool showActions;
  final Function(String)? onStatusUpdate;
  final VoidCallback? onDelete;

  const _ModernAppointmentCard({
    required this.appointment,
    required this.onTap,
    this.showActions = false,
    this.onStatusUpdate,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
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
                        'RDV #${appointment.id.length >= 8 ? appointment.id.substring(0, 8) : appointment.id}',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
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
                Icon(Icons.person, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Text(
                  'Client ID: ${appointment.userId.length >= 8 ? appointment.userId.substring(0, 8) : appointment.userId}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                const Spacer(),
                Icon(Icons.design_services, size: 16, color: Colors.grey[600]),
                const SizedBox(width: 8),
                Text(
                  'Service ID: ${appointment.serviceId.length >= 8 ? appointment.serviceId.substring(0, 8) : appointment.serviceId}',
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
            if (showActions) ...[
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Sélecteur de statut
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: appointment.statut,
                        items: ['En attente', 'Confirmé', 'Annulé', 'Terminé'].map((status) => DropdownMenuItem(
                          value: status,
                          child: Text(
                            status,
                            style: GoogleFonts.poppins(fontSize: 12),
                          ),
                        )).toList(),
                        onChanged: onStatusUpdate != null ? (newStatus) {
                          if (newStatus != null) {
                            onStatusUpdate!(newStatus);
                          }
                        } : null,
                        underline: Container(),
                        icon: Icon(Icons.arrow_drop_down, size: 16),
                      ),
                    ),
                  ),
                  
                  // Actions
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: Icon(Icons.edit, color: Theme.of(context).colorScheme.primary, size: 20),
                        tooltip: 'Modifier',
                        onPressed: () {
                          _showEditAppointmentDialog(context, appointment, onTap);
                        },
                      ),
                      if (onDelete != null)
                        IconButton(
                          icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                          tooltip: 'Supprimer',
                          onPressed: () {
                            _showDeleteAppointmentDialog(context, appointment, onDelete!);
                          },
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'confirmé':
        return Colors.green;
      case 'en_attente':
        return Colors.orange;
      case 'annulé':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}

class _AppointmentsPage extends StatefulWidget {
  final List<AppointmentModel> todayAppointments;
  final List<AppointmentModel> upcomingAppointments;
  final VoidCallback onRefresh;

  const _AppointmentsPage({
    required this.todayAppointments,
    required this.upcomingAppointments,
    required this.onRefresh,
  });

  @override
  State<_AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<_AppointmentsPage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;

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
    _fadeController.forward();
    _slideController.forward();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: FadeTransition(
            opacity: _fadeController,
            child: Text('Mes rendez-vous'),
          ),
          backgroundColor: Theme.of(context).colorScheme.primary,
          bottom: TabBar(
            tabs: [
              Tab(text: 'Aujourd\'hui (${widget.todayAppointments.length})'),
              Tab(text: 'À venir (${widget.upcomingAppointments.length})'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildAppointmentsList(widget.todayAppointments, 'Aujourd\'hui'),
            _buildAppointmentsList(widget.upcomingAppointments, 'À venir'),
          ],
        ),
      ),
    );
  }

  Widget _buildAppointmentsList(List<AppointmentModel> appointments, String title) {
    if (appointments.isEmpty) {
      return FadeTransition(
        opacity: _fadeController,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.event_busy,
                size: 64,
                color: Colors.grey[400],
              ),
              const SizedBox(height: 16),
              Text(
                'Aucun rendez-vous $title',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: appointments.length,
      itemBuilder: (context, index) {
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.3),
            end: Offset.zero,
          ).animate(CurvedAnimation(
            parent: _slideController,
            curve: Interval(
              index / appointments.length,
              (index + 1) / appointments.length,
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
                index / appointments.length,
                (index + 1) / appointments.length,
                curve: Curves.easeInOut,
              ),
            )),
            child: _ModernAppointmentCard(
              appointment: appointments[index],
              onTap: () {},
            ),
          ),
        );
      },
    );
  }
}

class _ProfilePage extends StatefulWidget {
  final String employeeName;
  final String employeeEmail;
  final String employeeSpecialite;

  const _ProfilePage({
    required this.employeeName,
    required this.employeeEmail,
    required this.employeeSpecialite,
  });

  @override
  State<_ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<_ProfilePage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;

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
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Photo de profil
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.5),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: Curves.easeOutCubic,
            )),
            child: FadeTransition(
              opacity: _fadeController,
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: 1.0 + (_pulseController.value * 0.02),
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                      child: Icon(
                        Icons.person,
                        size: 60,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Informations
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: const Interval(0.2, 0.8, curve: Curves.easeOutCubic),
            )),
            child: FadeTransition(
              opacity: Tween<double>(
                begin: 0.0,
                end: 1.0,
              ).animate(CurvedAnimation(
                parent: _fadeController,
                curve: const Interval(0.2, 0.8, curve: Curves.easeInOut),
              )),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _ProfileInfoTile(
                        icon: Icons.person,
                        title: 'Nom',
                        value: widget.employeeName,
                      ),
                      const Divider(),
                      _ProfileInfoTile(
                        icon: Icons.email,
                        title: 'Email',
                        value: widget.employeeEmail,
                      ),
                      const Divider(),
                      _ProfileInfoTile(
                        icon: Icons.school,
                        title: 'Spécialité',
                        value: widget.employeeSpecialite,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Actions
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic),
            )),
            child: FadeTransition(
              opacity: Tween<double>(
                begin: 0.0,
                end: 1.0,
              ).animate(CurvedAnimation(
                parent: _fadeController,
                curve: const Interval(0.4, 1.0, curve: Curves.easeInOut),
              )),
              child: ElevatedButton.icon(
  onPressed: () {
    _showChangePasswordDialog(context);
  },
  icon: const Icon(Icons.lock_outline),
  label: const Text('Modifier le mot de passe'),
  style: ElevatedButton.styleFrom(
    backgroundColor: Theme.of(context).colorScheme.primary,
    foregroundColor: Colors.white,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
  ),
),

            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileInfoTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Color? iconColor;

  const _ProfileInfoTile({
    required this.icon,
    required this.title,
    required this.value,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor ?? Theme.of(context).colorScheme.primary),
      title: Text(title),
      subtitle: Text(value),
    );
  }
}

class _ServicesPage extends StatelessWidget {
  final List<ServiceModel> services;

  const _ServicesPage({required this.services});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Mes services'),
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: services.length,
        itemBuilder: (context, index) {
          final service = services[index];
          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: ListTile(
              leading: Icon(Icons.design_services, color: Theme.of(context).colorScheme.primary),
              title: Text(service.nom),
              subtitle: Text('${service.prix} FCFA - ${service.duree} min'),
              trailing: Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {},
            ),
          );
        },
      ),
    );
  }
}

class _AvailabilityPage extends StatefulWidget {
  final String employeeId;
  final String companyId;
  final Color mainColor;
  const _AvailabilityPage({required this.employeeId, required this.companyId, required this.mainColor});

  @override
  State<_AvailabilityPage> createState() => _AvailabilityPageState();
}

class _AvailabilityPageState extends State<_AvailabilityPage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;
  List<Map<String, dynamic>> availabilities = [];
  bool isLoading = true;
  String selectedDay = 'Lundi';
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  bool isRecurring = false;
  bool isAddingAvailability = false;
  final List<String> days = [
    'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'
  ];
  DateTime? selectedDate;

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
    
    _loadAvailabilities();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  /// Convertit une chaîne de temps (HH:MM) en minutes depuis minuit
  int _parseTimeToMinutes(String time) {
    try {
      final parts = time.split(':');
      if (parts.length == 2) {
        final hour = int.parse(parts[0]);
        final minute = int.parse(parts[1]);
        return hour * 60 + minute;
      }
    } catch (e) {
      print('Erreur lors du parsing du temps: $e');
    }
    return 0;
  }

  Future<void> _loadAvailabilities() async {
    setState(() { isLoading = true; });
    try {
      // Utiliser la nouvelle structure companies
      final snapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId) // Assurez-vous que companyId est disponible
          .collection('users')
          .doc(widget.employeeId)
          .collection('availabilities')
          .orderBy('dayOfWeek')
          .orderBy('startTime')
          .get();
      setState(() {
        // Adapter le format des données à la nouvelle structure
        availabilities = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'day': data['dayOfWeek'] ?? data['day'] ?? '', // Compatibilité avec l'ancien format
            'start': data['startTime'] ?? data['start'] ?? '',
            'end': data['endTime'] ?? data['end'] ?? '',
            'startHour': _parseTimeToMinutes(data['startTime'] ?? data['start'] ?? ''),
            'endHour': _parseTimeToMinutes(data['endTime'] ?? data['end'] ?? ''),
            'date': data['date'],
            'recurring': data['recurring'] ?? false,
          };
        }).toList();
        isLoading = false;
      });
    } catch (e) {
      setState(() { isLoading = false; });
      if (mounted) {
        final errorMsg = e.toString();
        if (errorMsg.contains('The query requires an index')) {
          final uriMatch = RegExp(r'(https://console\.firebase\.google\.com/[^\s]+)').firstMatch(errorMsg);
          final indexLink = uriMatch != null ? uriMatch.group(0) : null;
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('Index Firestore manquant'),
              content: Text(
                'Un index Firestore est nécessaire pour afficher les créneaux.\n'
                + (indexLink != null ? 'Clique ici pour le créer :\n$indexLink' : 'Va dans la console Firestore > Indexes.') + '\n'
                + 'Une fois l\'index créé et actif, clique sur "Réessayer".'
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Annuler'),
                ),
                ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _loadAvailabilities();
                  },
                  child: Text('Réessayer'),
                ),
              ],
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Erreur lors du chargement: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: FadeTransition(
          opacity: _fadeController,
          child: Text('Mes disponibilités', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        ),
        backgroundColor: widget.mainColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAvailabilities,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAvailabilities,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // En-tête avec statistiques
                    SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, -0.3),
                        end: Offset.zero,
                      ).animate(CurvedAnimation(
                        parent: _slideController,
                        curve: Curves.easeOutCubic,
                      )),
                      child: FadeTransition(
                        opacity: _fadeController,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: widget.mainColor,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  AnimatedBuilder(
                                    animation: _pulseController,
                                    builder: (context, child) {
                                      return Transform.scale(
                                        scale: 1.0 + (_pulseController.value * 0.05),
                                        child: Container(
                                          padding: const EdgeInsets.all(12),
                                          decoration: BoxDecoration(
                                            color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: const Icon(
                                            Icons.access_time,
                                            color: Colors.white,
                                            size: 28,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Gestion des disponibilités',
                                          style: GoogleFonts.poppins(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 18,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${availabilities.length} créneaux configurés',
                                          style: GoogleFonts.poppins(
                                            color: Colors.white70,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Section d'ajout
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.add_circle_outline, color: widget.mainColor, size: 24),
                              const SizedBox(width: 8),
                              Text(
                                'Ajouter une disponibilité',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Sélection du jour
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey.shade300),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedDay,
                                isExpanded: true,
                                items: days.map((d) => DropdownMenuItem(
                                  value: d,
                                  child: Text(d, style: GoogleFonts.poppins()),
                                )).toList(),
                                onChanged: (v) => setState(() => selectedDay = v!),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Après la sélection du jour, ajoute :
                          const SizedBox(height: 16),
                          InkWell(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: selectedDate ?? DateTime.now(),
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(Duration(days: 365)),
                              );
                              if (picked != null) setState(() => selectedDate = picked);
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border.all(color: selectedDate != null ? widget.mainColor : Colors.grey.shade300),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.calendar_today, color: selectedDate != null ? widget.mainColor : Colors.grey),
                                  const SizedBox(width: 12),
                                  Text(
                                    selectedDate != null ? DateFormat('dd/MM/yyyy').format(selectedDate!) : 'Sélectionner une date',
                                    style: GoogleFonts.poppins(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Sélection des heures
                          Row(
                            children: [
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final picked = await showTimePicker(
                                      context: context,
                                      initialTime: startTime ?? const TimeOfDay(hour: 9, minute: 0),
                                    );
                                    if (picked != null) setState(() => startTime = picked);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: startTime != null ? widget.mainColor : Colors.grey.shade300),
                                      borderRadius: BorderRadius.circular(8),
                                      color: startTime != null ? widget.mainColor.withOpacity(0.1) : Colors.grey.shade50,
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Heure de début',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          startTime != null ? startTime!.format(context) : '--:--',
                                          style: GoogleFonts.poppins(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: startTime != null ? widget.mainColor : Colors.grey[400],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: InkWell(
                                  onTap: () async {
                                    final picked = await showTimePicker(
                                      context: context,
                                      initialTime: endTime ?? const TimeOfDay(hour: 17, minute: 0),
                                    );
                                    if (picked != null) setState(() => endTime = picked);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      border: Border.all(color: endTime != null ? widget.mainColor : Colors.grey.shade300),
                                      borderRadius: BorderRadius.circular(8),
                                      color: endTime != null ? widget.mainColor.withOpacity(0.1) : Colors.grey.shade50,
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Heure de fin',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          endTime != null ? endTime!.format(context) : '--:--',
                                          style: GoogleFonts.poppins(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600,
                                            color: endTime != null ? widget.mainColor : Colors.grey[400],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          // Bouton d'ajout
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: isAddingAvailability ? null : () async {
                                if (startTime == null || endTime == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Veuillez choisir les heures de début et de fin')),
                                  );
                                  return;
                                }
                                final startMinutes = startTime!.hour * 60 + startTime!.minute;
                                final endMinutes = endTime!.hour * 60 + endTime!.minute;
                                if (endMinutes <= startMinutes) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('L\'heure de fin doit être après l\'heure de début')),
                                  );
                                  return;
                                }
                                // Forcer le format HH:mm
                                String formatTime(TimeOfDay t) =>
                                  t.hour.toString().padLeft(2, '0') + ':' + t.minute.toString().padLeft(2, '0');
                                // Vérifier doublon exact
                                final exists = availabilities.any((a) =>
                                  a['day'] == selectedDay &&
                                  a['start'] == formatTime(startTime!) &&
                                  a['end'] == formatTime(endTime!)
                                );
                                if (exists) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Ce créneau existe déjà pour ce jour.')),
                                  );
                                  return;
                                }
                                setState(() { isAddingAvailability = true; });
                                try {
                          
                                  // Utiliser la nouvelle structure companies
                                  await FirebaseFirestore.instance
                                      .collection('companies')
                                      .doc(widget.companyId)
                                      .collection('users')
                                      .doc(widget.employeeId)
                                      .collection('availabilities')
                                      .add({
                                    'employeeId': widget.employeeId,
                                    'companyId': widget.companyId,
                                    'dayOfWeek': selectedDay.toLowerCase(), // Format standardisé
                                    'date': selectedDate != null ? DateFormat('yyyy-MM-dd').format(selectedDate!) : null,
                                    'startTime': formatTime(startTime!),
                                    'endTime': formatTime(endTime!),
                                    'isAvailable': true,
                                    'createdAt': FieldValue.serverTimestamp(),
                                    'updatedAt': FieldValue.serverTimestamp(),
                                  });
                                  setState(() {
                                    startTime = null;
                                    endTime = null;
                                  });
                                  await _loadAvailabilities();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Disponibilité ajoutée avec succès'), backgroundColor: Colors.green),
                                  );
                                } catch (e) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Erreur lors de l\'ajout: $e'), backgroundColor: Colors.red),
                                  );
                                } finally {
                                  setState(() { isAddingAvailability = false; });
                                }
                              },
                              icon: isAddingAvailability 
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2, valueColor: AlwaysStoppedAnimation<Color>(Colors.white)),
                                  )
                                : const Icon(Icons.add),
                              label: Text(
                                isAddingAvailability ? 'Ajout en cours...' : 'Ajouter ce créneau',
                                style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: widget.mainColor,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 16),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    // Liste des créneaux existants
                    Text('Mes créneaux', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, fontSize: 16)),
                    const SizedBox(height: 12),
                    if (availabilities.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.access_time_outlined, size: 20, color: Colors.grey[400]),
                            const SizedBox(width: 8),
                            Text('Aucune disponibilité', style: GoogleFonts.poppins(fontSize: 14, color: Colors.grey[500])),
                          ],
                        ),
                      )
                    else
                      Column(
                        children: availabilities.map((a) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: Icon(Icons.access_time, color: widget.mainColor),
                            title: Text('${a['day']} : ${a['start']} - ${a['end']}', style: GoogleFonts.poppins()),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: const Text('Supprimer ce créneau ?'),
                                    content: Text('Voulez-vous vraiment supprimer ce créneau ?'),
                                    actions: [
                                      TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
                                      ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
                                    ],
                                  ),
                                );
                                if (confirm == true) {
                                  // Utiliser la nouvelle structure companies
                                  await FirebaseFirestore.instance
                                      .collection('companies')
                                      .doc(widget.companyId)
                                      .collection('users')
                                      .doc(widget.employeeId)
                                      .collection('availabilities')
                                      .doc(a['id'])
                                      .delete();
                                  await _loadAvailabilities();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Créneau supprimé'), backgroundColor: Colors.red),
                                  );
                                }
                              },
                            ),
                          ),
                        )).toList(),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _CalendarPage extends StatefulWidget {
  final String employeeId;
  final Color primaryColor;
  const _CalendarPage({required this.employeeId, required this.primaryColor});

  @override
  State<_CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<_CalendarPage> {
  List<Map<String, dynamic>> availabilities = [];
  bool isLoading = true;
  DateTime selectedDate = DateTime.now();
  final List<String> weekDays = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  final List<String> fullWeekDays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

  @override
  void initState() {
    super.initState();
    _loadAvailabilities();
  }

  Future<void> _loadAvailabilities() async {
    setState(() { isLoading = true; });
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('availabilities')
          .where('employeeId', isEqualTo: widget.employeeId)
          .get();
      setState(() {
        availabilities = snapshot.docs.map((doc) => {...doc.data(), 'id': doc.id}).toList();
        isLoading = false;
      });
    } catch (e) {
      setState(() { isLoading = false; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du chargement: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  List<DateTime> _getWeekDays(DateTime date) {
    final startOfWeek = date.subtract(Duration(days: date.weekday - 1));
    return List.generate(7, (index) => startOfWeek.add(Duration(days: index)));
  }

  List<Map<String, dynamic>> _getAvailabilitiesForDay(String dayName) {
    return availabilities.where((a) => a['day'] == dayName).toList();
  }

  String _getDayName(DateTime date) {
    return fullWeekDays[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final weekDays = _getWeekDays(selectedDate);
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Calendrier des disponibilités', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        backgroundColor: widget.primaryColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAvailabilities,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAvailabilities,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // En-tête avec navigation
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: widget.primaryColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left, color: Colors.white),
                                onPressed: () {
                                  setState(() {
                                    selectedDate = selectedDate.subtract(const Duration(days: 7));
                                  });
                                },
                              ),
                              Text(
                                'Semaine du ${DateFormat('dd/MM/yyyy').format(weekDays.first)}',
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right, color: Colors.white),
                                onPressed: () {
                                  setState(() {
                                    selectedDate = selectedDate.add(const Duration(days: 7));
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.calendar_today, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                '${availabilities.length} créneaux configurés',
                                style: GoogleFonts.poppins(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Calendrier hebdomadaire
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // En-tête des jours
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: widget.primaryColor.withOpacity(0.1),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                              ),
                            ),
                            child: Row(
                              children: weekDays.map((date) {
                                final isToday = date.day == DateTime.now().day && 
                                              date.month == DateTime.now().month && 
                                              date.year == DateTime.now().year;
                                return Expanded(
                                  child: Column(
                                    children: [
                                      Text(
                                        this.weekDays[date.weekday - 1],
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: isToday ? widget.primaryColor : Colors.transparent,
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${date.day}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: isToday ? Colors.white : Colors.grey[800],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          
                          // Contenu des jours
                          ...weekDays.map((date) {
                            final dayName = _getDayName(date);
                            final dayAvailabilities = _getAvailabilitiesForDay(dayName);
                            final isToday = date.day == DateTime.now().day && 
                                          date.month == DateTime.now().month && 
                                          date.year == DateTime.now().year;
                            
                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Colors.grey.shade200),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isToday ? widget.primaryColor.withOpacity(0.1) : Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          dayName,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: isToday ? widget.primaryColor : Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${dayAvailabilities.length} créneau${dayAvailabilities.length > 1 ? 'x' : ''}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  if (dayAvailabilities.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey.shade200),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.access_time_outlined, size: 20, color: Colors.grey[400]),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Aucune disponibilité',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    ...dayAvailabilities.map((availability) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: widget.primaryColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: widget.primaryColor.withOpacity(0.3)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.access_time,
                                            size: 18,
                                            color: widget.primaryColor,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${availability['start']} - ${availability['end']}',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: widget.primaryColor,
                                                  ),
                                                ),
                                                if (availability['recurring'] == true)
                                                  Row(
                                                    children: [
                                                      Icon(Icons.repeat, size: 14, color: Colors.green),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Récurrent',
                                                        style: GoogleFonts.poppins(
                                                          fontSize: 12,
                                                          color: Colors.green,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _ModernAppointmentsPage extends StatefulWidget {
  final List<AppointmentModel> todayAppointments;
  final List<AppointmentModel> upcomingAppointments;
  final VoidCallback onRefresh;

  const _ModernAppointmentsPage({
    required this.todayAppointments,
    required this.upcomingAppointments,
    required this.onRefresh,
  });

  @override
  State<_ModernAppointmentsPage> createState() => _ModernAppointmentsPageState();
}

class _ModernAppointmentsPageState extends State<_ModernAppointmentsPage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;
  
  // Variables pour la gestion des rendez-vous
  List<AppointmentModel> allAppointments = [];
  List<AppointmentModel> filteredAppointments = [];
  String selectedStatus = 'Tous';
  String selectedDateFilter = 'Tous';
  DateTime? selectedDate;
  bool isLoading = false;
  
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
    
    _initializeAppointments();
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  void _initializeAppointments() {
    setState(() {
      allAppointments = [...widget.todayAppointments, ...widget.upcomingAppointments];
      filteredAppointments = allAppointments;
    });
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

  Future<void> _updateAppointmentStatus(AppointmentModel appointment, String newStatus) async {
    try {
      setState(() => isLoading = true);
      
      // Mettre à jour le statut dans Firestore
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(appointment.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .update({
        'statut': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      // Si confirmé, notifier le client
      final String lower = newStatus.toLowerCase();
      if (lower == 'confirmé' || lower == 'confirme' || lower == 'confirmed') {
        try {
          // Récupérer nom employé
          String employeeName = 'Employé';
          try {
            final empDoc = await FirebaseFirestore.instance
                .collection('users')
                .doc(appointment.employeeId)
                .get();
            employeeName = (empDoc.data()?['nom']?.toString() ?? employeeName);
          } catch (_) {}

          // Récupérer nom service (essai structure multi-PME puis fallback global)
          String serviceName = 'Service';
          try {
            final svcDoc = await FirebaseFirestore.instance
                .collection('companies')
                .doc(appointment.companyId)
                .collection('services')
                .doc(appointment.serviceId)
                .get();
            if (svcDoc.exists) {
              serviceName = (svcDoc.data()?['nom']?.toString() ?? serviceName);
            } else {
              final globalSvc = await FirebaseFirestore.instance
                  .collection('services')
                  .doc(appointment.serviceId)
                  .get();
              serviceName = (globalSvc.data()?['nom']?.toString() ?? serviceName);
            }
          } catch (_) {}

          // Date formatée
          String dateStr = '';
          try {
            if (appointment.dateTime != null) {
              dateStr = DateFormat('dd/MM/yyyy à HH:mm').format(appointment.dateTime!);
            }
          } catch (_) {}

          // Créer la notification
          final notificationService = NotificationService();
          await notificationService.createAppointmentNotification(
            userId: appointment.userId,
            title: 'Rendez-vous confirmé',
            body: 'Votre rendez-vous avec $employeeName pour $serviceName ${dateStr.isNotEmpty ? 'le $dateStr ' : ''}a été confirmé.',
            companyId: appointment.companyId,
            serviceName: serviceName,
            clientId: appointment.userId,
            appointmentDate: dateStr.isNotEmpty ? dateStr : null,
          );
          // Envoi FCM via le service unifié (si token disponible)
          try {
            await notificationService.sendFcmNotificationToUser(
              appointment.userId,
              'Rendez-vous confirmé',
              'Votre rendez-vous avec $employeeName pour $serviceName a été confirmé.',
            );
          } catch (_) {}
        } catch (e) {
          // Ne pas bloquer l'UX si la notification échoue
          debugPrint('Erreur notification confirmation: $e');
        }
      }

      // Mettre à jour la liste locale
      setState(() {
        final index = allAppointments.indexWhere((a) => a.id == appointment.id);
        if (index != -1) {
          allAppointments[index] = appointment.copyWith(statut: newStatus);
        }
        _filterAppointments();
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Statut mis à jour: $newStatus'),
          backgroundColor: Colors.green,
        ),
      );
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la mise à jour: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
  }

  Future<void> _deleteAppointment(AppointmentModel appointment) async {
    try {
      setState(() => isLoading = true);
      
      // Supprimer le rendez-vous de Firestore
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(appointment.companyId)
          .collection('appointments')
          .doc(appointment.id)
          .delete();
      
      // Mettre à jour la liste locale
      setState(() {
        allAppointments.removeWhere((a) => a.id == appointment.id);
        _filterAppointments();
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rendez-vous supprimé'),
          backgroundColor: Colors.green,
        ),
      );
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur lors de la suppression: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      setState(() => isLoading = false);
    }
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
                text: 'Aujourd\'hui (${widget.todayAppointments.length})',
              ),
              Tab(
                icon: Icon(Icons.calendar_month),
                text: 'Tous (${allAppointments.length})',
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.refresh),
              onPressed: () {
                widget.onRefresh();
                _initializeAppointments();
              },
              tooltip: 'Actualiser',
            ),
          ],
        ),
        body: TabBarView(
          children: [
            _buildTodayAppointmentsTab(),
            _buildAllAppointmentsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayAppointmentsTab() {
    if (widget.todayAppointments.isEmpty) {
      return _buildEmptyState(
        icon: Icons.event_busy,
        title: 'Aucun rendez-vous aujourd\'hui',
        subtitle: 'Profitez de votre journée libre !',
      );
    }

    return RefreshIndicator(
      onRefresh: () async {
        widget.onRefresh();
        _initializeAppointments();
      },
      child: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: widget.todayAppointments.length,
        itemBuilder: (context, index) {
          final appointment = widget.todayAppointments[index];
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: Interval(
                index / widget.todayAppointments.length,
                (index + 1) / widget.todayAppointments.length,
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
                  index / widget.todayAppointments.length,
                  (index + 1) / widget.todayAppointments.length,
                  curve: Curves.easeInOut,
                ),
              )),
              child: _ModernAppointmentCard(
                appointment: appointment,
                onTap: () => _showAppointmentDetails(appointment),
                showActions: true,
                onStatusUpdate: (newStatus) => _updateAppointmentStatus(appointment, newStatus),
                onDelete: () => _deleteAppointment(appointment),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildAllAppointmentsTab() {
    return Column(
      children: [
        // Filtres
        Container(
          padding: const EdgeInsets.all(16),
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
        ),
        
        // Liste des rendez-vous
        Expanded(
          child: filteredAppointments.isEmpty
              ? _buildEmptyState(
                  icon: Icons.filter_list,
                  title: 'Aucun rendez-vous trouvé',
                  subtitle: 'Essayez de modifier vos filtres',
                )
              : RefreshIndicator(
                  onRefresh: () async {
                    widget.onRefresh();
                    _initializeAppointments();
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredAppointments.length,
                    itemBuilder: (context, index) {
                      final appointment = filteredAppointments[index];
                      return SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0, 0.3),
                          end: Offset.zero,
                        ).animate(CurvedAnimation(
                          parent: _slideController,
                          curve: Interval(
                            index / filteredAppointments.length,
                            (index + 1) / filteredAppointments.length,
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
                              index / filteredAppointments.length,
                              (index + 1) / filteredAppointments.length,
                              curve: Curves.easeInOut,
                            ),
                          )),
                          child: _ModernAppointmentCard(
                            appointment: appointment,
                            onTap: () => _showAppointmentDetails(appointment),
                            showActions: true,
                            onStatusUpdate: (newStatus) => _updateAppointmentStatus(appointment, newStatus),
                            onDelete: () => _deleteAppointment(appointment),
                          ),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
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

  void _showAppointmentDetails(AppointmentModel appointment) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.calendar_today, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            Text('Détails du rendez-vous'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DetailRow('ID RDV', appointment.id.substring(0, 8)),
            _DetailRow('Client ID', appointment.userId.substring(0, 8)),
            _DetailRow('Service ID', appointment.serviceId.substring(0, 8)),
            _DetailRow('Date', appointment.dateTime != null 
                ? DateFormat('dd/MM/yyyy à HH:mm').format(appointment.dateTime!)
                : 'Non définie'),
            _DetailRow('Statut', appointment.statut),
            if (appointment.notes != null && appointment.notes!.isNotEmpty)
              _DetailRow('Notes', appointment.notes!),
          ],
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
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              '$label:',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                color: Colors.grey[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: GoogleFonts.poppins(color: Colors.grey[800]),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernProfilePage extends StatefulWidget {
  final String employeeName;
  final String employeeEmail;
  final String employeeSpecialite;

  const _ModernProfilePage({
    required this.employeeName,
    required this.employeeEmail,
    required this.employeeSpecialite,
  });

  @override
  State<_ModernProfilePage> createState() => _ModernProfilePageState();
}

class _ModernProfilePageState extends State<_ModernProfilePage> with TickerProviderStateMixin {
  late AnimationController _fadeController;
  late AnimationController _slideController;
  late AnimationController _pulseController;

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
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _slideController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // Photo de profil
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.5),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: Curves.easeOutCubic,
            )),
            child: FadeTransition(
              opacity: _fadeController,
              child: AnimatedBuilder(
                animation: _pulseController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: 1.0 + (_pulseController.value * 0.02),
                    child: CircleAvatar(
                      radius: 60,
                      backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.08),
                      child: Icon(
                        Icons.person,
                        size: 60,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Informations
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: const Interval(0.2, 0.8, curve: Curves.easeOutCubic),
            )),
            child: FadeTransition(
              opacity: Tween<double>(
                begin: 0.0,
                end: 1.0,
              ).animate(CurvedAnimation(
                parent: _fadeController,
                curve: const Interval(0.2, 0.8, curve: Curves.easeInOut),
              )),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _ProfileInfoTile(
                        icon: Icons.person,
                        title: 'Nom',
                        value: widget.employeeName,
                      ),
                      const Divider(),
                      _ProfileInfoTile(
                        icon: Icons.email,
                        title: 'Email',
                        value: widget.employeeEmail,
                      ),
                      const Divider(),
                      _ProfileInfoTile(
                        icon: Icons.school,
                        title: 'Spécialité',
                        value: widget.employeeSpecialite,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          
          // Actions
          SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.3),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: _slideController,
              curve: const Interval(0.4, 1.0, curve: Curves.easeOutCubic),
            )),
            child: FadeTransition(
              opacity: Tween<double>(
                begin: 0.0,
                end: 1.0,
              ).animate(CurvedAnimation(
                parent: _fadeController,
                curve: const Interval(0.4, 1.0, curve: Curves.easeInOut),
              )),
              child: ElevatedButton.icon(
                onPressed: () {},
                icon: Icon(Icons.edit),
                label: Text('Modifier le profil'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModernCalendarPage extends StatefulWidget {
  final String employeeId;
  final String companyId;
  final Color primaryColor;
  const _ModernCalendarPage({required this.employeeId, required this.companyId, required this.primaryColor});

  @override
  State<_ModernCalendarPage> createState() => _ModernCalendarPageState();
}

class _ModernCalendarPageState extends State<_ModernCalendarPage> {
  List<Map<String, dynamic>> availabilities = [];
  bool isLoading = true;
  DateTime selectedDate = DateTime.now();
  final List<String> weekDays = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
  final List<String> fullWeekDays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

  @override
  void initState() {
    super.initState();
    _loadAvailabilities();
  }

  Future<void> _loadAvailabilities() async {
    setState(() { isLoading = true; });
    try {
      // Utiliser la nouvelle structure companies
      final snapshot = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId)
          .collection('users')
          .doc(widget.employeeId)
          .collection('availabilities')
          .get();
      setState(() {
        // Adapter le format des données à la nouvelle structure
        availabilities = snapshot.docs.map((doc) {
          final data = doc.data();
          return {
            'id': doc.id,
            'day': data['dayOfWeek'] ?? data['day'] ?? '', // Compatibilité avec l'ancien format
            'start': data['startTime'] ?? data['start'] ?? '',
            'end': data['endTime'] ?? data['end'] ?? '',
            'date': data['date'],
            'isAvailable': data['isAvailable'] ?? true,
          };
        }).toList();
        isLoading = false;
      });
    } catch (e) {
      setState(() { isLoading = false; });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur lors du chargement: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  List<DateTime> _getWeekDays(DateTime date) {
    final startOfWeek = date.subtract(Duration(days: date.weekday - 1));
    return List.generate(7, (index) => startOfWeek.add(Duration(days: index)));
  }

  List<Map<String, dynamic>> _getAvailabilitiesForDay(String dayName) {
    return availabilities.where((a) => a['day'] == dayName).toList();
  }

  String _getDayName(DateTime date) {
    return fullWeekDays[date.weekday - 1];
  }

  @override
  Widget build(BuildContext context) {
    final weekDays = _getWeekDays(selectedDate);
    
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Calendrier des disponibilités', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        backgroundColor: widget.primaryColor,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAvailabilities,
          ),
        ],
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAvailabilities,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // En-tête avec navigation
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: widget.primaryColor,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left, color: Colors.white),
                                onPressed: () {
                                  setState(() {
                                    selectedDate = selectedDate.subtract(const Duration(days: 7));
                                  });
                                },
                              ),
                              Text(
                                'Semaine du ${DateFormat('dd/MM/yyyy').format(weekDays.first)}',
                                style: GoogleFonts.poppins(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 16,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right, color: Colors.white),
                                onPressed: () {
                                  setState(() {
                                    selectedDate = selectedDate.add(const Duration(days: 7));
                                  });
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              Icon(Icons.calendar_today, color: Colors.white, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                '${availabilities.length} créneaux configurés',
                                style: GoogleFonts.poppins(
                                  color: Colors.white70,
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    
                    // Calendrier hebdomadaire
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.grey.withOpacity(0.1),
                            spreadRadius: 1,
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // En-tête des jours
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            decoration: BoxDecoration(
                              color: widget.primaryColor.withOpacity(0.1),
                              borderRadius: const BorderRadius.only(
                                topLeft: Radius.circular(16),
                                topRight: Radius.circular(16),
                              ),
                            ),
                            child: Row(
                              children: weekDays.map((date) {
                                final isToday = date.day == DateTime.now().day && 
                                              date.month == DateTime.now().month && 
                                              date.year == DateTime.now().year;
                                return Expanded(
                                  child: Column(
                                    children: [
                                      Text(
                                        this.weekDays[date.weekday - 1],
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          color: isToday ? widget.primaryColor : Colors.transparent,
                                          borderRadius: BorderRadius.circular(16),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '${date.day}',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: isToday ? Colors.white : Colors.grey[800],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          
                          // Contenu des jours
                          ...weekDays.map((date) {
                            final dayName = _getDayName(date);
                            final dayAvailabilities = _getAvailabilitiesForDay(dayName);
                            final isToday = date.day == DateTime.now().day && 
                                          date.month == DateTime.now().month && 
                                          date.year == DateTime.now().year;
                            
                            return Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(color: Colors.grey.shade200),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: isToday ? widget.primaryColor.withOpacity(0.1) : Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          dayName,
                                          style: GoogleFonts.poppins(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: isToday ? widget.primaryColor : Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '${dayAvailabilities.length} créneau${dayAvailabilities.length > 1 ? 'x' : ''}',
                                        style: GoogleFonts.poppins(
                                          fontSize: 12,
                                          color: Colors.grey[600],
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  if (dayAvailabilities.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: Colors.grey.shade50,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: Colors.grey.shade200),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(Icons.access_time_outlined, size: 20, color: Colors.grey[400]),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Aucune disponibilité',
                                            style: GoogleFonts.poppins(
                                              fontSize: 14,
                                              color: Colors.grey[500],
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  else
                                    ...dayAvailabilities.map((availability) => Container(
                                      margin: const EdgeInsets.only(bottom: 8),
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: widget.primaryColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: widget.primaryColor.withOpacity(0.3)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            Icons.access_time,
                                            size: 18,
                                            color: widget.primaryColor,
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  '${availability['start']} - ${availability['end']}',
                                                  style: GoogleFonts.poppins(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w600,
                                                    color: widget.primaryColor,
                                                  ),
                                                ),
                                                if (availability['recurring'] == true)
                                                  Row(
                                                    children: [
                                                      Icon(Icons.repeat, size: 14, color: Colors.green),
                                                      const SizedBox(width: 4),
                                                      Text(
                                                        'Récurrent',
                                                        style: GoogleFonts.poppins(
                                                          fontSize: 12,
                                                          color: Colors.green,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                    )),
                                ],
                              ),
                            );
                          }).toList(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

Future<void> saveFcmToken(String userId) async {
  final token = await FirebaseMessaging.instance.getToken();
  if (token != null) {
    await FirebaseFirestore.instance.collection('users').doc(userId).update({
      'fcmToken': token,
    });
  }
} 

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  // Tu peux gérer ici les notifications reçues en arrière-plan
  print('Notification reçue en arrière-plan: ${message.messageId}');
} 

void _showEditAppointmentDialog(BuildContext context, AppointmentModel appointment, VoidCallback onRefresh) {
  DateTime? newDate = appointment.dateTime;
  TimeOfDay? newTime = appointment.dateTime != null ? TimeOfDay(hour: appointment.dateTime!.hour, minute: appointment.dateTime!.minute) : null;
  String? newNotes = appointment.notes;
  showDialog(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text('Modifier le rendez-vous', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.primary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.calendar_today),
              title: Text(newDate != null ? DateFormat('dd/MM/yyyy').format(newDate!) : 'Sélectionner une date'),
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
              title: Text(newTime != null ? newTime!.format(context) : 'Sélectionner une heure'),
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
              controller: TextEditingController(text: newNotes ?? ''),
              onChanged: (val) => newNotes = val,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newDate == null || newTime == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Veuillez sélectionner la date et l\'heure.')),
                );
                return;
              }
              final updatedDateTime = DateTime(newDate!.year, newDate!.month, newDate!.day, newTime!.hour, newTime!.minute);
              final updatedAppointment = AppointmentModel(
                id: appointment.id,
                userId: appointment.userId,
                serviceId: appointment.serviceId,
                employeeId: appointment.employeeId,
                dateTime: updatedDateTime,
                statut: appointment.statut,
                notes: newNotes, companyId: '', availabilityId: '',
              );
              try {
                // Mise à jour directe de l'appointement (structure globale fallback)
                await FirebaseFirestore.instance
                    .collection('appointments')
                    .doc(updatedAppointment.id)
                    .update(updatedAppointment.toMap());
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content:  Text('Rendez-vous modifié avec succès !'), backgroundColor: Colors.green),
                );
                onRefresh();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Erreur lors de la modification : ' + e.toString()), backgroundColor: Colors.red),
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

void _showCancelAppointmentDialog(BuildContext context, AppointmentModel appointment, VoidCallback onRefresh) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Annuler le rendez-vous', style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.red)),
      content: Text('Êtes-vous sûr de vouloir annuler ce rendez-vous ?', style: GoogleFonts.poppins()),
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
                  .collection('appointments')
                  .doc(appointment.id)
                  .delete();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Rendez-vous annulé'), backgroundColor: Colors.red),
              );
              onRefresh();
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Erreur lors de l\'annulation : ' + e.toString()), backgroundColor: Colors.red),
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

void _showDeleteAppointmentDialog(BuildContext context, AppointmentModel appointment, VoidCallback onDelete) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      title: Row(
        children: [
          Icon(Icons.delete, color: Colors.red),
          const SizedBox(width: 8),
          Text('Supprimer le rendez-vous', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
        ],
      ),
      content: Text(
        'Êtes-vous sûr de vouloir supprimer ce rendez-vous ? Cette action est irréversible.',
        style: GoogleFonts.poppins(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: () {
            Navigator.pop(context);
            onDelete();
          },
          style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
          child: const Text('Supprimer', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}

void _showChangePasswordDialog(BuildContext context) {
  final TextEditingController oldPasswordController = TextEditingController();
  final TextEditingController newPasswordController = TextEditingController();
  final TextEditingController confirmPasswordController = TextEditingController();

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Modifier le mot de passe',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: oldPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Ancien mot de passe',
                  prefixIcon: Icon(Icons.lock_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Nouveau mot de passe',
                  prefixIcon: Icon(Icons.lock),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirmer le mot de passe',
                  prefixIcon: Icon(Icons.lock_reset),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          ElevatedButton(
            onPressed: () async {
              final oldPassword = oldPasswordController.text.trim();
              final newPassword = newPasswordController.text.trim();
              final confirmPassword = confirmPasswordController.text.trim();

              if (newPassword != confirmPassword) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Les mots de passe ne correspondent pas'),
                    backgroundColor: Colors.red,
                  ),
                );
                return;
              }

              try {
                final user = FirebaseAuth.instance.currentUser;

                //  Réauthentification requise avant le changement
                final cred = EmailAuthProvider.credential(
                  email: user!.email!,
                  password: oldPassword,
                );
                await user.reauthenticateWithCredential(cred);

                // ✅ Mise à jour du mot de passe
                await user.updatePassword(newPassword);

                if (context.mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Mot de passe mis à jour avec succès'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Erreur : $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('Enregistrer'),
          ),
        ],
      );
    },
  );
}
