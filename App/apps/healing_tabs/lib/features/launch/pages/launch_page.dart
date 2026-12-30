import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/injection/app_bindings.dart';
import '../../../app/routes/app_routes.dart';
import '../../../core/ads/ads_bootstrap.dart';
import '../../../core/ads/app_open_ad_manager.dart';
import '../../../core/compliance/privacy_consent.dart';
import '../../../core/storage/key_value_store.dart';
import '../../../core/widgets/cached_cover_image.dart';
import '../../island/island_shell.dart';

class LaunchPage extends StatefulWidget {
  const LaunchPage({super.key});

  @override
  State<LaunchPage> createState() => _LaunchPageState();
}

class _LaunchPageState extends State<LaunchPage> {
  var _navigated = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(IslandShell.warmStart(context));
    });
    unawaited(_boot());
  }

  Future<void> _boot() async {
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 1200));
    final store = Get.find<KeyValueStore>();
    final consented = await PrivacyConsent.hasConsented(store);
    await minSplash;
    if (!mounted || _navigated) return;

    if (!consented) {
      _navigated = true;
      Get.offAllNamed(AppRoutes.privacyConsent);
      return;
    }

    await AppBindings.wireFirebaseAdapters();
    await AdsBootstrap.ensureReady();
    if (!mounted || _navigated) return;

    Future<void> goHome() async {
      if (_navigated || !mounted) return;
      _navigated = true;
      if (Get.isRegistered<AppOpenAdManager>()) {
        AppOpenAdLifecycleReactor(Get.find<AppOpenAdManager>()).start();
      }
      Get.offAllNamed(AppRoutes.home);
    }

    final ads = Get.isRegistered<AppOpenAdManager>()
        ? Get.find<AppOpenAdManager>()
        : null;
    if (ads == null || !ads.isAdAvailable) {
      await goHome();
      return;
    }
    final showed = await ads.showAdIfAvailable(onComplete: goHome);
    if (!showed) await goHome();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Column(
            children: [
              const Expanded(
                flex: 82,
                child: SizedBox.expand(
                  child: CachedCoverImage(
                    asset:
                        'assets/images/launch/backgrounds/launch_moonlit_scene.png',
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                ),
              ),
              Expanded(
                flex: 18,
                child: ColoredBox(
                  color: Colors.white,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/launch/feature_art/brand_moon_emblem.png',
                                  width: 64,
                                  height: 58,
                                  fit: BoxFit.contain,
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  '云遥',
                                  style: TextStyle(
                                    color: Color(0xFF34343A),
                                    fontSize: 36,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 0,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '更好的睡眠  更轻的自己',
                              style: TextStyle(
                                color: Color(0xFF64646F),
                                fontSize: 14,
                                letterSpacing: 5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
