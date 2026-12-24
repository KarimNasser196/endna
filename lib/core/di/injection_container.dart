import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/admin/domain/usecases/get_admin_snapshot.dart';
import '../../features/admin/presentation/cubit/admin_cubit.dart';
import '../../features/auth/data/datasources/supabase_auth_datasource.dart';
import '../../features/auth/data/repositories/auth_repository_impl.dart';
import '../../features/auth/domain/repositories/auth_repository.dart';
import '../../features/auth/domain/usecases/auth_usecases.dart';
import '../../features/auth/presentation/cubit/auth_cubit.dart';
import '../../features/cart/domain/usecases/cart_usecases.dart';
import '../../features/cart/presentation/cubit/cart_cubit.dart';
import '../../features/catalog/data/datasources/catalog_datasource.dart';
import '../../features/catalog/data/datasources/supabase_catalog_datasource.dart';
import '../../features/catalog/data/repositories/catalog_repository_impl.dart';
import '../../features/catalog/domain/repositories/catalog_repository.dart';
import '../../features/catalog/domain/usecases/get_catalog.dart';
import '../../features/catalog/presentation/cubit/catalog_cubit.dart';
import '../../features/commission_wallet/data/datasources/commission_wallet_datasource.dart';
import '../../features/commission_wallet/data/datasources/supabase_commission_wallet_datasource.dart';
import '../../features/commission_wallet/data/repositories/commission_wallet_repository_impl.dart';
import '../../features/commission_wallet/domain/repositories/commission_wallet_repository.dart';
import '../../features/commission_wallet/domain/usecases/commission_wallet_usecases.dart';
import '../../features/commission_wallet/presentation/cubit/commission_wallet_cubit.dart';
import '../../features/notifications/data/datasources/supabase_notification_datasource.dart';
import '../../features/notifications/data/repositories/notification_repository_impl.dart';
import '../../features/notifications/domain/repositories/notification_repository.dart';
import '../../features/notifications/domain/usecases/notification_usecases.dart';
import '../../features/notifications/presentation/cubit/notification_cubit.dart';
import '../../features/orders/data/datasources/order_datasource.dart';
import '../../features/orders/data/datasources/supabase_order_datasource.dart';
import '../../features/orders/data/repositories/order_repository_impl.dart';
import '../../features/orders/domain/repositories/order_repository.dart';
import '../../features/orders/domain/usecases/order_usecases.dart';
import '../../features/orders/presentation/cubit/orders_cubit.dart';
import '../services/realtime_sync_service.dart';
import '../services/supabase_service.dart';

final sl = GetIt.instance;

Future<void> configureDependencies() async {
  if (sl.isRegistered<CatalogRepository>()) return;

  sl.registerLazySingleton<SupabaseClient>(() => SupabaseService.client);
  sl.registerLazySingleton<RealtimeSyncService>(
    () => RealtimeSyncService(sl()),
  );

  // Data sources.
  sl
    ..registerLazySingleton<AuthDataSource>(() => SupabaseAuthDataSource(sl()))
    ..registerLazySingleton<CatalogDataSource>(
      () => SupabaseCatalogDataSource(sl()),
    )
    ..registerLazySingleton<NotificationDataSource>(
      () => SupabaseNotificationDataSource(sl()),
    )
    ..registerLazySingleton<OrderDataSource>(
      () => SupabaseOrderDataSource(sl()),
    )
    ..registerLazySingleton<CommissionWalletDataSource>(
      () => SupabaseCommissionWalletDataSource(sl()),
    );

  // Repositories.
  sl
    ..registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl()))
    ..registerLazySingleton<CatalogRepository>(
      () => CatalogRepositoryImpl(sl()),
    )
    ..registerLazySingleton<NotificationRepository>(
      () => NotificationRepositoryImpl(sl()),
    )
    ..registerLazySingleton<OrderRepository>(() => OrderRepositoryImpl(sl()))
    ..registerLazySingleton<CommissionWalletRepository>(
      () => CommissionWalletRepositoryImpl(sl()),
    );

  // Use cases.
  sl
    ..registerLazySingleton(() => GetCurrentUser(sl()))
    ..registerLazySingleton(() => SignIn(sl()))
    ..registerLazySingleton(() => SignUp(sl()))
    ..registerLazySingleton(() => SignOut(sl()))
    ..registerLazySingleton(() => ResetPassword(sl()))
    ..registerLazySingleton(() => UpdatePassword(sl()))
    ..registerLazySingleton(() => GetCatalog(sl()))
    ..registerLazySingleton(() => SetRestaurantOpen(sl()))
    ..registerLazySingleton(() => SetMenuItemAvailability(sl()))
    ..registerLazySingleton(AddItemToCart.new)
    ..registerLazySingleton(ReplaceCart.new)
    ..registerLazySingleton(ChangeCartQuantity.new)
    ..registerLazySingleton(() => RegisterDevice(sl()))
    ..registerLazySingleton(() => DeactivateDevice(sl()))
    ..registerLazySingleton(() => GetOrders(sl()))
    ..registerLazySingleton(() => CreateOrder(sl()))
    ..registerLazySingleton(() => SubmitWalletPayment(sl()))
    ..registerLazySingleton(() => UpdateOrderStatus(sl()))
    ..registerLazySingleton(() => GetCommissionWallet(sl()))
    ..registerLazySingleton(() => RequestCommissionTopup(sl()))
    ..registerLazySingleton(
      () => GetAdminSnapshot(
        catalogRepository: sl(),
        orderRepository: sl(),
        walletRepository: sl(),
      ),
    );

  // Cubits.
  sl
    ..registerFactory(
      () => AuthCubit(
        getCurrentUser: sl(),
        signIn: sl(),
        signUp: sl(),
        signOut: sl(),
        resetPassword: sl(),
        updatePassword: sl(),
      ),
    )
    ..registerFactory(
      () => CatalogCubit(
        getCatalog: sl(),
        setRestaurantOpen: sl(),
        setMenuItemAvailability: sl(),
      ),
    )
    ..registerFactory(
      () => CartCubit(
        addItemToCart: sl(),
        replaceCart: sl(),
        changeCartQuantity: sl(),
      ),
    )
    ..registerFactory(
      () => OrdersCubit(
        getOrders: sl(),
        createOrder: sl(),
        submitWalletPayment: sl(),
        updateOrderStatus: sl(),
      ),
    )
    ..registerFactory(
      () => CommissionWalletCubit(
        getCommissionWallet: sl(),
        requestCommissionTopup: sl(),
      ),
    )
    ..registerFactory(
      () => NotificationCubit(registerDevice: sl(), deactivateDevice: sl()),
    )
    ..registerFactory(() => AdminCubit(sl()));
}
