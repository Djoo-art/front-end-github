import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'dart:async';
import '../models/domain_models.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  Chercheur? _currentChercheur;
  bool _isAuthenticated = false;
  bool _isLoading = false;
  String? _error;
  bool _disposed = false;

  final _authStateController = StreamController<void>.broadcast();

  /// Stream that emits whenever authentication state changes.
  /// Used by GoRouter to refresh without coupling to notifyListeners().
  Stream<void> get authStateStream => _authStateController.stream;

  void _notifyAuthState() {
    if (!_disposed) _authStateController.add(null);
  }

  @override
  void dispose() {
    _disposed = true;
    _authStateController.close();
    super.dispose();
  }

  void _notify() {
    if (_disposed || !hasListeners) return;
    try {
      if (SchedulerBinding.instance.schedulerPhase != SchedulerPhase.idle) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (!_disposed && hasListeners) {
            try {
              notifyListeners();
            } catch (_) {}
          }
        });
      } else {
        notifyListeners();
      }
    } on AssertionError catch (_) {
      // Listeners mutating during notification — defer to next frame
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!_disposed && hasListeners) {
          try {
            notifyListeners();
          } catch (_) {}
        }
      });
    } catch (_) {}
  }

  Chercheur? get currentChercheur => _currentChercheur;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get error => _error;
  String? get userId => _currentChercheur?.id;

  // ─── LOGIN ────────────────────────────────────────────────────
  Future<String?> signIn(String email, String password) async {
    _isLoading = true;
    _error = null;
    _notify();

    try {
      final data = await AuthService.login(email: email, password: password);
      _currentChercheur = _mapUser(data['user']);
      _isAuthenticated = true;
      _notifyAuthState(); // ← router refresh via stream, not notifyListeners
      return null; // success
    } on ApiException catch (e) {
      _error = e.message;
      return e.message;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  // ─── REGISTER ─────────────────────────────────────────────────
  Future<String?> signUp({
    required String name,
    required String email,
    required String password,
    required String institution,
    required String researchArea,
  }) async {
    _isLoading = true;
    _error = null;
    _notify();

    try {
      await AuthService.register(
        email: email,
        password: password,
        name: name,
        institution: institution,
        researchArea: researchArea,
      );
      return await signIn(email, password);
    } on ApiException catch (e) {
      _error = e.message;
      _isLoading = false;
      _notify();
      return e.message;
    }
  }

  // ─── LOGOUT ───────────────────────────────────────────────────
  Future<void> signOut() async {
    await AuthService.logout();
    _currentChercheur = null;
    _isAuthenticated = false;
    _error = null;
    _notifyAuthState(); // ← triggers router redirect
    _notify();
  }

  // ─── RESTORE SESSION ──────────────────────────────────────────
  /// Call once at startup to restore session from saved token.
  Future<void> restoreSession() async {
    if (TokenStorage.get() != null) {
      try {
        final data = await UserService.getProfile();
        _currentChercheur = _mapUser(data);
        _isAuthenticated = true;
        _notifyAuthState();
        _notify();
      } on ApiException {
        await TokenStorage.clear();
        _isAuthenticated = false;
        _notifyAuthState();
        _notify();
      }
    }
  }

  // ─── UPDATE PROFILE ───────────────────────────────────────────
  Future<String?> updateProfile({
    String? name,
    String? institution,
    String? researchArea,
    String? bio,
    String? orcid,
  }) async {
    if (_currentChercheur == null) {
      _error = 'User not logged in';
      return _error;
    }

    _isLoading = true;
    _error = null;
    _notify();

    try {
      await UserService.updateProfile(
        name: name,
        institution: institution,
        researchArea: researchArea,
        bio: bio,
        orcid: orcid,
      );

      _currentChercheur = Chercheur(
        id: _currentChercheur!.id,
        name: name ?? _currentChercheur!.name,
        email: _currentChercheur!.email,
        password: _currentChercheur!.password,
        institution: institution ?? _currentChercheur!.institution,
        researchArea: researchArea ?? _currentChercheur!.researchArea,
      );

      _notify();
      return null; // success
    } on ApiException catch (e) {
      _error = e.message;
      _notify();
      return e.message;
    } finally {
      _isLoading = false;
      _notify();
    }
  }

  // ─── CHANGE PASSWORD ──────────────────────────────────────────
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_currentChercheur == null) return 'User not logged in';

    try {
      await UserService.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      return null; // success
    } on ApiException catch (e) {
      return e.message;
    }
  }

  // ─── HELPER ───────────────────────────────────────────────────
  Chercheur _mapUser(Map<String, dynamic> u) {
    return Chercheur(
      id: u['id'].toString(),
      name: u['name'] ?? '',
      email: u['email'] ?? '',
      password: '',
      institution: u['institution'] ?? '',
      researchArea: u['research_area'] ?? '',
    );
  }
}
