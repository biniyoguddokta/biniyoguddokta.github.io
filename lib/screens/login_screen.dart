import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'home_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _pinController = TextEditingController();

  bool _isLoading = false;
  bool _isPasswordVisible = false;

  static const Color _background = Color(0xFF11110F);
  static const Color _surface = Color(0xFF1B1A17);
  static const Color _gold = Color(0xFFD8C39A);
  static const Color _muted = Color(0xFF9C988E);

  Future<void> _login() async {
    final username = _phoneController.text.trim();
    final pin = _pinController.text.trim();

    if (username.isEmpty || pin.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ফোন নম্বর/Gmail এবং PIN দিন'),
          backgroundColor: Color(0xFF9B4A3D),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    final response = await ApiService.login(phone: username, pin: pin);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (response['status'] == 'success') {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(response['message']?.toString() ?? 'লগইন করা যায়নি'),
        backgroundColor: const Color(0xFF9B4A3D),
      ),
    );
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xFF77736B), fontSize: 15),
      prefixIcon: Icon(icon, color: _gold, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFF24221D),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 19),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFF39352D)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _gold, width: 1.3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFB85C50)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFB85C50)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: Stack(
        children: [
          Positioned(
            top: -150,
            right: -110,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [_gold.withOpacity(0.13), Colors.transparent],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 14),
                      Center(
                        child: Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: _surface,
                            borderRadius: BorderRadius.circular(23),
                            border: Border.all(color: _gold.withOpacity(0.55)),
                            boxShadow: [
                              BoxShadow(
                                color: _gold.withOpacity(0.08),
                                blurRadius: 24,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.asset(
                              'assets/login_banner.png',
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => const Icon(
                                Icons.account_balance_rounded,
                                color: _gold,
                                size: 39,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 30),
                      const Center(
                        child: Text(
                          'MEMBER ACCESS',
                          style: TextStyle(
                            color: _gold,
                            fontSize: 12,
                            letterSpacing: 2.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'স্বাগতম',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFF4F0E7),
                          fontSize: 31,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'আপনার অ্যাকাউন্টে প্রবেশ করতে তথ্য দিন',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: _muted, fontSize: 14),
                      ),
                      const SizedBox(height: 32),
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: _surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: const Color(0xFF39352D)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.24),
                              blurRadius: 28,
                              offset: const Offset(0, 14),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ফোন নম্বর অথবা Gmail',
                              style: TextStyle(
                                color: Color(0xFFE8E2D6),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.text,
                              textCapitalization: TextCapitalization.none,
                              autocorrect: false,
                              enableSuggestions: false,
                              style: const TextStyle(
                                color: Color(0xFFF4F0E7),
                                fontSize: 15,
                              ),
                              decoration: _inputDecoration(
                                hint: 'ফোন নম্বর বা Gmail লিখুন',
                                icon: Icons.person_outline_rounded,
                              ),
                              onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                            ),
                            const SizedBox(height: 22),
                            const Text(
                              'PIN',
                              style: TextStyle(
                                color: Color(0xFFE8E2D6),
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _pinController,
                              obscureText: !_isPasswordVisible,
                              keyboardType: TextInputType.number,
                              style: const TextStyle(
                                color: Color(0xFFF4F0E7),
                                fontSize: 17,
                                letterSpacing: 3,
                              ),
                              decoration: _inputDecoration(
                                hint: 'আপনার PIN লিখুন',
                                icon: Icons.lock_outline_rounded,
                                suffix: IconButton(
                                  tooltip: _isPasswordVisible ? 'PIN লুকান' : 'PIN দেখুন',
                                  onPressed: () => setState(
                                    () => _isPasswordVisible = !_isPasswordVisible,
                                  ),
                                  icon: Icon(
                                    _isPasswordVisible
                                        ? Icons.visibility_off_outlined
                                        : Icons.visibility_outlined,
                                    color: _muted,
                                  ),
                                ),
                              ),
                              onSubmitted: (_) => _isLoading ? null : _login(),
                            ),
                            const SizedBox(height: 26),
                            SizedBox(
                              width: double.infinity,
                              height: 54,
                              child: ElevatedButton(
                                onPressed: _isLoading ? null : _login,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _gold,
                                  foregroundColor: const Color(0xFF171510),
                                  disabledBackgroundColor: _gold.withOpacity(0.5),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                child: _isLoading
                                    ? const SizedBox(
                                        width: 23,
                                        height: 23,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.4,
                                          color: Color(0xFF171510),
                                        ),
                                      )
                                    : const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            'লগইন করুন',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(width: 9),
                                          Icon(Icons.arrow_forward_rounded, size: 19),
                                        ],
                                      ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.shield_outlined, color: _gold, size: 16),
                          SizedBox(width: 7),
                          Text(
                            'নিরাপদ সদস্য প্রবেশ',
                            style: TextStyle(color: _muted, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'বিনিয়োগ উদ্যোক্তা',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFF77736B),
                          fontSize: 12,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
