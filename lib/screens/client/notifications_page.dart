import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../models/notification_model.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';

class NotificationsPage extends StatefulWidget {
  final String companyId;
  
  const NotificationsPage({
    super.key,
    required this.companyId,
  });

  @override
  _NotificationsPageState createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<NotificationModel> notifications = [];
  bool isLoading = true;
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();
  StreamSubscription<List<NotificationModel>>? _notificationStream;

  @override
  void initState() {
    super.initState();
    _loadNotifications();
    _listenToNotifications();
  }

  @override
  void dispose() {
    _notificationStream?.cancel();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    final user = _authService.currentUser;
    if (user == null || widget.companyId.isEmpty) return;
    
    try {
      setState(() {
        isLoading = true;
      });
      
      final notificationsList = await _notificationService.getUserNotifications(
        userId: user.uid,
        companyId: widget.companyId,
        limit: 100,
      );
      
      setState(() {
        notifications = notificationsList;
        isLoading = false;
      });
      
      // Marquer comme lues automatiquement
      await _markAllAsRead(notificationsList.where((n) => !n.read).toList());
      
    } catch (e) {
      print(' Erreur lors du chargement des notifications: $e');
      setState(() {
        isLoading = false;
      });
      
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

  void _listenToNotifications() {
    final user = _authService.currentUser;
    if (user == null || widget.companyId.isEmpty) return;
    
    _notificationStream = _notificationService
        .listenToNotifications(
          userId: user.uid,
          companyId: widget.companyId,
        )
        .listen((notificationsList) {
      if (mounted) {
        setState(() {
          notifications = notificationsList;
        });
      }
    }, onError: (error) {
      print(' Erreur dans le stream des notifications: $error');
      // Réessayer immédiatement sans délai
      if (mounted) {
        _listenToNotifications();
      }
    });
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

  Future<void> _markAsRead(NotificationModel notification) async {
    if (notification.read) return;
    
    try {
      await _notificationService.markAsRead(
        notification.id,
        companyId: widget.companyId,
      );
      
      setState(() {
        final index = notifications.indexWhere((n) => n.id == notification.id);
        if (index != -1) {
          notifications[index] = notification.copyWith(read: true);
        }
      });
    } catch (e) {
      print(' Erreur lors du marquage comme lu: $e');
    }
  }

  Future<void> _clearAllRead() async {
    try {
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

  Widget _buildNotificationCard(NotificationModel notification) {
    final isAppointment = notification.notificationType == 'appointment';
    final isSystem = notification.notificationType == 'system';
    final isUrgent = notification.isUrgent;
    
    Color cardColor = Colors.white;
    IconData iconData = Icons.notifications;
    
    if (isUrgent) {
      cardColor = Colors.orange.shade50;
      iconData = Icons.priority_high;
    } else if (isAppointment) {
      cardColor = Colors.blue.shade50;
      iconData = Icons.calendar_today;
    } else if (isSystem) {
      cardColor = Colors.green.shade50;
      iconData = Icons.info;
    }
    
    if (notification.read) {
      cardColor = Colors.grey.shade50;
      iconData = Icons.notifications_none;
    }

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: notification.read ? 1 : 3,
      color: cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isUrgent ? BorderSide(color: Colors.orange, width: 2) : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _markAsRead(notification),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: notification.read 
                      ? Colors.grey.shade300 
                      : (isUrgent ? Colors.orange.shade100 : Colors.blue.shade100),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  iconData,
                  color: notification.read 
                      ? Colors.grey.shade600 
                      : (isUrgent ? Colors.orange.shade700 : Colors.blue.shade700),
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            notification.title,
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              fontWeight: notification.read ? FontWeight.w500 : FontWeight.w600,
                              color: notification.read ? Colors.grey.shade700 : Colors.black87,
                            ),
                          ),
                        ),
                        if (isUrgent)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                        if (!notification.read)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: BoxDecoration(
                              color: isUrgent ? Colors.orange : Colors.blue,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    if (notification.serviceName != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade100,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          'Service: ${notification.serviceName}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.blue.shade700,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.access_time,
                          size: 14,
                          color: Colors.grey.shade500,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _formatDate(notification.date),
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const Spacer(),
                        if (notification.notificationType != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              notification.notificationType!,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') {
                    _deleteNotification(notification);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, color: Colors.red, size: 18),
                        const SizedBox(width: 8),
                        Text('Supprimer'),
                      ],
                    ),
                  ),
                ],
                child: Icon(
                  Icons.more_vert,
                  color: Colors.grey.shade400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Notifications',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.blue.shade600,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (notifications.isNotEmpty)
            IconButton(
              icon: Icon(Icons.refresh),
              onPressed: _loadNotifications,
              tooltip: 'Actualiser',
            ),
          if (notifications.any((n) => n.read))
            IconButton(
              icon: Icon(Icons.delete_sweep),
              onPressed: _clearAllRead,
              tooltip: 'Supprimer les notifications lues',
            ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.blue.shade50,
              Colors.white,
            ],
          ),
        ),
        child: isLoading
            ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.blue.shade600),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Chargement des notifications...',
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              )
            : notifications.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.notifications_none,
                          size: 80,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Aucune notification',
                          style: GoogleFonts.poppins(
                            fontSize: 20,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Vous n\'avez pas encore de notifications',
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: notifications.length,
                    itemBuilder: (context, index) {
                      return _buildNotificationCard(notifications[index]);
                    },
                  ),
      ),
    );
  }
} 