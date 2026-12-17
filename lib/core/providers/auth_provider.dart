import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/tenant_brand.dart';
import '../security/user_role.dart';
import '../session/user_session.dart';
import '../services/auth_api_service.dart';
import '../services/auth_storage_service.dart';
import '../services/tenants_api_service.dart';

class AuthState {
  final UserRole? role;
  final bool isLoading;
  final String? error;
  final String? tenantCode;
  final String? tenantName;
  final TenantBrand? brand;
  final String? userId;
  final String? email;
  final String? firstName;
  final String? lastName;
  final String? className;

  const AuthState({
    this.role,
    this.isLoading = false,
    this.error,
    this.tenantCode,
    this.tenantName,
    this.brand,
    this.userId,
    this.email,
    this.firstName,
    this.lastName,
    this.className,
  });

  TenantBrand get schoolBrand =>
      brand ??
      TenantBrand(
        name: tenantName ?? 'Établissement',
        code: tenantCode ?? '',
      );

  bool get isLoggedIn => role != null;
  bool get isAdmin => role == UserRole.admin;
  bool get isFounder => role == UserRole.founder;
  bool get isDirector => role == UserRole.director;
  /// OWNER_ROLES Nest — écriture users / classes (pas le directeur).
  bool get isOwner =>
      role == UserRole.admin || role == UserRole.founder;
  /// Direction — même tableau de bord admin.
  bool get isDirection =>
      role == UserRole.admin ||
      role == UserRole.founder ||
      role == UserRole.director;
  bool get isTeacher => role == UserRole.teacher;
  bool get isParent => role == UserRole.parent;
  bool get isStudent => role == UserRole.student;
  bool get isCensor => role == UserRole.censor;
  bool get isSurveillant => role == UserRole.surveillant;
  bool get isEducator => role == UserRole.educator;
  bool get isSecretary => role == UserRole.secretary;
  bool get isAccountant => role == UserRole.accountant;
  bool get isCashier => role == UserRole.cashier;
  bool get isRh => role == UserRole.rh;
  bool get isFinanceStaff =>
      role == UserRole.accountant || role == UserRole.cashier;

  String get fullName {
    if (firstName != null && lastName != null) {
      return '$firstName $lastName';
    }
    if (firstName != null) {
      return firstName!;
    }
    if (lastName != null) {
      return lastName!;
    }
    return email ?? '';
  }

  AuthState copyWith({
    UserRole? role,
    bool? isLoading,
    Object? error = _unset,
    String? tenantCode,
    String? tenantName,
    TenantBrand? brand,
    String? userId,
    String? email,
    String? firstName,
    String? lastName,
    String? className,
  }) =>
      AuthState(
        role: role ?? this.role,
        isLoading: isLoading ?? this.isLoading,
        error: identical(error, _unset) ? this.error : error as String?,
        tenantCode: tenantCode ?? this.tenantCode,
        tenantName: tenantName ?? this.tenantName,
        brand: brand ?? this.brand,
        userId: userId ?? this.userId,
        email: email ?? this.email,
        firstName: firstName ?? this.firstName,
        lastName: lastName ?? this.lastName,
        className: className ?? this.className,
      );
}

const _unset = Object();

/// Incrémenté à chaque logout / 401 pour que les providers async se rafraîchissent.
final logoutEpochProvider = StateProvider<int>((ref) => 0);

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._ref) : super(const AuthState()) {
    _checkStoredAuth();
  }

  final Ref _ref;

  Future<void> _checkStoredAuth() async {
    final isLogged = await AuthStorageService.isLoggedIn();
    if (!isLogged) {
      return;
    }
    final role = await AuthStorageService.getUserRole();
    final tenantCode = await AuthStorageService.getTenantCode();
    final tenantName = await AuthStorageService.getTenantName();
    final brand = await AuthStorageService.getTenantBrand();
    final userId = await AuthStorageService.getUserId();
    final email = await AuthStorageService.getUserEmail();
    final firstName = await AuthStorageService.read('first_name');
    final lastName = await AuthStorageService.read('last_name');
    final className = await AuthStorageService.read('class_name');
    final parsed = _parseRole(role);
    if (parsed != null) {
      UserSession.setRole(parsed);
    }
    state = state.copyWith(
      role: parsed,
      tenantCode: tenantCode,
      tenantName: tenantName,
      brand: brand,
      userId: userId,
      email: email,
      firstName: firstName,
      lastName: lastName,
      className: className,
    );
    // Refresh branding depuis l’API (tous rôles) — ignore les erreurs réseau
    // ignore: unawaited_futures
    _refreshBrandFromApi();
  }

  Future<void> _refreshBrandFromApi() async {
    try {
      if (!state.isLoggedIn) return;
      final fresh = await TenantsApiService.getMe();
      if (!state.isLoggedIn) return;
      await updateBrand(fresh);
    } catch (_) {
      /* conserver brand local */
    }
  }

  Future<void> updateBrand(TenantBrand brand) async {
    if (!state.isLoggedIn) return;
    await AuthStorageService.saveTenantBrand(brand);
    if (!state.isLoggedIn) return;
    state = state.copyWith(
      tenantCode: brand.code,
      tenantName: brand.name,
      brand: brand,
    );
  }

  Future<void> login({
    required String tenantCode,
    required String email,
    required String password,
    required String role,
  }) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      Map<String, dynamic> data;

      if (role == 'TEACHER') {
        data = await AuthApiService.loginTeacher(
          tenantCode: tenantCode,
          email: email,
          password: password,
        );
        final teacher = data['teacher'] as Map<String, dynamic>;
        final tenant = data['tenant'] as Map<String, dynamic>?;
        await AuthStorageService.write(
            'first_name', teacher['firstName'] ?? '');
        await AuthStorageService.write('last_name', teacher['lastName'] ?? '');
        UserSession.setRole(UserRole.teacher);
        final brand = TenantBrand.fromTenantMap(tenant);
        state = state.copyWith(
          role: UserRole.teacher,
          tenantCode: tenant?['code'] ?? tenantCode,
          tenantName: tenant?['name'] ?? tenantCode,
          brand: brand,
          userId: teacher['id'],
          email: teacher['email'],
          firstName: teacher['firstName'],
          lastName: teacher['lastName'],
          isLoading: false,
        );
        // ignore: unawaited_futures
        _refreshBrandFromApi();
      } else {
        data = await AuthApiService.login(
          tenantCode: tenantCode,
          email: email,
          password: password,
        );
        final user = data['user'] as Map<String, dynamic>;
        final tenant = data['tenant'] as Map<String, dynamic>;
        final expected = _parseRole(role);
        final actual = _parseRole(user['role'] as String?);

        if (actual == null) {
          await AuthStorageService.clearAll();
          state = state.copyWith(
            isLoading: false,
            error: 'Rôle non reconnu pour ce compte',
          );
          return;
        }

        if (expected != null && expected != actual) {
          await AuthStorageService.clearAll();
          state = state.copyWith(
            isLoading: false,
            error:
                'Profil incorrect. Ce compte est « ${actual.label} ». Sélectionnez le bon profil.',
          );
          return;
        }

        await AuthStorageService.write('first_name', user['firstName'] ?? '');
        await AuthStorageService.write('last_name', user['lastName'] ?? '');
        if (user['class'] != null) {
          await AuthStorageService.write(
              'class_name', user['class']['name'] ?? '');
        }
        UserSession.setRole(actual);
        final brand = TenantBrand.fromTenantMap(tenant);
        state = state.copyWith(
          role: actual,
          tenantCode: tenant['code'],
          tenantName: tenant['name'],
          brand: brand,
          userId: user['id'],
          email: user['email'],
          firstName: user['firstName'],
          lastName: user['lastName'],
          className: user['class']?['name'],
          isLoading: false,
        );
        // ignore: unawaited_futures
        _refreshBrandFromApi();
      }
    } on DioException catch (e) {
      final message = e.response?.data?['message'] ?? 'Erreur de connexion';
      state = state.copyWith(isLoading: false, error: message.toString());
    } catch (e) {
      state = state.copyWith(
          isLoading: false, error: 'Impossible de joindre le serveur');
    }
  }

  /// Applique une session réelle déjà persistée (ex. après join).
  Future<void> applyJoinedSession({
    required UserRole role,
    required String tenantCode,
    required String tenantName,
    String? userId,
    String? email,
    String? firstName,
    String? lastName,
    String? className,
  }) async {
    UserSession.setRole(role);
    state = AuthState(
      role: role,
      tenantCode: tenantCode,
      tenantName: tenantName,
      userId: userId,
      email: email,
      firstName: firstName,
      lastName: lastName,
      className: className,
    );
  }

  /// Déconnexion explicite. Invalide la session et bump [logoutEpochProvider]
  /// pour que les callers / providers qui le watchent se réinitialisent.
  Future<void> logout() async {
    await AuthApiService.logout();
    await UserSession.clear();
    state = const AuthState();
    _ref.read(logoutEpochProvider.notifier).state++;
  }

  /// Appelé après un 401 (token expiré) — storage déjà vidé par l'intercepteur.
  void onUnauthorized() {
    // clear() est sync en pratique (rôle null) ; fire-and-forget ok ici.
    UserSession.clear();
    state = const AuthState();
    _ref.read(logoutEpochProvider.notifier).state++;
  }

  void clearError() => state = state.copyWith(error: null);

  UserRole? _parseRole(String? role) => switch (role) {
        'ADMIN' => UserRole.admin,
        'FOUNDER' => UserRole.founder,
        'DIRECTOR' => UserRole.director,
        'CENSOR' => UserRole.censor,
        'SURVEILLANT' => UserRole.surveillant,
        'EDUCATOR' => UserRole.educator,
        'SECRETARY' => UserRole.secretary,
        'ACCOUNTANT' => UserRole.accountant,
        'CASHIER' => UserRole.cashier,
        'TEACHER' => UserRole.teacher,
        'RH' => UserRole.rh,
        'PARENT' => UserRole.parent,
        'STUDENT' => UserRole.student,
        _ => null,
      };
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(ref),
);
