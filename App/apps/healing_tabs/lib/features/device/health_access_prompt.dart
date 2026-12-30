import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

/// 休息相关功能依赖 HealthKit 读权限时，提示用户并可跳转系统设置。
Future<void> showHealthAccessSettingsPrompt() async {
  final context = Get.context;
  if (context == null) {
    await openAppSettings();
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: const Color(0xFF121A18),
      title: const Text('需要 Apple 健康权限', style: TextStyle(color: Colors.white)),
      content: const Text(
        '休息摘要与心率参考需要读取 Apple 健康中的数据，否则无法展示。'
        '若您之前未允许，请在系统设置中开启云遥的健康访问权限。',
        style: TextStyle(color: Color(0xB6D1DBED), height: 1.4),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () async {
            Navigator.of(ctx).pop();
            await openAppSettings();
          },
          child: const Text('打开设置'),
        ),
      ],
    ),
  );
}

Future<void> openSystemSettingsForHealth() => openAppSettings();
