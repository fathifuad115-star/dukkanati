import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'application/app_controller.dart';
import 'core/config.dart';
import 'data/local_store.dart';
import 'data/remote_gateway.dart';
import 'data/repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // NOTE: `publishableKey` follows the legacy app's call; verified only by CI.
  await Supabase.initialize(
    url: Config.supabaseUrl,
    publishableKey: Config.supabasePublishableKey,
  );
  final client = Supabase.instance.client;
  final gateway = SupabaseGateway(client);
  final repo = LedgerRepository(LocalStore(), gateway);
  final controller = AppController(
    client: client,
    repo: repo,
    gateway: gateway,
  );
  await controller.init();
  runApp(DukkanatiApp(controller: controller));
}
