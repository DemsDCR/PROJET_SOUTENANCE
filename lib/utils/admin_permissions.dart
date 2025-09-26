/// Utilitaire pour gérer les permissions des administrateurs
class AdminPermissions {
  /// Vérifie si l'utilisateur peut voir un utilisateur spécifique
  /// L'admin peut voir :
  /// - Les employés de sa propre entreprise
  /// - Tous les clients (pas de restriction d'entreprise)
  /// - Ne peut pas voir les super admins ni les autres admins
  static bool canViewUser({
    required String adminCompanyId,
    required String userCompanyId,
    required String userRole,
  }) {
    if (userRole == 'employee') {
      // Employé : doit être de la même entreprise
      return userCompanyId == adminCompanyId;
    } else if (userRole == 'client') {
      // Client : peut être vu par l'admin (pas de restriction d'entreprise)
      return true;
    } else {
      // Admin, super-admin : ne peut pas être vu
      return false;
    }
  }
  
  /// Filtre une liste d'utilisateurs selon les permissions de l'admin
  static List<Map<String, dynamic>> filterUsersForAdmin({
    required List<Map<String, dynamic>> users,
    required String adminCompanyId,
  }) {
    return users.where((user) {
      final userCompanyId = user['companyId'] ?? '';
      final userRole = user['role'] ?? 'client';
      
      return canViewUser(
        adminCompanyId: adminCompanyId,
        userCompanyId: userCompanyId,
        userRole: userRole,
      );
    }).toList();
  }
  
  /// Vérifie si l'admin peut modifier un utilisateur
  static bool canModifyUser({
    required String adminCompanyId,
    required String userCompanyId,
    required String userRole,
  }) {
    // L'admin ne peut modifier que les utilisateurs de sa propre entreprise
    if (adminCompanyId != userCompanyId) {
      return false;
    }
    
    // L'admin ne peut modifier que les employés et clients
    // Il ne peut pas modifier les super admins ni les autres admins
    return userRole == 'employee' || userRole == 'client';
  }
}
