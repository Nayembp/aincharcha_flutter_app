import 'package:flutter/foundation.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DeviceService {
  static const String _deviceUuidKey = 'aincharcha_device_uuid';
  static const String _deviceModelKey = 'aincharcha_device_model';

  static String? _cachedUuid;
  static String? _cachedModel;

  static Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _cachedUuid = prefs.getString(_deviceUuidKey);
    _cachedModel = prefs.getString(_deviceModelKey);

    if (_cachedUuid == null) {
      String generatedUuid = 'web-${DateTime.now().millisecondsSinceEpoch}';
      String modelName = 'Web Browser';

      try {
        if (!kIsWeb) {
          final deviceInfo = DeviceInfoPlugin();
          if (defaultTargetPlatform == TargetPlatform.android) {
            final androidInfo = await deviceInfo.androidInfo;
            generatedUuid = '${androidInfo.id}-${androidInfo.device}';
            modelName = '${androidInfo.brand} ${androidInfo.model}';
          } else if (defaultTargetPlatform == TargetPlatform.iOS) {
            final iosInfo = await deviceInfo.iosInfo;
            generatedUuid = iosInfo.identifierForVendor ?? 'ios-${DateTime.now().millisecondsSinceEpoch}';
            modelName = '${iosInfo.name} ${iosInfo.model}';
          } else if (defaultTargetPlatform == TargetPlatform.windows) {
            final winInfo = await deviceInfo.windowsInfo;
            generatedUuid = winInfo.deviceId;
            modelName = 'Windows PC (${winInfo.computerName})';
          }
        }
      } catch (e) {
        generatedUuid = 'device-${DateTime.now().millisecondsSinceEpoch}';
        modelName = 'Standard Device';
      }

      _cachedUuid = generatedUuid;
      _cachedModel = modelName;
      await prefs.setString(_deviceUuidKey, generatedUuid);
      await prefs.setString(_deviceModelKey, modelName);
    }
  }

  static String get deviceUuid => _cachedUuid ?? 'default-device-uuid';
  static String get deviceModel => _cachedModel ?? 'Android Device';
  static Future<String> getDeviceModel() async => deviceModel;
}