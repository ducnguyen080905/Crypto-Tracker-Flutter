import 'package:animated_splash_screen/animated_splash_screen.dart';
import 'package:crytoapp/constants/Themes.dart';
import 'package:crytoapp/models/LocalStorage.dart';
import 'package:crytoapp/pages/HomePage.dart';
import 'package:crytoapp/pages/Login.dart';
import 'package:crytoapp/providers/graph_provider.dart';
import 'package:crytoapp/providers/market_provider.dart';
import 'package:crytoapp/providers/portfolio_provider.dart';
import 'package:crytoapp/providers/theme_provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:page_transition/page_transition.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: const FirebaseOptions(
      apiKey: 'AIzaSyDdYeJsLcgbaba01ZWRznNdaYeG8YTEjEk',
      appId: '1:257673912945:android:066131e1b252838aa3f1d0',
      messagingSenderId: '257673912945',
      projectId: 'appcryto-4f00e',
    ),
  );
  final String currentTheme = await LocalStorage.getTheme() ?? 'dark';
  runApp(MyApp(theme: currentTheme));
}

class MyApp extends StatelessWidget {
  final String theme;

  const MyApp({super.key, required this.theme});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<MarketProvider>(create: (_) => MarketProvider()),
        ChangeNotifierProvider<GraphProvider>(create: (_) => GraphProvider()),
        ChangeNotifierProvider<PortfolioProvider>(
            create: (_) => PortfolioProvider()),
        ChangeNotifierProvider<ThemeProvider>(
            create: (_) => ThemeProvider(theme)),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Crypto Tracker',
            themeMode: themeProvider.themeMode,
            theme: lightTheme,
            darkTheme: darkTheme,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedSplashScreen(
      splash: Image.asset('assets/images/logo.png', fit: BoxFit.contain),
      backgroundColor: AppPalette.dark.background,
      nextScreen: FirebaseAuth.instance.currentUser != null
          ? const HomePage()
          : const LoginScreen(),
      splashIconSize: 120,
      duration: 700,
      splashTransition: SplashTransition.fadeTransition,
      pageTransitionType: PageTransitionType.fade,
      animationDuration: const Duration(milliseconds: 500),
    );
  }
}
