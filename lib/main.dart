import 'package:flutter/material.dart';
import 'package:flutter_scheduling/screen/home_page.dart';
import 'package:flutter_scheduling/services/notification_service.dart';
import 'package:flutter_scheduling/services/background_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize notification service
  await NotificationService().initialize();

  // Initialize WorkManager
  await BackgroundService.initialize();

  runApp(const MainApp());
}

class MainApp extends StatelessWidget {
  const MainApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: HomePage());
  }
}
