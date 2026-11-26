import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import '../home/home_screen.dart';

class NotileSplashScreen extends StatefulWidget {
  const NotileSplashScreen({super.key});

  @override
  State<NotileSplashScreen> createState() => _NotileSplashScreenState();
}

class _NotileSplashScreenState extends State<NotileSplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController;
  late final AnimationController _pulseController;

  late final Animation<double> _logoScale;
  late final Animation<double> _logoOpacity;
  late final Animation<double> _contentOpacity;
  late final Animation<Offset> _contentSlide;

  @override
  void initState() {
    super.initState();

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1750),
    );

    _logoScale = Tween<double>(begin: 0.65, end: 1).animate(
      CurvedAnimation(parent: _introController, curve: Curves.elasticOut),
    );

    _logoOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0, 0.65, curve: Curves.easeOut),
    );

    _contentOpacity = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.18, 0.85, curve: Curves.easeOut),
    );

    _contentSlide =
        Tween<Offset>(begin: const Offset(0, 0.18), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _introController,
            curve: const Interval(0.15, 0.95, curve: Curves.easeOutCubic),
          ),
        );

    _introController.forward();
    _pulseController.repeat();

    Future.delayed(const Duration(milliseconds: 2300), _openHome);
  }

  void _openHome() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement<void, void>(
      PageRouteBuilder<void>(
        pageBuilder: (context, animation, secondaryAnimation) {
          return const HomeScreen();
        },
        transitionDuration: const Duration(milliseconds: 420),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _introController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  Widget _buildAnimatedLogo() {
    return SizedBox.square(
      dimension: 190,
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedBuilder(
            animation: _pulseController,
            builder: (context, child) {
              final progress = _pulseController.value;

              return Transform.scale(
                scale: 0.72 + (progress * 0.88),
                child: Opacity(opacity: (1 - progress) * 0.48, child: child),
              );
            },
            child: Container(
              width: 126,
              height: 126,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),

          ScaleTransition(
            scale: _logoScale,
            child: FadeTransition(
              opacity: _logoOpacity,
              child: Container(
                width: 108,
                height: 108,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(29),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.32),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 25,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                  size: 55,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBrandText() {
    return FadeTransition(
      opacity: _contentOpacity,
      child: SlideTransition(
        position: _contentSlide,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'NOTILE CASH',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.7,
              ),
            ),
            const SizedBox(height: 9),
            Container(
              width: 42,
              height: 3,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(5),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'CONTROLE FINANCEIRO',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.82),
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 2.1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return FadeTransition(
      opacity: _contentOpacity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 34,
            child: LinearProgressIndicator(
              minHeight: 2,
              backgroundColor: Colors.white.withValues(alpha: 0.18),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 17),
          Text(
            'SUSTAIN SOLUTION TECHNOLOGY',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.65),
              fontSize: 8,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.primary,
              Color.lerp(AppColors.primary, Colors.black, 0.20)!,
            ],
          ),
        ),
        child: SafeArea(
          child: Stack(
            children: [
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildAnimatedLogo(),
                    const SizedBox(height: 22),
                    _buildBrandText(),
                  ],
                ),
              ),
              Positioned(left: 0, right: 0, bottom: 23, child: _buildFooter()),
            ],
          ),
        ),
      ),
    );
  }
}
