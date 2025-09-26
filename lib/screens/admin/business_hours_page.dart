import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';

class BusinessHoursPage extends StatefulWidget {
  final String companyId; // Ajout du companyId requis
  
  const BusinessHoursPage({
    Key? key,
    required this.companyId,
  }) : super(key: key);

  @override
  State<BusinessHoursPage> createState() => _BusinessHoursPageState();
}

class _BusinessHoursPageState extends State<BusinessHoursPage> with TickerProviderStateMixin {
  final List<String> days = [
    'Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'
  ];
  Map<String, TimeOfDay?> opening = {};
  Map<String, TimeOfDay?> closing = {};
  bool isLoading = true;
  bool isSaving = false;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    _loadBusinessHours();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadBusinessHours() async {
    setState(() { isLoading = true; });
    try {
      // Utiliser la structure multi-PME pour charger les horaires
      final companyDoc = await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId)
          .get();
      
      if (companyDoc.exists) {
        final companyData = companyDoc.data() as Map<String, dynamic>?;
        final businessHours = companyData?['businessHours'] as Map<String, dynamic>? ?? {};
        
        for (var day in days) {
          final dayKey = _getDayKey(day);
          final dayData = businessHours[dayKey] as Map<String, dynamic>?;
          
          if (dayData != null) {
            opening[day] = _parseTime(dayData['open']);
            closing[day] = _parseTime(dayData['close']);
          } else {
            opening[day] = null;
            closing[day] = null;
          }
        }
      } else {
        // Initialiser avec des valeurs par défaut si la PME n'existe pas
        for (var day in days) {
          opening[day] = null;
          closing[day] = null;
        }
      }
    } catch (e) {
      print('Erreur lors du chargement des horaires: $e');
      for (var day in days) {
        opening[day] = null;
        closing[day] = null;
      }
    } finally {
      setState(() { isLoading = false; });
      _animationController.forward();
    }
  }

  TimeOfDay? _parseTime(dynamic value) {
    if (value is String && value.contains(':')) {
      final parts = value.split(':');
      final hour = int.tryParse(parts[0]) ?? 0;
      final min = int.tryParse(parts[1]) ?? 0;
      return TimeOfDay(hour: hour, minute: min);
    }
    return null;
  }

  /// Convertir le nom français du jour en clé pour la base de données
  String _getDayKey(String dayName) {
    switch (dayName) {
      case 'Lundi': return 'monday';
      case 'Mardi': return 'tuesday';
      case 'Mercredi': return 'wednesday';
      case 'Jeudi': return 'thursday';
      case 'Vendredi': return 'friday';
      case 'Samedi': return 'saturday';
      case 'Dimanche': return 'sunday';
      default: return dayName.toLowerCase();
    }
  }

  Future<void> _pickTime(String day, bool isOpen) async {
    final initial = isOpen ? opening[day] : closing[day];
    final picked = await showTimePicker(
      context: context,
      initialTime: initial ?? const TimeOfDay(hour: 8, minute: 0),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            timePickerTheme: TimePickerThemeData(
              backgroundColor: Colors.white,
              hourMinuteTextColor: const Color(0xFF64B5F6),
              hourMinuteColor: const Color(0xFF64B5F6).withOpacity(0.1),
              dialHandColor: const Color(0xFF64B5F6),
              dialBackgroundColor: const Color(0xFF64B5F6).withOpacity(0.1),
              dialTextColor: const Color(0xFF64B5F6),
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        if (isOpen) {
          opening[day] = picked;
        } else {
          closing[day] = picked;
        }
      });
    }
  }

  Future<void> _saveBusinessHours() async {
    setState(() { isSaving = true; });
    try {
      // Utiliser la structure multi-PME pour sauvegarder les horaires
      final businessHours = <String, Map<String, dynamic>>{};
      
      for (var day in days) {
        final dayKey = _getDayKey(day);
        businessHours[dayKey] = {
          'open': opening[day] != null ? _formatTime(opening[day]!) : null,
          'close': closing[day] != null ? _formatTime(closing[day]!) : null,
          'isOpen': opening[day] != null && closing[day] != null,
        };
      }
      
      // Mettre à jour le document de la PME avec les horaires
      await FirebaseFirestore.instance
          .collection('companies')
          .doc(widget.companyId)
          .update({
        'businessHours': businessHours,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Text('Horaires enregistrés !', style: GoogleFonts.poppins()),
              ],
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
      }
    } catch (e) {
      print('Erreur lors de la sauvegarde des horaires: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.error, color: Colors.white),
                const SizedBox(width: 8),
                Text('Erreur : $e', style: GoogleFonts.poppins()),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
        );
      }
    } finally {
      setState(() { isSaving = false; });
    }
  }

  String _formatTime(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}' ;

  Widget _buildDayCard(String day, int index) {
    final isClosed = opening[day] == null && closing[day] == null;
    
    return AnimatedBuilder(
      animation: _fadeAnimation,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - _fadeAnimation.value)),
          child: Opacity(
            opacity: _fadeAnimation.value,
            child: Container(
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.white,
                    Colors.blue.shade50,
                  ],
      ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    // Option to quickly set as closed
                    if (isClosed) {
                      setState(() {
                        opening[day] = const TimeOfDay(hour: 8, minute: 0);
                        closing[day] = const TimeOfDay(hour: 18, minute: 0);
                      });
                    }
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF64B5F6).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                isClosed ? Icons.schedule : Icons.access_time,
                                color: const Color(0xFF64B5F6),
                                size: 20,
                          ),
                        ),
                            const SizedBox(width: 12),
                        Expanded(
                                  child: Text(
                                day,
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ),
                            if (isClosed)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                  color: Colors.red.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                  'Fermé',
                                  style: GoogleFonts.poppins(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.red,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: _buildTimeButton(
                                day,
                                true,
                                opening[day],
                                'Ouverture',
                                Icons.sunny,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade200,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'à',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildTimeButton(
                                day,
                                false,
                                closing[day],
                                'Fermeture',
                                Icons.nightlight_round,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTimeButton(String day, bool isOpen, TimeOfDay? time, String label, IconData icon) {
    return InkWell(
      onTap: () => _pickTime(day, isOpen),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: time != null ? const Color(0xFF64B5F6).withOpacity(0.1) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: time != null ? const Color(0xFF64B5F6) : Colors.grey.shade300,
            width: 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: time != null ? const Color(0xFF64B5F6) : Colors.grey.shade400,
              size: 16,
            ),
            const SizedBox(height: 4),
            Text(
              time != null ? _formatTime(time) : '--:--',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                color: time != null ? const Color(0xFF64B5F6) : Colors.grey.shade400,
              ),
            ),
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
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
                            'Horaires d\'ouverture',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            'Gérez vos horaires de travail',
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
                  child: isLoading
                      ? const Center(
                          child: CircularProgressIndicator(
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF64B5F6)),
                          ),
                        )
                      : Column(
                          children: [
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.all(20),
                                children: [
                                  ...days.asMap().entries.map((entry) => _buildDayCard(entry.value, entry.key)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(20),
                              child: Container(
                                width: double.infinity,
                                height: 56,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFF64B5F6), Color(0xFF42A5F5)],
                                  ),
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFF64B5F6).withOpacity(0.3),
                                      blurRadius: 10,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(16),
                                    onTap: isSaving ? null : _saveBusinessHours,
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          if (isSaving)
                                            const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                              ),
                                            )
                                          else
                                            const Icon(Icons.save, color: Colors.white),
                                          const SizedBox(width: 8),
                                          Text(
                                            isSaving ? 'Enregistrement...' : 'Enregistrer les horaires',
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
                            ),
                          ],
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