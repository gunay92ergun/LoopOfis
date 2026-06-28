import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:provider/provider.dart';
import '../providers/app_state.dart';
import '../screens/chat_detail_screen.dart';
import '../models/models.dart';

class NotificationService {
  static const String _appId = '1ae7e96e-ff5c-421b-b246-63d41ef20bca';
  static const String _restApiKey = 'os_v2_app_dlt6s3x7lrbbxmsgmpkb54qlzi43asq62adeusefcfnsz4wn2itlxmgf457i54ndklgzwwyurmlriil3nf7xu3bfrxcawlww5ggvx7y';

  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  static Map<String, dynamic>? pendingNotificationData;

  static void setupNotificationClickListener() {
    OneSignal.Notifications.addClickListener((event) {
      print('OneSignal Notification Clicked: ${event.notification.jsonRepresentation()}');
      final data = event.notification.additionalData;
      if (data != null) {
        final context = navigatorKey.currentContext;
        if (context != null) {
          _handleDataNavigation(context, data);
        } else {
          pendingNotificationData = data;
        }
      }
    });
  }

  static void checkPendingNotification(BuildContext context) {
    if (pendingNotificationData != null) {
      final data = pendingNotificationData!;
      pendingNotificationData = null;
      // Delay navigation slightly to allow Navigator to stabilize
      Future.delayed(const Duration(milliseconds: 500), () {
        final currentContext = navigatorKey.currentContext;
        if (currentContext != null) {
          _handleDataNavigation(currentContext, data);
        }
      });
    }
  }

  static void _handleDataNavigation(BuildContext context, Map<String, dynamic> data) {
    final appState = Provider.of<AppState>(context, listen: false);
    final projectId = data['projectId'] as String?;
    final receiverId = data['receiverId'] as String?;
    final senderId = data['senderId'] as String?;

    if (projectId != null) {
      final proj = appState.projects.firstWhere(
        (p) => p.id == projectId,
        orElse: () => Project(id: projectId, name: 'Proje', companyId: appState.currentCompany?.id ?? '', status: 'active', createdAt: DateTime.now())
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatDetailScreen(projectId: projectId, projectTitle: "#${proj.name}"),
        ),
      );
    } else if (receiverId != null && senderId != null) {
      final senderProfile = appState.employees.firstWhere(
        (e) => e.id == senderId,
        orElse: () => Profile(id: senderId, name: 'Çalışan', surname: '', phone: '', role: 'employee', joinedDate: DateTime.now())
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ChatDetailScreen(
            projectId: null,
            receiverId: senderId,
            projectTitle: senderProfile.fullname,
          ),
        ),
      );
    } else {
      appState.setGeneralChatActive(true);
      appState.switchTab(1);
    }
  }

  static void login(String userId) {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      OneSignal.login(userId);
    }
  }

  static void logout() {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
      OneSignal.logout();
    }
  }

  static Future<void> sendPushNotification({
    required List<String> targetUserIds,
    required String title,
    required String body,
    Map<String, dynamic>? data,
  }) async {
    if (targetUserIds.isEmpty) return;
    try {
      final response = await http.post(
        Uri.parse('https://api.onesignal.com/notifications'),
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Authorization': 'Key $_restApiKey',
        },
        body: jsonEncode({
          'app_id': _appId,
          'contents': {'tr': body, 'en': body},
          'headings': {'tr': title, 'en': title},
          'include_aliases': {
            'external_id': targetUserIds
          },
          'target_channel': 'push',
          'sound': 'ping.wav',
          'android_sound': 'ping',
          'android_channel_id': '04d98310-9ac4-4a78-a1ec-28274f706f0a',
          if (data != null) 'data': data,
        }),
      );
      print('OneSignal push response: ${response.statusCode} - ${response.body}');
    } catch (e) {
      print('Error sending OneSignal push: $e');
    }
  }
}
