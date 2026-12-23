import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import '../core/ui.dart';

const device = MethodChannel('quickpocket/android');
bool get androidDevice =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<bool> allowAlerts(BuildContext context) async {
  if (!androidDevice) return false;
  try {
    if (await device.invokeMethod<bool>('allowed') == true) return true;
    if (!context.mounted) return false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Android notifications', 'إشعارات أندرويد')),
        content: Text(
          t(
            'Allow expense confirmations, budget warnings and a weekly total on this device?',
            'هل تسمح بتأكيد المصروفات وتحذيرات الميزانية والملخص الأسبوعي على هذا الجهاز؟',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('Later', 'لاحقاً')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('Continue', 'متابعة')),
          ),
        ],
      ),
    );
    if (ok != true) return false;
    return await device.invokeMethod<bool>('permit') == true;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

Future<void> alertCall(String method, [Map<String, Object>? data]) async {
  if (!androidDevice) return;
  try {
    await device.invokeMethod<void>(method, data);
  } on PlatformException {
    // A notification failure must never retry an expense write.
  } on MissingPluginException {
    return;
  }
}

Future<bool> systemAllowed() async {
  if (!androidDevice) return false;
  try {
    return await device.invokeMethod<bool>('allowed') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}
