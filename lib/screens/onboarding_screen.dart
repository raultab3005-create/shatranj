import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  String? city;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    city ??= app.cities.first.id;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.emoji_events, size: 64, color: AppColors.green),
              const SizedBox(height: 12),
              const Text('Shatranj',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                'Play for your city. Rule the India board.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textDim),
              ),
              const SizedBox(height: 32),
              const Text('Your name',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.surface,
                  hintText: 'e.g. Rahul',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text('Your city',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              const Text('Every game you win pushes your city up the board.',
                  style: TextStyle(color: AppColors.textDim, fontSize: 12)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: city,
                    isExpanded: true,
                    dropdownColor: AppColors.surface2,
                    items: [
                      for (final r in app.cities)
                        DropdownMenuItem(
                          value: r.id,
                          child: Text('${r.flag}  ${r.name}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => city = v),
                  ),
                ),
              ),
              const SizedBox(height: 36),
              ElevatedButton(
                onPressed: () =>
                    app.completeOnboarding(_name.text, 'in', city!),
                child: const Text('Enter the Arena'),
              ),
              const SizedBox(height: 16),
              const Text(
                'No entry fees, no wagers — just points and pride. '
                'A social & esports platform, compliant with India’s 2025 '
                'online gaming law.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textDim, fontSize: 11),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
