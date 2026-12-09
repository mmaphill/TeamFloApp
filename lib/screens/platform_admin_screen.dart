import 'package:flutter/material.dart';
import '../models/new_gym_request.dart';

class PlatformAdminScreen extends StatefulWidget {
  const PlatformAdminScreen({super.key});

  @override
  State<PlatformAdminScreen> createState() => _PlatformAdminScreenState();
}

class _PlatformAdminScreenState extends State<PlatformAdminScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _gymIdController = TextEditingController();
  final TextEditingController _ownerEmailController = TextEditingController();
  final TextEditingController _colorController = TextEditingController();
  final TextEditingController _instagramController = TextEditingController();

  static const List<String> _plansList = ['community', 'academy', 'branded'];
  String? _gymPlan;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _gymIdController.dispose();
    _ownerEmailController.dispose();
    _colorController.dispose();
    _instagramController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final bool isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final String? plan = _gymPlan;
    if (plan == null) return;

    setState(() => _isSubmitting = true);

    final request = NewGymRequest(
      gymId: _gymIdController.text.trim(),
      name: _nameController.text.trim(),
      plan: plan,
      ownerEmail: _ownerEmailController.text.trim(),
      primaryColor: _colorController.text,
      instagramHandle: _instagramController.text,
    );

    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Ready to create: ${request.name} (${request.gymId})'),
      ),
    );

    setState(() => _isSubmitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Platform Admin')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Set up a new gym',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Gym Name',
                  hintText: 'Team Flo BJJ',
                ),
                textCapitalization: TextCapitalization.words,
                validator: NewGymRequest.validateName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gymIdController,
                decoration: const InputDecoration(
                  labelText: 'Gym Id',
                  hintText: 'team-flo-bjj',
                  helperText:
                      'Lowercase, numbers, hyphens. Can not change later.',
                ),
                validator: NewGymRequest.validateGymId,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _gymPlan,
                decoration: const InputDecoration(labelText: 'Plan'),
                validator: (value) => value == null ? 'Choose a plan' : null,
                onChanged: (value) {
                  setState(() {
                    _gymPlan = value;
                  });
                },
                items: _plansList.map((String val) {
                  return DropdownMenuItem<String>(
                    value: val,
                    child: Text(
                      val,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextFormField(
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                controller: _ownerEmailController,
                decoration: const InputDecoration(
                  labelText: 'Owner Email',
                ),
                validator: NewGymRequest.validateEmail,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _colorController,
                decoration: const InputDecoration(
                  labelText: 'Brand Color (optional)',
                  hintText: '#1E88E5',
                ),
                validator: NewGymRequest.validateHexColor,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _instagramController,
                decoration: const InputDecoration(
                  labelText: 'Instagram Handle (optional)',
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Create Gym'),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
