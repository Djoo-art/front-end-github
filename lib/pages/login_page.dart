import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/language_provider.dart';
import '../theme/app_theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage>
    with SingleTickerProviderStateMixin {
  bool isSignUp = false;
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _institutionController = TextEditingController();
  final _researchAreaController = TextEditingController();
  late AnimationController _waveController;

  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _waveController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _waveController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _institutionController.dispose();
    _researchAreaController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    String? error;

    if (isSignUp) {
      error = await auth.signUp(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
        institution: _institutionController.text.trim(),
        researchArea: _researchAreaController.text.trim(),
      );
    } else {
      error = await auth.signIn(
        _emailController.text.trim(),
        _passwordController.text,
      );
    }

    if (!mounted) return;

    if (error != null) {
      setState(() {
        _errorMessage = error;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageProvider>(context);

    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppTheme.primaryBlue,
              AppTheme.secondaryCyan,
              AppTheme.background,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  AnimatedBuilder(
                    animation: _waveController,
                    builder: (_, child) => Transform.translate(
                      offset: Offset(0, 10 * _waveController.value),
                      child: Icon(Icons.waves,
                          size: 80,
                          color: Colors.white.withOpacity(0.8)),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text('OceanXplain',
                      style: TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.bold,
                          color: Colors.white)),
                  Text(lang.marinePlatform,
                      style: const TextStyle(
                          fontSize: 18, color: Colors.white70)),
                  const SizedBox(height: 40),

                  // Language switcher
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _langButton('EN', lang.currentLanguageCode == 'en',
                          () => lang.setLanguage('en')),
                      const SizedBox(width: 12),
                      _langButton('FR', lang.currentLanguageCode == 'fr',
                          () => lang.setLanguage('fr')),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Container(
                    width: 450,
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20)),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          Row(children: [
                            Expanded(
                                child: _toggleButton(
                                    lang.signIn,
                                    !isSignUp,
                                    () => setState(
                                        () => isSignUp = false))),
                            Expanded(
                                child: _toggleButton(
                                    lang.signUp,
                                    isSignUp,
                                    () => setState(
                                        () => isSignUp = true))),
                          ]),
                          const SizedBox(height: 32),
                          if (isSignUp) ...[
                            TextFormField(
                              controller: _nameController,
                              decoration: InputDecoration(
                                  labelText: lang.fullName,
                                  prefixIcon:
                                      const Icon(Icons.person)),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? lang.required
                                      : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _institutionController,
                              decoration: InputDecoration(
                                  labelText: lang.institution,
                                  prefixIcon:
                                      const Icon(Icons.school)),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? lang.required
                                      : null,
                            ),
                            const SizedBox(height: 16),
                            TextFormField(
                              controller: _researchAreaController,
                              decoration: InputDecoration(
                                  labelText: lang.researchArea,
                                  prefixIcon:
                                      const Icon(Icons.science)),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                      ? lang.required
                                      : null,
                            ),
                            const SizedBox(height: 16),
                          ],
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            decoration: InputDecoration(
                                labelText: lang.email,
                                prefixIcon:
                                    const Icon(Icons.email)),
                            validator: (v) =>
                                (v == null || v.trim().isEmpty)
                                    ? lang.required
                                    : null,
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: true,
                            decoration: InputDecoration(
                                labelText: lang.password,
                                prefixIcon:
                                    const Icon(Icons.lock)),
                            validator: (v) =>
                                (v == null || v.isEmpty)
                                    ? lang.required
                                    : null,
                          ),
                          const SizedBox(height: 24),
                          if (_errorMessage != null)
                            Padding(
                              padding:
                                  const EdgeInsets.only(bottom: 16),
                              child: Text(_errorMessage!,
                                  style: const TextStyle(
                                      color: AppTheme.destructive),
                                  textAlign: TextAlign.center),
                            ),
                          SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed:
                                  _isLoading ? null : _submit,
                              child: _isLoading
                                  ? const SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2.5))
                                  : Text(isSignUp
                                      ? lang.createAccount
                                      : lang.signIn),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _langButton(String text, bool selected, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 60,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border:
                Border.all(color: Colors.white, width: selected ? 0 : 1),
          ),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: selected
                      ? AppTheme.primaryBlue
                      : Colors.white,
                  fontWeight: FontWeight.bold)),
        ),
      );

  Widget _toggleButton(
          String text, bool selected, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: Border(
                bottom: BorderSide(
                    color: selected
                        ? AppTheme.primaryBlue
                        : Colors.grey.shade300,
                    width: 2)),
          ),
          child: Text(text,
              textAlign: TextAlign.center,
              style: TextStyle(
                  color:
                      selected ? AppTheme.primaryBlue : Colors.grey,
                  fontWeight: selected
                      ? FontWeight.bold
                      : FontWeight.normal)),
        ),
      );
}