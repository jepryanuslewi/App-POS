import 'dart:convert';

import 'package:geprekbrotherid/main.dart';
import 'package:geprekbrotherid/models/product_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lapis 1: Memory Cache dengan TTL untuk akses instan dalam satu sesi.
class AppMemoryCache {
  AppMemoryCache._();

  static final AppMemoryCache instance = AppMemoryCache._();

  static const Duration defaultProductsTtl = Duration(minutes: 5);
  static const Duration defaultCategoriesTtl = Duration(minutes: 10);
  static const Duration defaultProfileTtl = Duration(minutes: 5);

  List<Product>? _products;
  DateTime? _productsUpdatedAt;

  List<Map<String, dynamic>>? _categories;
  DateTime? _categoriesUpdatedAt;

  Map<String, dynamic>? _profile;
  String? _profileUserId;
  DateTime? _profileUpdatedAt;

  bool isProductsValid({Duration ttl = defaultProductsTtl}) {
    final updatedAt = _productsUpdatedAt;
    if (_products == null || updatedAt == null) return false;
    return DateTime.now().difference(updatedAt) < ttl;
  }

  bool isCategoriesValid({Duration ttl = defaultCategoriesTtl}) {
    final updatedAt = _categoriesUpdatedAt;
    if (_categories == null || updatedAt == null) return false;
    return DateTime.now().difference(updatedAt) < ttl;
  }

  bool isProfileValid(String userId, {Duration ttl = defaultProfileTtl}) {
    final updatedAt = _profileUpdatedAt;
    if (_profile == null || _profileUserId != userId || updatedAt == null) {
      return false;
    }
    return DateTime.now().difference(updatedAt) < ttl;
  }

  List<Product>? get products =>
      _products == null ? null : List<Product>.unmodifiable(_products!);

  List<Map<String, dynamic>>? get categories => _categories == null
      ? null
      : _categories!.map((e) => Map<String, dynamic>.from(e)).toList();

  Map<String, dynamic>? getProfile(String userId) {
    if (_profile == null || _profileUserId != userId) return null;
    return Map<String, dynamic>.from(_profile!);
  }

  void setProducts(List<Product> items, {DateTime? timestamp}) {
    _products = List<Product>.from(items);
    _productsUpdatedAt = timestamp ?? DateTime.now();
  }

  void setCategories(List<Map<String, dynamic>> items, {DateTime? timestamp}) {
    _categories = items.map((e) => Map<String, dynamic>.from(e)).toList();
    _categoriesUpdatedAt = timestamp ?? DateTime.now();
  }

  void setProfile(
    String userId,
    Map<String, dynamic> data, {
    DateTime? timestamp,
  }) {
    _profileUserId = userId;
    _profile = Map<String, dynamic>.from(data);
    _profileUpdatedAt = timestamp ?? DateTime.now();
  }

  void invalidateProducts() {
    _products = null;
    _productsUpdatedAt = null;
  }

  void invalidateCategories() {
    _categories = null;
    _categoriesUpdatedAt = null;
  }

  void invalidateProfile() {
    _profile = null;
    _profileUserId = null;
    _profileUpdatedAt = null;
  }

  void clearAll() {
    invalidateProducts();
    invalidateCategories();
    invalidateProfile();
  }
}

/// Lapis 2: Persistent Disk Cache menggunakan SharedPreferences (snapshot JSON).
class AppDiskCache {
  AppDiskCache._();

  static final AppDiskCache instance = AppDiskCache._();

  static const String _productsKey = 'cache_products_v1';
  static const String _categoriesKey = 'cache_categories_v1';
  static const String _profileKey = 'cache_profile_v1';

  Future<List<Product>?> getProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_productsKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final items = decoded['items'];
      if (items is! List) return null;

      return items
          .map((e) => Product.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProducts(List<Product> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'updated_at': DateTime.now().toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
      });
      await prefs.setString(_productsKey, payload);
    } catch (_) {
      // Abaikan error penyimpanan disk agar tidak mengganggu alur utama.
    }
  }

  Future<List<Map<String, dynamic>>?> getCategories() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_categoriesKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final items = decoded['items'];
      if (items is! List) return null;

      return items.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCategories(List<Map<String, dynamic>> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'updated_at': DateTime.now().toIso8601String(),
        'items': items,
      });
      await prefs.setString(_categoriesKey, payload);
    } catch (_) {
      // Abaikan error penyimpanan disk agar tidak mengganggu alur utama.
    }
  }

  Future<Map<String, dynamic>?> getProfile(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_profileKey);
      if (raw == null || raw.isEmpty) return null;

      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if (decoded['user_id'] != userId) return null;

      final data = decoded['data'];
      if (data is! Map) return null;
      return Map<String, dynamic>.from(data);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveProfile(String userId, Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = jsonEncode({
        'user_id': userId,
        'updated_at': DateTime.now().toIso8601String(),
        'data': data,
      });
      await prefs.setString(_profileKey, payload);
    } catch (_) {
      // Abaikan error penyimpanan disk agar tidak mengganggu alur utama.
    }
  }

  Future<void> clearProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_profileKey);
    } catch (_) {}
  }

  Future<void> clearAll() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_productsKey);
      await prefs.remove(_categoriesKey);
      await prefs.remove(_profileKey);
    } catch (_) {}
  }
}

/// Koordinator cache dua lapis (Memory -> Disk -> Supabase).
class AppCacheService {
  AppCacheService._();

  static final AppMemoryCache _memory = AppMemoryCache.instance;
  static final AppDiskCache _disk = AppDiskCache.instance;

  /// Mengambil daftar semua produk aktif (tidak terhapus).
  /// Urutan: Memory Cache (TTL) -> Disk Cache (snapshot) -> Supabase.
  static Future<List<Product>> getProducts({
    bool forceRefresh = false,
    void Function(List<Product> cached)? onCached,
  }) async {
    if (!forceRefresh && _memory.isProductsValid()) {
      final mem = _memory.products!;
      onCached?.call(mem);
      return mem;
    }

    if (!forceRefresh) {
      final diskItems = await _disk.getProducts();
      if (diskItems != null) {
        _memory.setProducts(diskItems);
        onCached?.call(diskItems);
      }
    }

    try {
      final response = await supabase
          .from('products')
          .select()
          .isFilter('deleted_at', null)
          .order('id', ascending: true);

      final fresh = (response as List)
          .map((item) => Product.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();

      _memory.setProducts(fresh);
      await _disk.saveProducts(fresh);
      return fresh;
    } catch (e) {
      final fallback = _memory.products ?? await _disk.getProducts();
      if (fallback != null) return fallback;
      rethrow;
    }
  }

  /// Mengambil daftar kategori.
  /// Urutan: Memory Cache (TTL) -> Disk Cache (snapshot) -> Supabase.
  static Future<List<Map<String, dynamic>>> getCategories({
    bool forceRefresh = false,
    void Function(List<Map<String, dynamic>> cached)? onCached,
  }) async {
    if (!forceRefresh && _memory.isCategoriesValid()) {
      final mem = _memory.categories!;
      onCached?.call(mem);
      return mem;
    }

    if (!forceRefresh) {
      final diskItems = await _disk.getCategories();
      if (diskItems != null) {
        _memory.setCategories(diskItems);
        onCached?.call(diskItems);
      }
    }

    try {
      final response = await supabase
          .from('categories')
          .select()
          .order('id', ascending: true);

      final fresh = (response as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();

      _memory.setCategories(fresh);
      await _disk.saveCategories(fresh);
      return fresh;
    } catch (e) {
      final fallback = _memory.categories ?? await _disk.getCategories();
      if (fallback != null) return fallback;
      rethrow;
    }
  }

  /// Mengambil profil user (nama, email, role).
  /// Urutan: Memory Cache (TTL) -> Disk Cache (snapshot) -> Supabase.
  static Future<Map<String, dynamic>?> getProfile(
    String userId, {
    bool forceRefresh = false,
    void Function(Map<String, dynamic> cached)? onCached,
  }) async {
    if (!forceRefresh && _memory.isProfileValid(userId)) {
      final mem = _memory.getProfile(userId)!;
      onCached?.call(mem);
      return mem;
    }

    if (!forceRefresh) {
      final diskProfile = await _disk.getProfile(userId);
      if (diskProfile != null) {
        _memory.setProfile(userId, diskProfile);
        onCached?.call(diskProfile);
      }
    }

    try {
      final data = await supabase
          .from('profiles')
          .select('nama, email, role')
          .eq('id', userId)
          .maybeSingle();

      if (data == null) return _memory.getProfile(userId);

      final fresh = Map<String, dynamic>.from(data);
      _memory.setProfile(userId, fresh);
      await _disk.saveProfile(userId, fresh);
      return fresh;
    } catch (e) {
      final fallback = _memory.getProfile(userId) ?? await _disk.getProfile(userId);
      if (fallback != null) return fallback;
      rethrow;
    }
  }

  /// Menyimpan profil langsung ke cache (misalnya setelah login atau edit profil).
  static Future<void> cacheProfile(
    String userId,
    Map<String, dynamic> data,
  ) async {
    _memory.setProfile(userId, data);
    await _disk.saveProfile(userId, data);
  }

  static void invalidateProducts() {
    _memory.invalidateProducts();
  }

  static void invalidateCategories() {
    _memory.invalidateCategories();
  }

  static void invalidateProfile() {
    _memory.invalidateProfile();
  }

  /// Menghapus cache profil saat logout (katalog tetap bisa dipertahankan).
  static Future<void> clearProfileOnLogout() async {
    _memory.invalidateProfile();
    await _disk.clearProfile();
  }

  /// Menghapus seluruh cache memori & disk.
  static Future<void> clearAll() async {
    _memory.clearAll();
    await _disk.clearAll();
  }
}
