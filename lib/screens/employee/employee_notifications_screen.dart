import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../models/notification_model.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';

class EmployeeNotificationsScreen extends StatefulWidget {
  final String companyId; // Ajout du companyId
  
  const EmployeeNotificationsScreen({
    super.key,
    required this.companyId,
  });

  @override
  State<EmployeeNotificationsScreen> createState() => _EmployeeNotificationsScreenState();
}

class _EmployeeNotificationsScreenState extends State<EmployeeNotificationsScreen> with TickerProviderStateMixin {
  List<NotificationModel> notifications = [];
  bool isLoading = true;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();

  final Color primaryColor = const Color(0xFF2196F3);
  final Color accentColor = const Color(0xFF1976D2);
  final Color backgroundColor = const Color(0xFFF7FAFC);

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
    _loadNotifications();
    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    final user = _authService.currentUser;
    if (user == null || widget.companyId.isEmpty) return;
    
    try {
      print(' Chargement des notifications pour l\'employé ${user.uid} dans l\'entreprise ${widget.companyId}');
      
      setState(() {
        isLoading = true;
      });
      
      // Utiliser le service de notifications amélioré
      final notificationsList = await _notificationService.getUserNotifications(
        userId: user.uid,
        companyId: widget.companyId,
        limit: 100,
      );
      
      print(' ${notificationsList.length} notifications trouvées pour l\'employé');
      
      setState(() {
        notifications = notificationsList;
        isLoading = false;
      });
      
      // Marquer automatiquement comme lues les notifications non lues
      await _markAllAsRead(notificationsList.where((n) => !n.read).toList());
      
    } catch (e) {
      print(' Erreur lors du chargement des notifications: $e');
      setState(() {
        isLoading = false;
      });
      
      // Afficher un message d'erreur à l'utilisateur
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors du chargement des notifications'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _markAllAsRead(List<NotificationModel> unreadNotifications) async {
    try {
      for (var notification in unreadNotifications) {
        await _notificationService.markAsRead(
          notification.id,
          companyId: widget.companyId,
        );
      }
      print(' ${unreadNotifications.length} notifications marquées comme lues');
    } catch (e) {
      print(' Erreur lors du marquage des notifications: $e');
    }
  }

  Future<void> _deleteNotification(NotificationModel notification) async {
    try {
      await _notificationService.deleteNotification(
        notification.id,
        companyId: widget.companyId,
      );
      
      setState(() {
        notifications.remove(notification);
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Notification supprimée'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print(' Erreur lors de la suppression: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  

  Future<void> _clearAllRead() async {
    try {
      final user = _authService.currentUser;
      if (user == null) return;
      
      // Supprimer toutes les notifications lues
      final readNotifications = notifications.where((n) => n.read).toList();
      
      for (var notification in readNotifications) {
        await _notificationService.deleteNotification(
          notification.id,
          companyId: widget.companyId,
        );
      }
      
      setState(() {
        notifications.removeWhere((n) => n.read);
      });
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${readNotifications.length} notifications lues supprimées'),
          backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print(' Erreur lors de la suppression des notifications lues: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur lors de la suppression'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Mes Notifications',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        backgroundColor: primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context, true),
        ),
        actions: [
          if (notifications.isNotEmpty)
            IconButton(
              icon: Icon(Icons.refresh, color: Colors.white),
              onPressed: () {
                _loadNotifications();
              },
              tooltip: 'Actualiser',
            ),
          if (notifications.any((n) => n.read))
            IconButton(
              icon: Icon(Icons.delete_sweep, color: Colors.white),
              onPressed: _clearAllRead,
              tooltip: 'Supprimer les notifications lues',
            ),
        ],
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: isLoading
            ? _buildLoadingState()
            : notifications.isEmpty
                ? _buildEmptyState()
                : _buildNotificationsList(),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
          ),
          SizedBox(height: 16),
          Text(
            'Chargement des notifications...',
            style: GoogleFonts.poppins(
              color: Colors.grey[600],
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 10,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Icon(
              Icons.notifications_none,
              size: 64,
              color: Colors.grey[400],
            ),
          ),
          SizedBox(height: 24),
          Text(
            'Aucune notification',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Vous recevrez des notifications ici quand\nun client prendra un rendez-vous',
            textAlign: TextAlign.center,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationsList() {
    return ListView.builder(
      padding: EdgeInsets.all(16),
      itemCount: notifications.length,
      itemBuilder: (context, index) {
        final notification = notifications[index];
        final isNew = !notification.read;
        final isUrgent = notification.isUrgent;
        final isAppointment = notification.notificationType == 'appointment';
        
        return Dismissible(
          key: Key(notification.id),
          background: Container(
            decoration: BoxDecoration(
              color: Colors.red,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: EdgeInsets.only(right: 20),
                child: Icon(
                  Icons.delete,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
          direction: DismissDirection.endToStart,
          onDismissed: (direction) {
            _deleteNotification(notification);
          },
          child: Container(
            margin: EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: isUrgent ? Border.all(color: Colors.orange, width: 2) : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.1),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: ListTile(
              contentPadding: EdgeInsets.all(16),
              leading: Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isNew 
                      ? (isUrgent ? Colors.orange.withOpacity(0.1) : primaryColor.withOpacity(0.1))
                      : Colors.grey.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  _getNotificationIcon(notification),
                  color: isNew 
                      ? (isUrgent ? Colors.orange : primaryColor)
                      : Colors.grey[600],
                  size: 24,
                ),
              ),
              title: Row(
                children: [
                  Expanded(
                    child: Text(
                      notification.title,
                      style: GoogleFonts.poppins(
                        fontWeight: isNew ? FontWeight.w600 : FontWeight.w500,
                        color: isNew ? Colors.black87 : Colors.grey[700],
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (isUrgent)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.orange,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'URGENT',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (isAppointment)
                    Container(
                      margin: EdgeInsets.only(left: 8),
                      padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.green,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'RDV',
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 4),
                  Text(
                    notification.body,
                    style: GoogleFonts.poppins(
                      color: Colors.grey[600],
                      fontSize: 14,
                    ),
                  ),
                  // Afficher les informations essentielles si disponibles
                  if (notification.serviceName != null || notification.clientId != null || notification.appointmentDate != null) ...[
                    SizedBox(height: 8),
                    Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: primaryColor.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (notification.serviceName != null)
                            Row(
                              children: [
                                Icon(Icons.design_services, size: 14, color: primaryColor),
                                SizedBox(width: 4),
                                Text(
                                  'Service: ${notification.serviceName}',
                                  style: GoogleFonts.poppins(
                                    color: primaryColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          if (notification.clientId != null) ...[
                            SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.person, size: 14, color: primaryColor),
                                SizedBox(width: 4),
                                Text(
                                  'Client ID: ${notification.clientId!.substring(0, 8)}...',
                                  style: GoogleFonts.poppins(
                                    color: primaryColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                          if (notification.appointmentDate != null) ...[
                            SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(Icons.calendar_today, size: 14, color: primaryColor),
                                SizedBox(width: 4),
                                Text(
                                  'Date: ${notification.appointmentDate}',
                                  style: GoogleFonts.poppins(
                                    color: primaryColor,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 14,
                        color: Colors.grey[500],
                      ),
                      SizedBox(width: 4),
                      Text(
                        _formatDate(notification.date),
                        style: GoogleFonts.poppins(
                          color: Colors.grey[500],
                          fontSize: 12,
                        ),
                      ),
                      if (isNew) ...[
                        SizedBox(width: 12),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: primaryColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Nouveau',
                            style: GoogleFonts.poppins(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              trailing: isNew
                  ? Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: isUrgent ? Colors.orange : primaryColor,
                        shape: BoxShape.circle,
                      ),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }

  IconData _getNotificationIcon(NotificationModel notification) {
    if (notification.isUrgent) {
      return Icons.priority_high;
    }
    
    if (notification.notificationType == 'appointment') {
      return Icons.calendar_today;
    }
    
    final title = notification.title.toLowerCase();
    if (title.contains('') || title.contains('confirmé')) {
      return Icons.check_circle;
    } else if (title.contains('') || title.contains('annulé')) {
      return Icons.cancel;
    } else if (title.contains('📝') || title.contains('modifié')) {
      return Icons.edit;
    } else if (title.contains('nouveau rendez-vous')) {
      return Icons.add_circle;
    }
    return Icons.notifications;
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final yesterday = now.subtract(Duration(days: 1));
    
    if (date.year == now.year && 
        date.month == now.month && 
        date.day == now.day) {
      return 'Aujourd\'hui à ${DateFormat('HH:mm').format(date)}';
    } else if (date.year == yesterday.year && 
               date.month == yesterday.month && 
               date.day == yesterday.day) {
      return 'Hier à ${DateFormat('HH:mm').format(date)}';
    } else {
      return DateFormat('dd/MM/yyyy à HH:mm').format(date);
    }
  }
} 