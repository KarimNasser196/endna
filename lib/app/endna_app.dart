import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../core/di/injection_container.dart';
import '../core/theme/app_theme.dart';
import '../features/addresses/presentation/cubit/address_cubit.dart';
import '../features/admin/presentation/admin_shell.dart';
import '../features/admin/presentation/cubit/admin_cubit.dart';
import '../features/auth/domain/entities/app_user.dart';
import '../features/auth/presentation/auth_page.dart';
import '../features/auth/presentation/reset_password_page.dart';
import '../features/auth/presentation/cubit/auth_cubit.dart';
import '../features/cart/presentation/cubit/cart_cubit.dart';
import '../features/catalog/presentation/cubit/catalog_cubit.dart';
import '../features/commission_wallet/presentation/cubit/commission_wallet_cubit.dart';
import '../core/services/notification_service.dart';
import '../core/services/realtime_sync_service.dart';
import '../features/customer/presentation/customer_shell.dart';
import '../features/notifications/presentation/cubit/notification_cubit.dart';
import '../features/orders/presentation/cubit/orders_cubit.dart';
import '../features/restaurant/presentation/restaurant_shell.dart';
import 'app_role.dart';

class EndnaApp extends StatelessWidget {
  const EndnaApp({super.key, required this.role});

  final AppRole role;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: role.title,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: MultiBlocProvider(
        providers: [
          BlocProvider(create: (_) => sl<AuthCubit>()..load()),
          BlocProvider(create: (_) => sl<AddressCubit>()),
          BlocProvider(create: (_) => sl<CatalogCubit>()..load()),
          BlocProvider(create: (_) => sl<CartCubit>()),
          BlocProvider(create: (_) => sl<OrdersCubit>()),
          BlocProvider(create: (_) => sl<CommissionWalletCubit>()),
          BlocProvider(create: (_) => sl<NotificationCubit>()),
          BlocProvider(create: (_) => sl<AdminCubit>()),
        ],
        child: _isPasswordRecoveryLink
            ? const ResetPasswordPage()
            : _AuthGate(role: role),
      ),
    );
  }
}

bool get _isPasswordRecoveryLink {
  final uri = Uri.base;
  final fragment = Uri.splitQueryString(uri.fragment);
  return uri.queryParameters.containsKey('code') ||
      fragment['type'] == 'recovery' ||
      fragment.containsKey('access_token');
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.role});

  final AppRole role;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> with WidgetsBindingObserver {
  StreamSubscription<Map<String, String>>? _notificationSubscription;
  StreamSubscription<RealtimeTable>? _realtimeSubscription;
  Timer? _pollingTimer;
  Timer? _debounceTimer;
  final _pendingTables = <RealtimeTable>{};
  bool _isForeground = true;

  AppRole get role => widget.role;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationSubscription = NotificationService
        .instance
        .onNotificationOpened
        .listen((_) => _refreshAll(silent: true));
    _realtimeSubscription = sl<RealtimeSyncService>().changes.listen(
      _onRealtimeChange,
    );
    _pollingTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_isForeground) {
        context.read<AuthCubit>().refresh();
        _refreshAll(silent: true);
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) {
      context.read<AuthCubit>().refresh();
      _refreshAll(silent: true);
    }
  }

  void _onRealtimeChange(RealtimeTable table) {
    _pendingTables.add(table);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final tables = Set<RealtimeTable>.of(_pendingTables);
      _pendingTables.clear();
      _refreshForTables(tables);
    });
  }

  void _refreshForTables(Set<RealtimeTable> tables) {
    if (!mounted) return;
    final user = context.read<AuthCubit>().currentUser;

    if (tables.any(
      (table) => const {
        RealtimeTable.orders,
        RealtimeTable.payments,
        RealtimeTable.refunds,
      }.contains(table),
    )) {
      context.read<OrdersCubit>().load(silent: true);
    }

    if (tables.any(
      (table) => const {
        RealtimeTable.restaurants,
        RealtimeTable.menuItems,
        RealtimeTable.offers,
      }.contains(table),
    )) {
      context.read<CatalogCubit>().load(silent: true);
    }

    if (user?.role == UserRole.restaurantOwner &&
        tables.any(
          (table) => const {
            RealtimeTable.commissionWallets,
            RealtimeTable.topupRequests,
            RealtimeTable.orders,
          }.contains(table),
        )) {
      context.read<CommissionWalletCubit>().load(
        user?.restaurantId ?? '',
        silent: true,
      );
    }

    if (role == AppRole.admin && user?.role == UserRole.admin) {
      context.read<AdminCubit>().load(silent: true);
    }
  }

  void _refreshAll({required bool silent}) {
    if (!mounted) return;
    final user = context.read<AuthCubit>().currentUser;
    context.read<CatalogCubit>().load(silent: silent);
    if (user != null) {
      context.read<OrdersCubit>().load(silent: silent);
    }
    if (user?.role == UserRole.restaurantOwner) {
      context.read<CommissionWalletCubit>().load(
        user?.restaurantId ?? '',
        silent: silent,
      );
    }
    if (role == AppRole.admin && user?.role == UserRole.admin) {
      context.read<AdminCubit>().load(silent: silent);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationSubscription?.cancel();
    _realtimeSubscription?.cancel();
    _pollingTimer?.cancel();
    _debounceTimer?.cancel();
    sl<RealtimeSyncService>().stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AuthCubit, AuthState>(
      listenWhen: (previous, current) =>
          current is AuthAuthenticated || current is AuthUnauthenticated,
      listener: (context, state) {
        if (state is AuthAuthenticated) {
          context.read<NotificationCubit>().start(
            user: state.user,
            appRole: role,
          );
          sl<RealtimeSyncService>().start(
            userId: state.user.id,
            appRole: role.name,
          );
        } else if (state is AuthUnauthenticated) {
          context.read<NotificationCubit>().stop();
          sl<RealtimeSyncService>().stop();
        }
        context.read<CatalogCubit>().load();
        context.read<OrdersCubit>().load();
        context.read<AddressCubit>().load(silent: true);
        if (state is AuthAuthenticated) {
          if (state.user.role == UserRole.restaurantOwner) {
            context.read<CommissionWalletCubit>().load(
              state.user.restaurantId ?? '',
            );
          }
          if (state.user.role == UserRole.admin) {
            context.read<AdminCubit>().load();
          }
        }
      },
      builder: (context, state) {
        if (role == AppRole.customer) {
          return const CustomerShell();
        }

        return switch (state) {
          AuthInitial() || AuthLoading() => const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          ),
          AuthUnauthenticated() => AuthPage(
            title: role == AppRole.restaurant ? 'دخول المطاعم' : 'دخول الأدمن',
            allowGoogle: false,
          ),
          AuthAuthenticated(:final user) => _authorizedShell(context, user),
        };
      },
    );
  }

  Widget _authorizedShell(BuildContext context, AppUser user) {
    final allowed = switch (role) {
      AppRole.customer => true,
      AppRole.restaurant => user.role == UserRole.restaurantOwner,
      AppRole.admin => user.role == UserRole.admin,
    };

    if (!allowed) {
      return _BlockedPage(
        title: 'الحساب ده مش مخصص للتطبيق ده',
        message:
            'أنت مسجل كـ${user.role.label}. سجل خروج وادخل بحساب ${role == AppRole.restaurant ? 'صاحب مطعم' : 'أدمن'}.',
      );
    }

    if (role == AppRole.restaurant && user.restaurantId == null) {
      return const _BlockedPage(
        title: 'لسه مفيش مطعم مربوط بحسابك',
        message:
            'الأدمن لازم ينشئ المطعم ويربطه بحسابك قبل ما تقدر تستقبل طلبات.',
      );
    }

    return switch (role) {
      AppRole.customer => const CustomerShell(),
      AppRole.restaurant => const RestaurantShell(),
      AppRole.admin => const AdminShell(),
    };
  }
}

class _BlockedPage extends StatelessWidget {
  const _BlockedPage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.lock_outline, size: 54),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                Text(message, textAlign: TextAlign.center),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: () => context.read<AuthCubit>().signOut(),
                  child: const Text('تسجيل خروج'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
