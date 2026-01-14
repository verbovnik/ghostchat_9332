import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';
import '../../theme/app_theme.dart';
import '../../widgets/matrix_rain_widget.dart';
import '../../widgets/scan_lines_widget.dart';
import '../../routes/app_routes.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _fadeController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();
    _initializeAnimation();
    _checkNickname();
  }

  void _initializeAnimation() {
    _fadeController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeController, curve: Curves.easeIn),
    );

    _fadeController.forward();
  }

  Future<void> _checkNickname() async {
    try {
      // Wait for splash animation
      await Future.delayed(const Duration(seconds: 2));

      if (!mounted) return;

      final prefs = await SharedPreferences.getInstance();
      final nickname = prefs.getString('nickname');

      if (!mounted) return;

      // Navigate based on nickname presence
      if (nickname == null || nickname.isEmpty) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.nicknameEntryScreen,
        );
      } else {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.chatRoomListScreen,
        );
      }
    } catch (e) {
      // If any error occurs, default to nickname entry
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(
          AppRoutes.nicknameEntryScreen,
        );
      }
    }
  }

  @override
  void dispose() {
    _fadeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.terminalBackground,
      body: Stack(
        children: [
          // Matrix rain background
          const MatrixRainWidget(),

          // Scan lines overlay
          const ScanLinesWidget(),

          // Logo and content
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Logo
                  Container(
                    width: 60.w,
                    height: 60.w,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppTheme.terminalGreen,
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.terminalGreen.withOpacity(0.5),
                          blurRadius: 20,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/images/logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),

                  SizedBox(height: 4.h),

                  // App name
                  Text(
                    'GHOSTCHAT',
                    style: AppTheme.terminalTextStyle.copyWith(
                      fontSize: 24.sp,
                      letterSpacing: 4,
                      fontWeight: FontWeight.bold,
                      shadows: [
                        Shadow(
                          color: AppTheme.terminalGreen,
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 1.h),

                  // Tagline
                  Text(
                    '[ ANONYMOUS • EPHEMERAL • SECURE ]',
                    style: AppTheme.terminalTextStyle.copyWith(
                      fontSize: 10.sp,
                      letterSpacing: 2,
                    ),
                  ),

                  SizedBox(height: 4.h),

                  // Loading indicator
                  SizedBox(
                    width: 30.w,
                    child: LinearProgressIndicator(
                      backgroundColor: AppTheme.terminalBackground,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        AppTheme.terminalGreen,
                      ),
                    ),
                  ),

                  SizedBox(height: 2.h),

                  // Loading text
                  Text(
                    'INITIALIZING SECURE CONNECTION...',
                    style: AppTheme.terminalTextStyle.copyWith(
                      fontSize: 9.sp,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
