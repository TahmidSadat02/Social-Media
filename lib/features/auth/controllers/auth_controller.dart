import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../supabase_config.dart';
import '../../../models/user_model.dart';
import '../../../core/utils/validators.dart';

class AuthController extends ChangeNotifier {
  final supabase = SupabaseConfig.client;

  UserModel? _currentUser;
  bool _isLoading = false;
  String? _error;
  bool _isAuthenticated = false;
  bool _isPasswordRecovery = false;
  StreamSubscription<AuthState>? _authSubscription;

  UserModel? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isAuthenticated => _isAuthenticated;
  bool get isPasswordRecovery => _isPasswordRecovery;

  String _mapAuthError(Object error) {
    final raw = error.toString();
    final normalized = raw.toLowerCase();

    if (normalized.contains('failed host lookup') ||
        normalized.contains('socketexception')) {
      return 'Unable to connect to the server. Check internet access and verify Supabase URL/key in configuration.';
    }

    if (normalized.contains('invalid login credentials')) {
      return 'Invalid email or password.';
    }

    if (normalized.contains('email not confirmed')) {
      return 'Please verify your email before logging in.';
    }

    if (normalized.contains('rate limit') ||
        normalized.contains('only request this after')) {
      return 'Too many reset requests. Please wait a moment before trying again.';
    }

    if (normalized.contains('new password should be different')) {
      return 'New password must be different from your current password.';
    }

    if (error is AuthException) {
      return error.message;
    }

    return raw;
  }

  void _listenToAuthChanges() {
    _authSubscription ??= supabase.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.passwordRecovery) {
        _isPasswordRecovery = true;
        _error = null;
        notifyListeners();
      } else if (data.event == AuthChangeEvent.signedOut) {
        _isPasswordRecovery = false;
        _isAuthenticated = false;
        _currentUser = null;
        notifyListeners();
      }
    });
  }

  Future<void> initialize() async {
    _listenToAuthChanges();
    try {
      _isLoading = true;
      _error = null;

      final session = supabase.auth.currentSession;
      if (session != null) {
        await _loadUserProfile(session.user.id);
        _isAuthenticated = true;
      } else {
        _isAuthenticated = false;
      }
    } catch (e) {
      _error = _mapAuthError(e);
      _isAuthenticated = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signup({
    required String email,
    required String password,
    required String username,
  }) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final trimmedEmail = email.trim();
      final trimmedUsername = username.trim();

      final emailError = Validators.validateEmail(trimmedEmail);
      if (emailError != null) {
        _error = emailError;
        _isLoading = false;
        notifyListeners();
        return;
      }

      final passwordError = Validators.validatePassword(password);
      if (passwordError != null) {
        _error = passwordError;
        _isLoading = false;
        notifyListeners();
        return;
      }

      final usernameError = Validators.validateUsername(trimmedUsername);
      if (usernameError != null) {
        _error = usernameError;
        _isLoading = false;
        notifyListeners();
        return;
      }

      // Sign up with Supabase
      final response = await supabase.auth.signUp(
        email: trimmedEmail,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Failed to create user');
      }

      // Create profile in database
      await supabase.from('profiles').insert({
        'id': response.user!.id,
        'username': trimmedUsername,
        'full_name': trimmedUsername,
        'created_at': DateTime.now().toIso8601String(),
      });

      _currentUser = UserModel(
        id: response.user!.id,
        username: trimmedUsername,
        fullName: trimmedUsername,
        createdAt: DateTime.now(),
      );

      _isAuthenticated = true;
    } catch (e) {
      _error = _mapAuthError(e);
      _isAuthenticated = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> login({required String email, required String password}) async {
    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final trimmedEmail = email.trim();
      final response = await supabase.auth.signInWithPassword(
        email: trimmedEmail,
        password: password,
      );

      if (response.user == null) {
        throw Exception('Login failed');
      }

      await _loadUserProfile(response.user!.id);
      _isAuthenticated = true;
    } catch (e) {
      _error = _mapAuthError(e);
      _isAuthenticated = false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> sendPasswordResetEmail({required String email}) async {
    final trimmedEmail = email.trim();
    final emailError = Validators.validateEmail(trimmedEmail);
    if (emailError != null) {
      _error = emailError;
      notifyListeners();
      return false;
    }

    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      await supabase.auth.resetPasswordForEmail(
        trimmedEmail,
        redirectTo: kIsWeb ? Uri.base.origin : null,
      );
      return true;
    } catch (e) {
      _error = _mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updatePassword({required String newPassword}) async {
    final passwordError = Validators.validatePassword(newPassword);
    if (passwordError != null) {
      _error = passwordError;
      notifyListeners();
      return false;
    }

    try {
      _isLoading = true;
      _error = null;
      notifyListeners();

      final response = await supabase.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      final user = response.user ?? supabase.auth.currentUser;
      if (user != null) {
        await _loadUserProfile(user.id);
        _isAuthenticated = true;
      } else {
        _isAuthenticated = false;
      }
      _isPasswordRecovery = false;
      return true;
    } catch (e) {
      _error = _mapAuthError(e);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> cancelPasswordRecovery() async {
    _isPasswordRecovery = false;
    await logout();
  }

  Future<void> logout() async {
    try {
      _isLoading = true;
      await supabase.auth.signOut();
      _currentUser = null;
      _isAuthenticated = false;
      _isPasswordRecovery = false;
      _error = null;
    } catch (e) {
      _error = _mapAuthError(e);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadUserProfile(String userId) async {
    final response =
        await supabase.from('profiles').select().eq('id', userId).single();

    _currentUser = UserModel.fromJson(response);
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }
}
