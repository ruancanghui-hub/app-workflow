import 'package:flutter/material.dart';

import '../../../core/design/healing_layout.dart';
import '../../device/health_access_prompt.dart';
import '../../navigation/app_navigation.dart';

/// 休息报告 / 心率空态：说明为何需要 HealthKit，主按钮为中性「继续」。
Future<void> showSleepHealthConnectSheet(BuildContext context) async {
  final layout = HealingLayout.of(context);
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFF121A18),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(layout.radiusContent),
      ),
    ),
    builder: (ctx) {
      return Padding(
        padding: EdgeInsets.fromLTRB(
          layout.pagePad,
          layout.pt(20),
          layout.pagePad,
          layout.pt(28) + MediaQuery.paddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '关于休息数据',
              style: TextStyle(
                color: Colors.white,
                fontSize: layout.fontModuleTitle,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: layout.pt(10)),
            Text(
              '查看休息摘要与心率参考需要读取 Apple 健康中的休息时长、睡眠阶段与心率；'
              '数据仅在本机展示，仅供放松参考，非医疗用途。'
              '下一步将由系统询问权限，您可自主选择。'
              '若该功能无法使用，可在系统设置中开启健康访问。',
              style: TextStyle(
                color: const Color(0xB6D1DBED),
                fontSize: layout.fontAssist,
                height: 1.4,
              ),
            ),
            SizedBox(height: layout.moduleSpace),
            FilledButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await openAppleHealthConnect();
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB2F2BB),
                foregroundColor: const Color(0xFF102018),
                minimumSize: Size.fromHeight(layout.pt(48)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              child: Text(
                '继续',
                style: TextStyle(
                  fontSize: layout.fontButton,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(ctx).pop();
                await showHealthAccessSettingsPrompt();
              },
              child: Text(
                '打开设置',
                style: TextStyle(
                  color: const Color(0x99B2F2BB),
                  fontSize: layout.fontButton,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                '稍后再说',
                style: TextStyle(
                  color: const Color(0x66B2F2BB),
                  fontSize: layout.fontButton,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
