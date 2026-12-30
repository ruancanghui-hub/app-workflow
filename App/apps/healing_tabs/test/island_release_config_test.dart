import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS 原生启动图复用云遥首屏月色图，覆盖上部 82% 区域', () async {
    final native = File(
      'ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png',
    );
    final flutter = File(
      'assets/images/launch/backgrounds/launch_moonlit_scene.png',
    );
    final bytes = await native.readAsBytes();
    expect(bytes.length, greaterThan(1024));
    expect(bytes, orderedEquals(await flutter.readAsBytes()));
    final launch = await File(
      'ios/Runner/Base.lproj/LaunchScreen.storyboard',
    ).readAsString();
    expect(launch, contains('contentMode="scaleAspectFill"'));
    expect(launch, contains('multiplier="0.82"'));
  });

  test('商店导出保留目标版本与构建号，支持音频后台运行', () async {
    final options = await File(
      'ios/ExportOptions.automatic.plist',
    ).readAsString();
    final info = await File('ios/Runner/Info.plist').readAsString();
    expect(
      options,
      matches(
        RegExp(r'<key>manageAppVersionAndBuildNumber</key>\s*<false\s*/>'),
      ),
    );
    expect(options, contains('<string>app-store-connect</string>'));
    expect(info, contains(r'$(FLUTTER_BUILD_NAME)'));
    expect(info, contains(r'$(FLUTTER_BUILD_NUMBER)'));
    expect(
      info,
      matches(
        RegExp(
          r'<key>UIBackgroundModes</key>\s*<array>[^<]*(?:<string>[^<]+</string>\s*)*<string>audio</string>',
        ),
      ),
    );
  });
}
