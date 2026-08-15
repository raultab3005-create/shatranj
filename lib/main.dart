import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'state/app_state.dart';
import 'services/sound_service.dart';
import 'theme.dart';
import 'screens/onboarding_screen.dart';
import 'screens/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState();
  await state.load();
  // Preload sounds (best-effort) and honour the saved preference.
  SoundService.instance.enabled = state.soundEnabled;
  SoundService.instance.init();
  runApp(ChessArenaApp(state: state));
}

class ChessArenaApp extends StatelessWidget {
  final AppState state;
  const ChessArenaApp({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(
        title: 'Shatranj',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Consumer<AppState>(
          builder: (_, app, __) =>
              app.onboarded ? const HomeScreen() : const OnboardingScreen(),
        ),
      ),
    );
  }
}
