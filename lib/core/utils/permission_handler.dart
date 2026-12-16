import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:app_settings/app_settings.dart';
import 'package:device_info_plus/device_info_plus.dart';

/// Centralized permission handler for consistent permission requests
class PermissionHandler {
  /// Request camera permission
  static Future<bool> requestCameraPermission(BuildContext context) async {
    final status = await Permission.camera.request();
    
    if (!context.mounted) return false;
    
    if (status.isGranted) {
      return true;
    }
    
    if (status.isPermanentlyDenied) {
      _showPermissionDialog(
        context,
        '需要相机权限',
        '相机权限已被永久拒绝，请在系统设置中开启。',
        () => AppSettings.openAppSettings(),
      );
      return false;
    }
    
    if (status.isDenied) {
      _showPermissionDialog(
        context,
        '需要相机权限',
        '需要相机权限才能拍摄文档，请授予该权限。',
        () => requestCameraPermission(context),
      );
      return false;
    }
    
    return false;
  }

  /// Request storage permissions (handles both old and new Android versions)
  static Future<bool> requestStoragePermission(BuildContext context) async {
    // For Android 13+, we need READ_MEDIA_IMAGES
    // For Android 12 and below, we need READ_EXTERNAL_STORAGE and WRITE_EXTERNAL_STORAGE
    if (await _isAndroid13OrHigher()) {
      final status = await Permission.photos.request();
      
      if (!context.mounted) return false;
      
      if (status.isGranted) {
        return true;
      }
      
      if (status.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          '需要存储权限',
          '存储权限已被永久拒绝，请在系统设置中开启。',
          () => AppSettings.openAppSettings(),
        );
        return false;
      }
      
      if (status.isDenied) {
        _showPermissionDialog(
          context,
          '需要存储权限',
          '需要存储权限才能读取和保存文档，请授予该权限。',
          () => requestStoragePermission(context),
        );
        return false;
      }
    } else {
      // For Android 12 and below
      final storageStatus = await Permission.storage.request();
      
      if (!context.mounted) return false;
      
      if (storageStatus.isGranted) {
        return true;
      }
      
      if (storageStatus.isPermanentlyDenied) {
        _showPermissionDialog(
          context,
          '需要存储权限',
          '存储权限已被永久拒绝，请在系统设置中开启。',
          () => AppSettings.openAppSettings(),
        );
        return false;
      }
      
      if (storageStatus.isDenied) {
        _showPermissionDialog(
          context,
          '需要存储权限',
          '需要存储权限才能读取和保存文档，请授予该权限。',
          () => requestStoragePermission(context),
        );
        return false;
      }
    }
    
    return false;
  }

  /// Request multiple permissions at once
  static Future<Map<Permission, PermissionStatus>> requestMultiplePermissions(
    BuildContext context,
    List<Permission> permissions,
  ) async {
    final statuses = await permissions.request();
    
    if (!context.mounted) return statuses;
    
    // Check if any permissions are permanently denied
    final permanentlyDenied = statuses.entries
        .where((entry) => entry.value.isPermanentlyDenied)
        .map((entry) => entry.key)
        .toList();
    
    if (permanentlyDenied.isNotEmpty) {
      _showPermissionDialog(
        context,
        '需要权限',
        '部分权限已被永久拒绝，请在系统设置中开启。',
        () => AppSettings.openAppSettings(),
      );
    }
    
    return statuses;
  }

  /// Check if a specific permission is granted
  static Future<bool> isPermissionGranted(Permission permission) async {
    final status = await permission.status;
    return status.isGranted;
  }

  /// Check if running on Android 13 or higher
  static Future<bool> _isAndroid13OrHigher() async {
    if (!Platform.isAndroid) return false;
    
    try {
      final deviceInfo = DeviceInfoPlugin();
      final androidInfo = await deviceInfo.androidInfo;
      // Android 13 is API level 33
      return androidInfo.version.sdkInt >= 33;
    } catch (e) {
      debugPrint('检测 Android 版本出错：$e');
      // Fallback to conservative behavior - assume Android 13+ if unsure
      return true;
    }
  }

  /// Show permission dialog
  static void _showPermissionDialog(
    BuildContext context,
    String title,
    String message,
    VoidCallback onAction,
  ) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onAction();
            },
            child: const Text('设置'),
          ),
        ],
      ),
    );
  }

  /// Check and request all required permissions
  static Future<bool> checkAndRequestAllPermissions(BuildContext context) async {
    final cameraGranted = await requestCameraPermission(context);
    if (!context.mounted) return false;
    final storageGranted = await requestStoragePermission(context);
    
    return cameraGranted && storageGranted;
  }
}