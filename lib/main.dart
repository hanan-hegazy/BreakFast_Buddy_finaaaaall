import 'package:breakfast_buddy/Admin_pages/admin_main_screen.dart';
import 'package:breakfast_buddy/Shared/onboarding_screen.dart';
import 'package:breakfast_buddy/Shared/splash_screen.dart';
import 'package:breakfast_buddy/User_pages/customer_main_screen.dart';
import 'package:breakfast_buddy/core/constants/app_colors.dart';
import 'package:breakfast_buddy/features/auth/services/user_service.dart';
import 'package:breakfast_buddy/core/services/firebase_emulator.dart';
import 'package:breakfast_buddy/core/services/push_notification_service.dart';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'package:breakfast_buddy/providers/cart_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: FirebaseEmulator.options);

  FirebaseEmulator.connect();

  if (!FirebaseEmulator.enabled) {
    try {
      await PushNotificationService.initialize();
    } catch (error) {
      debugPrint('Push notifications unavailable: $error');
    }
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (context) => CartProvider())],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          scaffoldBackgroundColor: AppColors.background,
          colorScheme: ColorScheme.fromSeed(
            seedColor: AppColors.orange,
            surface: AppColors.background,
          ),
          textTheme: GoogleFonts.plusJakartaSansTextTheme(),
          appBarTheme: const AppBarTheme(
            backgroundColor: AppColors.background,
            foregroundColor: AppColors.primaryBrown,
            elevation: 0,
          ),
        ),
        home: FutureBuilder(
          future: Future.delayed(const Duration(seconds: 3)),
          builder: (context, delaySnapshot) {
            if (delaySnapshot.connectionState != ConnectionState.done) {
              return const SplashScreen();
            }

            return StreamBuilder<User?>(
              stream: FirebaseAuth.instance.authStateChanges(),
              builder: (context, authSnapshot) {
                if (authSnapshot.connectionState == ConnectionState.waiting) {
                  return const SplashScreen();
                }

                final user = authSnapshot.data;

                if (user == null) {
                  return const OnboardingScreen();
                }

                return FutureBuilder(
                  future: UserService().getUserProfile(user.uid),
                  builder: (context, profileSnapshot) {
                    if (profileSnapshot.connectionState ==
                        ConnectionState.waiting) {
                      return const SplashScreen();
                    }

                    final role =
                        profileSnapshot.data?.data()?['role'] ?? 'customer';

                    if (role == 'admin') {
                      return const AdminMainScreen();
                    }

                    return const CustomerMainScreen();
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
