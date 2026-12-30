// Local UI review only. Does not record consent, start ads or wire Firebase.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/app/injection/app_bindings.dart';
import 'package:healing_tabs/app/routes/app_pages.dart';
import 'package:healing_tabs/app/routes/app_routes.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/core/storage/shared_preferences_store.dart';
import 'package:healing_tabs/core/theme/app_tokens.dart';
import 'package:healing_tabs/l10n/app_localizations.dart';

Future<void> main() async {
  if (!kDebugMode) throw UnsupportedError('Debug preview only');
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SharedPreferencesKeyValueStore.create();
  AppBindings(keyValueStore: store, forceFakeOps: true).dependencies();
  Get.put<HealingAudioHandler>(
    await initHealingAudioService(),
    permanent: true,
  );
  runApp(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppTokens.light.colorAccent,
        ),
        extensions: const [AppTokens.light],
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      initialRoute: AppRoutes.home,
      getPages: AppPages.pages,
    ),
  );
}
