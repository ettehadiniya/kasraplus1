import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/security_service.dart';
import 'screens/home_shell.dart';

/// قالب‌های ظاهری: 'navy' (سرمه‌ای کلاسیک) | 'emerald' (تیره زمردی) | 'pearl' (روشن مرواریدی)
final ValueNotifier<String> appThemeIdNotifier = ValueNotifier('navy');

Future<void> setAppThemeId(String themeId) async {
  appThemeIdNotifier.value = themeId;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('kasra_app_theme_id_v12', themeId);
}

ThemeData buildKasraTheme(String themeId) {
  if (themeId == 'pearl') {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF3F6FA),
      cardTheme: const CardThemeData(
        color: Color(0xEBFFFFFF),
        surfaceTintColor: Colors.transparent,
        elevation: 2,
      ),
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF1E3A8A),
        secondary: Color(0xFF881337),
        tertiary: Color(0xFFD97706),
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFF881337).withOpacity(0.15),
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFF0F172A),
        displayColor: const Color(0xFF0F172A),
      ),
    );
  }

  if (themeId == 'emerald') {
    final base = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF071715),
      cardTheme: const CardThemeData(
        color: Color(0xD90E2724),
        surfaceTintColor: Colors.transparent,
        elevation: 4,
      ),
      colorScheme: const ColorScheme.dark(
        primary: Color(0xFF10B981),
        secondary: Color(0xFF0F766E),
        tertiary: Color(0xFFF59E0B),
        surface: Color(0xFF0E2724),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF06201D),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF06201D),
        surfaceTintColor: Colors.transparent,
        indicatorColor: const Color(0xFF10B981).withOpacity(0.28),
      ),
    );
    return base.copyWith(
      textTheme: base.textTheme.apply(
        bodyColor: const Color(0xFFF1F5F9),
        displayColor: const Color(0xFFF1F5F9),
      ),
    );
  }

  // پیش‌فرض: سرمه‌ای کلاسیک (سرمه‌ای عمیق + زرشکی + طلایی)
  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: const Color(0xFF0B1120),
    cardTheme: const CardThemeData(
      color: Color(0xD9152136),
      surfaceTintColor: Colors.transparent,
      elevation: 4,
    ),
    colorScheme: const ColorScheme.dark(
      primary: Color(0xFF1E3A8A),
      secondary: Color(0xFF881337),
      tertiary: Color(0xFFF59E0B),
      surface: Color(0xFF152136),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Color(0xFF0F172A),
      foregroundColor: Colors.white,
      elevation: 0,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: const Color(0xFF0F172A),
      surfaceTintColor: Colors.transparent,
      indicatorColor: const Color(0xFF881337).withOpacity(0.35),
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: const Color(0xFFF8FAFC),
      displayColor: const Color(0xFFF8FAFC),
    ),
  );
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final savedTheme = prefs.getString('kasra_app_theme_id_v12') ?? 'navy';
  appThemeIdNotifier.value = savedTheme;
  final studentProfile = await SecurityService.getStudentProfile();
  runApp(KasraKonkurApp(initialProfile: studentProfile));
}

class KasraKonkurApp extends StatelessWidget {
  final Map<String, String> initialProfile;
  const KasraKonkurApp({super.key, required this.initialProfile});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appThemeIdNotifier,
      builder: (_, themeId, __) {
        return MaterialApp(
          title: 'KASRA PLUS | کسری پلاس',
          debugShowCheckedModeBanner: false,
          locale: const Locale('fa', 'IR'),
          supportedLocales: const [Locale('fa', 'IR')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: buildKasraTheme(themeId),
          home: HomeShell(studentInfo: initialProfile),
        );
      },
    );
  }
}
