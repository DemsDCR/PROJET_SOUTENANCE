import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class CacheService {
  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();

  final Map<String, dynamic> _memoryCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  static const Duration _cacheExpiry = Duration(minutes: 5);

  // Vérifier si le cache est valide
  bool _isCacheValid(String key) {
    if (!_cacheTimestamps.containsKey(key)) return false;
    return DateTime.now().difference(_cacheTimestamps[key]!) < _cacheExpiry;
  }

  // Obtenir une valeur du cache
  T? getFromCache<T>(String key) {
    if (_isCacheValid(key)) {
      return _memoryCache[key] as T?;
    }
    _memoryCache.remove(key);
    _cacheTimestamps.remove(key);
    return null;
  }

  // Mettre en cache une valeur
  void setCache(String key, dynamic value) {
    _memoryCache[key] = value;
    _cacheTimestamps[key] = DateTime.now();
  }

  // Invalider le cache pour une clé spécifique
  void invalidateCache(String key) {
    _memoryCache.remove(key);
    _cacheTimestamps.remove(key);
  }

  // Invalider le cache pour un pattern
  void invalidateCachePattern(String pattern) {
    _memoryCache.removeWhere((key, value) => key.contains(pattern));
    _cacheTimestamps.removeWhere((key, value) => key.contains(pattern));
  }

  // Sauvegarder le cache dans SharedPreferences
  Future<void> saveCacheToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheData = {
        'cache': _memoryCache,
        'timestamps': _cacheTimestamps.map((k, v) => MapEntry(k, v.millisecondsSinceEpoch)),
      };
      await prefs.setString('app_cache', jsonEncode(cacheData));
    } catch (e) {
      print('Erreur lors de la sauvegarde du cache: $e');
    }
  }

  // Charger le cache depuis SharedPreferences
  Future<void> loadCacheFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheString = prefs.getString('app_cache');
      if (cacheString != null) {
        final cacheData = jsonDecode(cacheString);
        _memoryCache.addAll(Map<String, dynamic>.from(cacheData['cache'] ?? {}));
        final timestamps = Map<String, int>.from(cacheData['timestamps'] ?? {});
        _cacheTimestamps.addAll(timestamps.map((k, v) => MapEntry(k, DateTime.fromMillisecondsSinceEpoch(v))));
      }
    } catch (e) {
      print('Erreur lors du chargement du cache: $e');
    }
  }

  // Nettoyer le cache expiré
  void cleanExpiredCache() {
    final now = DateTime.now();
    _cacheTimestamps.removeWhere((key, timestamp) {
      if (now.difference(timestamp) >= _cacheExpiry) {
        _memoryCache.remove(key);
        return true;
      }
      return false;
    });
  }

  // Vider tout le cache
  void clearAllCache() {
    _memoryCache.clear();
    _cacheTimestamps.clear();
  }
}

