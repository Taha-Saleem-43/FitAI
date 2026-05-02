import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fitai/features/auth/models/user.dart';
import 'package:fitai/features/auth/providers/auth_provider.dart';

class ProfileSetupScreen extends ConsumerStatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  ConsumerState<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends ConsumerState<ProfileSetupScreen> {
  int _currentStep = 0;
  final _fullNameController = TextEditingController();
  final _ageController = TextEditingController();
  String? _gender;
  final _weightController = TextEditingController();
  final _heightController = TextEditingController();
  String? _goal;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void dispose() {
    _fullNameController.dispose();
    _ageController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    super.dispose();
  }

  void _onStepContinue() async {
    if (_currentStep < 2) {
      setState(() => _currentStep += 1);
      return;
    }

    final email = ref.read(authProvider)?.email;
    final uid = ref.read(authProvider)?.uid;
    if (email == null || uid == null) {
      setState(() => _errorMessage = 'Unable to find authenticated user.');
      return;
    }

    final age = int.tryParse(_ageController.text.trim());
    final weight = double.tryParse(_weightController.text.trim());
    final height = double.tryParse(_heightController.text.trim());

    if (_fullNameController.text.trim().isEmpty || age == null || _gender == null || weight == null || height == null || _goal == null) {
      setState(() => _errorMessage = 'Please complete all fields.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final user = AppUser(
      uid: uid,
      email: email,
      fullName: _fullNameController.text.trim(),
      age: age,
      gender: _gender,
      weight: weight,
      height: height,
      goal: _goal,
    );

    final error = await ref.read(authProvider.notifier).saveProfile(user);
    setState(() => _isSaving = false);

    if (error == null) {
      if (!mounted) return;
      context.go('/');
    } else {
      setState(() => _errorMessage = error);
    }
  }

  void _onStepCancel() {
    if (_currentStep > 0) {
      setState(() => _currentStep -= 1);
    }
  }

  List<Step> get _steps => [
        Step(
          title: const Text('Personal'),
          content: Column(
            children: [
              TextFormField(
                controller: _fullNameController,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _ageController,
                decoration: const InputDecoration(labelText: 'Age'),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _gender,
                decoration: const InputDecoration(labelText: 'Gender'),
                items: const [
                  DropdownMenuItem(value: 'Male', child: Text('Male')),
                  DropdownMenuItem(value: 'Female', child: Text('Female')),
                  DropdownMenuItem(value: 'Other', child: Text('Other')),
                ],
                onChanged: (value) => setState(() => _gender = value),
              ),
            ],
          ),
          isActive: _currentStep >= 0,
          state: _currentStep > 0 ? StepState.complete : StepState.indexed,
        ),
        Step(
          title: const Text('Body'),
          content: Column(
            children: [
              TextFormField(
                controller: _weightController,
                decoration: const InputDecoration(labelText: 'Weight (kg)'),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _heightController,
                decoration: const InputDecoration(labelText: 'Height (cm)'),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
              ),
            ],
          ),
          isActive: _currentStep >= 1,
          state: _currentStep > 1 ? StepState.complete : StepState.indexed,
        ),
        Step(
          title: const Text('Goal'),
          content: Column(
            children: [
              DropdownButtonFormField<String>(
                initialValue: _goal,
                decoration: const InputDecoration(labelText: 'Fitness goal'),
                items: const [
                  DropdownMenuItem(value: 'Lose weight', child: Text('Lose weight')),
                  DropdownMenuItem(value: 'Build muscle', child: Text('Build muscle')),
                  DropdownMenuItem(value: 'Improve mobility', child: Text('Improve mobility')),
                  DropdownMenuItem(value: 'Increase endurance', child: Text('Increase endurance')),
                ],
                onChanged: (value) => setState(() => _goal = value),
              ),
            ],
          ),
          isActive: _currentStep >= 2,
          state: _currentStep == 2 ? StepState.indexed : StepState.disabled,
        ),
      ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Complete Profile')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Expanded(
              child: Stepper(
                currentStep: _currentStep,
                onStepContinue: _onStepContinue,
                onStepCancel: _onStepCancel,
                controlsBuilder: (context, details) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: _isSaving
                                ? const Center(child: CircularProgressIndicator())
                                : ElevatedButton(
                                    onPressed: details.onStepContinue,
                                    child: Text(_currentStep < 2 ? 'Continue' : 'Finish'),
                                  ),
                          ),
                          if (_currentStep > 0) ...[
                            const SizedBox(width: 12),
                            TextButton(
                              onPressed: details.onStepCancel,
                              child: const Text('Back'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  );
                },
                steps: _steps,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
