import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/diet_provider.dart';
import '../models/user_profile.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  int age = 25;
  String gender = 'Male';
  double height = 170;
  double weight = 70;
  String activity = 'moderate';
  String goal = 'Maintain';
  String region = 'global';
  String dietType = 'non-veg';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Onboarding')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: ListView(
            children: [
              TextFormField(
                initialValue: age.toString(),
                decoration: const InputDecoration(labelText: 'Age'),
                keyboardType: TextInputType.number,
                onSaved: (v) => age = int.tryParse(v ?? '25') ?? 25,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: gender,
                items: const ["Male", "Female", "Other"]
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => gender = v ?? gender),
                decoration: const InputDecoration(labelText: 'Gender'),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: height.toString(),
                decoration: const InputDecoration(labelText: 'Height (cm)'),
                keyboardType: TextInputType.number,
                onSaved: (v) => height = double.tryParse(v ?? '170') ?? 170,
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: weight.toString(),
                decoration: const InputDecoration(labelText: 'Weight (kg)'),
                keyboardType: TextInputType.number,
                onSaved: (v) => weight = double.tryParse(v ?? '70') ?? 70,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: activity,
                items: const [
                  "sedentary",
                  "light",
                  "moderate",
                  "active",
                  "very_active"
                ]
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => activity = v ?? activity),
                decoration: const InputDecoration(labelText: 'Activity Level'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: goal,
                items: const ["Lose", "Maintain", "Gain"]
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => goal = v ?? goal),
                decoration: const InputDecoration(labelText: 'Goal'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: region,
                items: const ["global", "south_asian", "western"]
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => region = v ?? region),
                decoration: const InputDecoration(labelText: 'Region'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: dietType,
                items: const ["non-veg", "veg"]
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) => setState(() => dietType = v ?? dietType),
                decoration: const InputDecoration(labelText: 'Diet Type'),
              ),
              const SizedBox(height: 16),
              FilledButton.tonal(
                onPressed: _save,
                child: const Text('Save & Generate Plan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    _formKey.currentState?.save();
    final profile = UserProfile(
      age: age,
      gender: gender,
      heightCm: height,
      weightKg: weight,
      activityLevel: activity,
      goal: goal,
      region: region,
      dietType: dietType,
    );

    final notifier = ref.read(dietProvider.notifier);

    try {
      await notifier.saveProfile(profile);
      await notifier.generatePlan();

      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to generate meal plan: $e')),
      );
    }
  }
}
