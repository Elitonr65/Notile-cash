import 'dart:async';

import 'package:flutter/material.dart';

import 'screens/home/home_screen.dart';
import 'screens/splash/notile_splash_screen.dart';
import 'services/goal_notification_service.dart';
import 'theme/app_theme.dart';

class NotileCashApp extends StatefulWidget {
  final bool showSplash;
  final bool enableGoalAlerts;

  const NotileCashApp({
    super.key,
    this.showSplash = true,
    this.enableGoalAlerts = true,
  });

  @override
  State<NotileCashApp> createState() => _NotileCashAppState();
}

class _NotileCashAppState extends State<NotileCashApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    if (widget.enableGoalAlerts) {
      _initializeGoalAlerts();
    }
  }

  Future<void> _initializeGoalAlerts() async {
    try {
      await GoalNotificationService.instance.initialize();
      await GoalNotificationService.instance.checkGoalsAndNotify();
    } catch (error) {
      debugPrint('NOTILE CASH | Inicialização dos alertas: $error');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && widget.enableGoalAlerts) {
      unawaited(GoalNotificationService.instance.checkGoalsAndNotify());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NOTILE CASH',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: widget.showSplash ? const NotileSplashScreen() : const HomeScreen(),
    );
  }
}
