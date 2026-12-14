import 'package:flutter/material.dart';
import 'core/audio/latency_calibration.dart';
import 'core/instruments/learning_direction.dart';
import 'core/score/practice_history_manager.dart';
import 'ui/home_screen.dart';
import 'core/score/practice_bookmark.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    PracticeHistoryManager().initialize(),
    PracticeBookmark.initialize(),
    LatencySettings.instance.initialize(),
    LearningDirection.restore(),
  ]);
  runApp(const CelloPracticeApp());
}

class CelloPracticeApp extends StatelessWidget {
  const CelloPracticeApp({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF173F37);
    const paper = Color(0xFFF7F7F2);
    const mint = Color(0xFFDAEEE3);
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
    );
    final scheme = ColorScheme.fromSeed(
      seedColor: ink,
      primary: ink,
      secondary: const Color(0xff99552a),
      secondaryContainer: mint,
      surface: paper,
      onSurface: ink,
      surfaceContainerLow: Colors.white,
    );
    return MaterialApp(
      title: 'MusicTrainer 练琴房',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: scheme,
        scaffoldBackgroundColor: paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          foregroundColor: ink,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: ink,
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: shape,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          height: 70,
          backgroundColor: Colors.white,
          indicatorColor: mint,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 52),
            shape: shape,
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            shape: shape,
          ),
        ),
      ),
      home: const HomeScreen(),
    );
  }
}
