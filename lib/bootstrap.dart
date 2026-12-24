import 'package:flutter/widgets.dart';

import 'app/app_role.dart';
import 'app/endna_app.dart';
import 'core/di/injection_container.dart';
import 'core/services/notification_service.dart';
import 'core/services/supabase_service.dart';

Future<void> bootstrap(AppRole role) async {
  WidgetsFlutterBinding.ensureInitialized();

  await SupabaseService.initialize();
  await configureDependencies();
  await NotificationService.instance.initialize(role);

  runApp(EndnaApp(role: role));
}
