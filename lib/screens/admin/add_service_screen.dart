import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../models/service_model.dart';
import '../../services/firestore_service.dart';
import 'package:google_fonts/google_fonts.dart';

class AddServiceScreen extends StatefulWidget {
  final String companyId;
  
  const AddServiceScreen({super.key, required this.companyId});

  @override
  State<AddServiceScreen> createState() => _AddServiceScreenState();
}

class _AddServiceScreenState extends State<AddServiceScreen> with TickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  
  String nom = '';
  String description = '';
  int duree = 60; 
  double prix = 0.0;
  bool isLoading = false;
  String error = '';
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  final Color mainColor = const Color(0xFF64B5F6);

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _animationController, curve: Curves.easeOut));
    
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _addService() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final serviceId = FirebaseFirestore.instance.collection('services').doc().id;
      
      final service = ServiceModel(
        id: serviceId,
        nom: nom,
        description: description,
        duree: duree,
        prix: prix,
        companyId: widget.companyId,
      );

      await _firestoreService.createService(service);
      
      if (!mounted) return;
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 8),
              Text('Service "${service.nom}" ajouté avec succès !', style: GoogleFonts.poppins()),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          duration: const Duration(seconds: 3),
        ),
      );
      
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        error = 'Erreur lors de l\'ajout du service: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  Widget _buildInputField({
    required String label,
    required IconData icon,
    required Function(String) onChanged,
    required String? Function(String?) validator,
    TextInputType? keyboardType,
    int maxLines = 1,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      child: TextFormField(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Container(
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: mainColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: mainColor, size: 20),
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: mainColor, width: 2),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red.shade300),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: Colors.red, width: 2),
          ),
          filled: true,
          fillColor: Colors.grey.shade50,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
        keyboardType: keyboardType,
        maxLines: maxLines,
        onChanged: onChanged,
        validator: validator,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF64B5F6),
              Color(0xFF42A5F5),
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Modern AppBar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: IconButton(
          onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ajouter un service',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Nouveau service dans le catalogue',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Content
              Expanded(
                child: Container(
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(30),
                      topRight: Radius.circular(30),
                    ),
                  ),
                  child: FadeTransition(
                    opacity: _fadeAnimation,
                    child: SlideTransition(
                      position: _slideAnimation,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                                    colors: [
                                      mainColor.withOpacity(0.1),
                                      mainColor.withOpacity(0.05),
                                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: mainColor.withOpacity(0.2),
                                    width: 1,
                                  ),
                ),
                child: Column(
                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(16),
                                      decoration: BoxDecoration(
                                        color: mainColor.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Icon(
                                        Icons.design_services_rounded,
                                        color: mainColor,
                                        size: 32,
                                      ),
                    ),
                                    const SizedBox(height: 16),
                    Text(
                      'Nouveau service',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.grey.shade800,
                      ),
                    ),
                                    const SizedBox(height: 8),
                    Text(
                      'Ajoutez un nouveau service à votre catalogue',
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                                        color: Colors.grey.shade600,
                      ),
                                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
                              const SizedBox(height: 32),
              
                              // Error Message
              if (error.isNotEmpty)
                Container(
                                  padding: const EdgeInsets.all(16),
                                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(8),
                                        decoration: BoxDecoration(
                                          color: Colors.red.shade100,
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Icon(Icons.error_outline, color: Colors.red.shade600, size: 20),
                                      ),
                                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          error,
                                          style: GoogleFonts.poppins(
                                            color: Colors.red.shade700,
                                            fontSize: 14,
                                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                              
                              // Form Fields
                              Container(
                                padding: const EdgeInsets.all(24),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.grey.withOpacity(0.1),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                  child: Column(
                    children: [
                                    _buildInputField(
                                      label: 'Nom du service',
                                      icon: Icons.design_services_outlined,
                        onChanged: (value) => nom = value,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Veuillez entrer le nom du service';
                          }
                          if (value.trim().length < 3) {
                            return 'Le nom doit contenir au moins 3 caractères';
                          }
                          return null;
                        },
                      ),
                                    
                                    _buildInputField(
                                      label: 'Description',
                                      icon: Icons.description_outlined,
                        maxLines: 3,
                        onChanged: (value) => description = value,
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Veuillez entrer la description';
                          }
                          if (value.trim().length < 10) {
                            return 'La description doit contenir au moins 10 caractères';
                          }
                          return null;
                        },
                      ),
                                    
                                    _buildInputField(
                                      label: 'Durée (minutes)',
                                      icon: Icons.timer_outlined,
                        keyboardType: TextInputType.number,
                        onChanged: (value) {
                          duree = int.tryParse(value) ?? 60;
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer la durée';
                          }
                          final duration = int.tryParse(value);
                          if (duration == null || duration <= 0) {
                            return 'La durée doit être un nombre positif';
                          }
                          return null;
                        },
                      ),
                                    
                                    _buildInputField(
                                      label: 'Prix (FCFA)',
                                      icon: Icons.attach_money_outlined,
                        keyboardType: TextInputType.number,
                        onChanged: (value) {
                          prix = double.tryParse(value) ?? 0.0;
                        },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Veuillez entrer le prix';
                          }
                          final price = double.tryParse(value);
                          if (price == null || price < 0) {
                            return 'Le prix doit être un nombre positif';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                              const SizedBox(height: 32),
                              
                              // Submit Button
                              Container(
                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [mainColor, mainColor.withOpacity(0.8)],
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: mainColor.withOpacity(0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: isLoading ? null : _addService,
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          if (isLoading)
                                            const SizedBox(
                                              width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                                          else
                                            const Icon(Icons.add_business, color: Colors.white),
                                          const SizedBox(width: 8),
                                          Text(
                                            isLoading ? 'Ajout en cours...' : 'Ajouter le service',
                          style: GoogleFonts.poppins(
                                              fontWeight: FontWeight.w600,
                                              color: Colors.white,
                            fontSize: 16,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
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
            ],
          ),
        ),
      ),
    );
  }
} 