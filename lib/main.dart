import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'gulf_themes.dart';
import 'storage_vault.dart';
import 'home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  final settings = AppSettingsController();
  await settings.loadSettings();
  final vault = StorageVaultController();
  await vault.initializeVault();
  runApp(
    RuknLuxuryApp(
      settings: settings,
      vault: vault,
    ),
  );
}

class RuknLuxuryApp extends StatelessWidget {
  final AppSettingsController settings;
  final StorageVaultController vault;

  const RuknLuxuryApp({
    super.key,
    required this.settings,
    required this.vault,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([settings, vault]),
      builder: (context, _) {
        final bool isDark = settings.isDarkMode;
        final Color primary = settings.primaryColor;
        final Color scaffoldBg = settings.bgColor;
        final String fontFamily = settings.fontFamily;

        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            systemNavigationBarColor: scaffoldBg,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
        );

        return MaterialApp(
          title: 'رُكن',
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar', 'SA'),
          supportedLocales: const [
            Locale('ar', 'SA'),
            Locale('ar'),
            Locale('en', 'US'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          theme: ThemeData(
            useMaterial3: true,
            brightness: isDark ? Brightness.dark : Brightness.light,
            scaffoldBackgroundColor: scaffoldBg,
            primaryColor: primary,
            fontFamily: fontFamily,
            colorScheme: ColorScheme.fromSeed(
              seedColor: primary,
              brightness: isDark ? Brightness.dark : Brightness.light,
              primary: primary,
            ),
            elevatedButtonTheme: ElevatedButtonThemeData(
              style: ElevatedButton.styleFrom(
                side: isDark
                    ? BorderSide(color: settings.accentColor.withOpacity(0.45), width: 1.0)
                    : BorderSide.none,
              ),
            ),
          ),
          builder: (context, child) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(settings.uiTextScale),
                ),
                child: child ?? const SizedBox.shrink(),
              ),
            );
          },
          home: HomeScreen(
            settings: settings,
            vault: vault,
          ),
        );
      },
    );
  }
}
