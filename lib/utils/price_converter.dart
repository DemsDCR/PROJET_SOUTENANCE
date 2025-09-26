/// Utilitaire pour la conversion des prix entre euros et FCFA
class PriceConverter {
  // Taux de conversion approximatif : 1 EUR = 655 FCFA
  static const double _euroToFcfaRate = 655.0;
  
  /// Convertit un prix d'euros vers FCFA
  static double euroToFcfa(double euroPrice) {
    return euroPrice * _euroToFcfaRate;
  }
  
  /// Convertit un prix de FCFA vers euros
  static double fcfaToEuro(double fcfaPrice) {
    return fcfaPrice / _euroToFcfaRate;
  }
  
  /// Formate un prix en FCFA avec le symbole approprié
  static String formatFcfa(double price) {
    return '${price.toStringAsFixed(0)} FCFA';
  }
  
  /// Formate un prix en euros avec le symbole approprié
  static String formatEuro(double price) {
    return '${price.toStringAsFixed(2)}€';
  }
  
  /// Convertit et formate un prix d'euros vers FCFA
  static String convertAndFormatEuroToFcfa(double euroPrice) {
    final fcfaPrice = euroToFcfa(euroPrice);
    return formatFcfa(fcfaPrice);
  }
}
