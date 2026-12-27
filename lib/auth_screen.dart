 import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'home_screen.dart';
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _supabase = Supabase.instance.client;

  int _mode = 0;
  int _signUpStep = 1;
  bool _isPhoneAuth = true;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _otpSent = false;
  bool _otpVerified = false;

  String _selectedCountryCode = '+977';
  final List<Map<String, String>> _countries = const [
    {'code': '+977', 'label': '🇳🇵 +977'},
    {'code': '+971', 'label': '🇦🇪 +971'},
    {'code': '+91', 'label': '🇮🇳 +91'},
    {'code': '+1', 'label': '🇺🇸 +1'},
    {'code': '+44', 'label': '🇬🇧 +44'},
    {'code': '+966', 'label': '🇸🇦 +966'},
    {'code': '+974', 'label': '🇶🇦 +974'},
    {'code': '+965', 'label': '🇰🇼 +965'},
    {'code': '+60', 'label': '🇲🇾 +60'},
    {'code': '+82', 'label': '🇰🇷 +82'},
    {'code': '+81', 'label': '🇯🇵 +81'},
    {'code': '+61', 'label': '🇦🇺 +61'},
  ];

  final _firstNameController = TextEditingController();
  final _middleNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _ageController = TextEditingController(text: '20');

  DateTime? _selectedDob;
  String _selectedGender = 'Female';

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    _newPasswordController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  String _formattedPhone() {
    final raw = _phoneController.text.trim().replaceAll(' ', '');
    if (raw.startsWith('+')) return raw;
    return '$_selectedCountryCode$raw';
  }

  int _calculateAge(DateTime dob) {
    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  Future<void> _pickBirthday() async {
    final now = DateTime.now();
    final ageInput = int.tryParse(_ageController.text.trim()) ?? 20;
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob ?? DateTime(now.year - ageInput, 1, 1),
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked != null) {
      setState(() {
        _selectedDob = picked;
        _ageController.text = _calculateAge(picked).toString();
      });
    }
  }

  Future<void> _handleLogin() async {
    final loginId = _isPhoneAuth
        ? _phoneController.text.trim()
        : _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (loginId.isEmpty || password.isEmpty) {
      _showSnack('Please enter your mobile/email and password.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isPhoneAuth) {
        await _supabase.auth.signInWithPassword(
          phone: _formattedPhone(),
          password: password,
        );
      } else {
        await _supabase.auth.signInWithPassword(
          email: loginId,
          password: password,
        );
      }
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Login failed. Please check your details.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

 Future<void> _sendSignUpOtp() async {
    final password = _passwordController.text.trim();
    if (password.length < 6) {
      _showSnack('Create a new password (min 6 characters) first.', isError: true);
      return;
    }

    if (_isPhoneAuth) {
      if (_phoneController.text.trim().isEmpty) {
        _showSnack('Please enter your mobile number.', isError: true);
        return;
      }
      setState(() => _isLoading = true);
      try {
        await _supabase.auth.signUp(
          phone: _formattedPhone(),
          password: password,
        );
        setState(() => _otpSent = true);
        _showSnack('6-digit OTP sent to ${_formattedPhone()}');
      } on AuthException catch (e) {
        _showSnack(e.message, isError: true);
      } catch (_) {
        _showSnack('Could not send SMS OTP. Check phone provider settings.', isError: true);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    } else {
      final email = _emailController.text.trim();
      if (email.isEmpty || !email.contains('@')) {
        _showSnack('Please enter a valid email address.', isError: true);
        return;
      }
      setState(() => _isLoading = true);
      try {
        await _supabase.auth.signUp(
          email: email,
          password: password,
        );
        setState(() => _otpSent = true);
        _showSnack('6-digit OTP sent to $email');
      } on AuthException catch (e) {
        _showSnack(e.message, isError: true);
      } catch (_) {
        _showSnack('Could not send Email OTP.', isError: true);
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _verifySignUpOtp() async {
    final otp = _otpController.text.trim();
    if (otp.length < 6) {
      _showSnack('Please enter the 6-digit OTP code.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isPhoneAuth) {
        await _supabase.auth.verifyOTP(
          phone: _formattedPhone(),
          token: otp,
          type: OtpType.sms,
        );
      } else {
        await _supabase.auth.verifyOTP(
          email: _emailController.text.trim(),
          token: otp,
          type: OtpType.signup,
        );
      }
      setState(() {
        _otpVerified = true;
        _signUpStep = 2;
      });
      _showSnack('OTP Verified! Now complete your profile.');
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Invalid OTP code. Please try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _completeStepByStepSignUp() async {
    final firstName = _firstNameController.text.trim();
    final middleName = _middleNameController.text.trim();
    final lastName = _lastNameController.text.trim();

    if (_selectedDob == null) {
      _showSnack('Please choose your Date of Birth from calendar.', isError: true);
      return;
    }

    final age = _calculateAge(_selectedDob!);
    if (age < 13) {
      _showSnack('You must be at least 13 years old to join NB Tok Global.', isError: true);
      return;
    }

    final fullName = middleName.isEmpty
        ? '$firstName $lastName'
        : '$firstName $middleName $lastName';
    final dobStr =
        '${_selectedDob!.year}-${_selectedDob!.month.toString().padLeft(2, '0')}-${_selectedDob!.day.toString().padLeft(2, '0')}';

    setState(() => _isLoading = true);
    try {
      final user = _supabase.auth.currentUser;
      if (user != null) {
        await _supabase.auth.updateUser(
          UserAttributes(data: {'full_name': fullName}),
        );
        await _supabase.from('profiles').upsert({
          'id': user.id,
          'email': _isPhoneAuth ? _formattedPhone() : _emailController.text.trim(),
          'first_name': firstName,
          'middle_name': middleName,
          'last_name': lastName,
          'full_name': fullName,
          'dob': dobStr,
          'age': age,
          'gender': _selectedGender,
        });
      }
      if (mounted) {
        _showFlowerWelcomeDialog(fullName);
      }
    } catch (e) {
      _showSnack('Profile setup failed: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showFlowerWelcomeDialog(String fullName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                '🌸 🌺 ✨ 🌷 🌸',
                style: TextStyle(fontSize: 30),
              ),
              const SizedBox(height: 12),
              CircleAvatar(
                radius: 34,
                backgroundColor: const Color(0xFFE7F3FF),
                child: Image.asset(
                  'image_dde703ea.jpg',
                  width: 44,
                  height: 44,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Welcome to NB Tok Global! 🌸',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1877F2),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Hi $fullName,\nWe are thrilled to welcome you to our global community! Share moments, watch reels, connect with friends, and grow as a creator.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: Color(0xFF050505),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '🌷 ✨ 🌸 🌺 🌷',
                style: TextStyle(fontSize: 22),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  onPressed: () {
                    Navigator.pop(ctx);
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (_) => const HomeScreen()),
                      (route) => false,
                    );
                  },
                  child: const Text(
                    'Get Started',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _sendForgotOtp() async {
    setState(() => _isLoading = true);
    try {
      if (_isPhoneAuth) {
        if (_phoneController.text.trim().isEmpty) {
          _showSnack('Please enter your registered mobile number.', isError: true);
          return;
        }
        await _supabase.auth.signInWithOtp(phone: _formattedPhone());
        setState(() => _otpSent = true);
        _showSnack('Recovery OTP sent to ${_formattedPhone()}');
      } else {
        final email = _emailController.text.trim();
        if (email.isEmpty) {
          _showSnack('Please enter your registered email address.', isError: true);
          return;
        }
        await _supabase.auth.resetPasswordForEmail(email);
        setState(() => _otpSent = true);
        _showSnack('Recovery OTP sent to $email');
      }
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Could not send recovery OTP.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyForgotOtpAndSetPassword() async {
    final otp = _otpController.text.trim();
    final newPass = _newPasswordController.text.trim();
    if (otp.length < 6) {
      _showSnack('Please enter the 6-digit recovery OTP.', isError: true);
      return;
    }
    if (newPass.length < 6) {
      _showSnack('New password must be at least 6 characters.', isError: true);
      return;
    }

    setState(() => _isLoading = true);
    try {
      if (_isPhoneAuth) {
        await _supabase.auth.verifyOTP(
          phone: _formattedPhone(),
          token: otp,
          type: OtpType.sms,
        );
      } else {
        await _supabase.auth.verifyOTP(
          email: _emailController.text.trim(),
          token: otp,
          type: OtpType.recovery,
        );
      }
      await _supabase.auth.updateUser(UserAttributes(password: newPass));
      _showSnack('Password updated! Opening your account...');
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      }
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('OTP verification failed. Try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  Widget _buildPhoneOrEmailSwitch() {
    return Row(
      children: [
        Expanded(
          child: ChoiceChip(
            label: const Center(child: Text('Mobile Number')),
            selected: _isPhoneAuth,
            selectedColor: const Color(0xFFE7F3FF),
            labelStyle: TextStyle(
              color: _isPhoneAuth ? const Color(0xFF1877F2) : Colors.black87,
              fontWeight: FontWeight.bold,
            ),
            onSelected: (_) => setState(() {
              _isPhoneAuth = true;
              _otpSent = false;
            }),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ChoiceChip(
            label: const Center(child: Text('Email Address')),
            selected: !_isPhoneAuth,
            selectedColor: const Color(0xFFE7F3FF),
            labelStyle: TextStyle(
              color: !_isPhoneAuth ? const Color(0xFF1877F2) : Colors.black87,
              fontWeight: FontWeight.bold,
            ),
            onSelected: (_) => setState(() {
              _isPhoneAuth = false;
              _otpSent = false;
            }),
          ),
        ),
      ],
    );
  }

  Widget _buildPhoneOrEmailInput() {
    if (!_isPhoneAuth) {
      return TextField(
        controller: _emailController,
        keyboardType: TextInputType.emailAddress,
        decoration: InputDecoration(
          labelText: 'Email address',
          prefixIcon: const Icon(Icons.email_outlined),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey.shade400),
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedCountryCode,
              items: _countries
                  .map((c) => DropdownMenuItem(
                        value: c['code'],
                        child: Text(c['label']!,
                            style: const TextStyle(fontWeight: FontWeight.bold)),
                      ))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedCountryCode = val);
              },
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: 'Mobile number',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginForm() {
    return Column(
      children: [
        _buildPhoneOrEmailSwitch(),
        const SizedBox(height: 14),
        _buildPhoneOrEmailInput(),
        const SizedBox(height: 12),
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: 'Password',
            prefixIcon: const Icon(Icons.lock_outline),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscurePassword ? Icons.visibility : Icons.visibility_off),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: _isLoading ? null : _handleLogin,
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : const Text('Log In',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => setState(() {
            _mode = 2;
            _otpSent = false;
            _otpController.clear();
            _newPasswordController.clear();
          }),
          child: const Text(
            'Forgot password?',
            style: TextStyle(
              color: Color(0xFF050505),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const Divider(height: 24),
        SizedBox(
          width: double.infinity,
          height: 46,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Color(0xFF1877F2), width: 1.5),
              foregroundColor: const Color(0xFF1877F2),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: () => setState(() {
              _mode = 1;
              _signUpStep = 1;
              _otpSent = false;
              _otpVerified = false;
            }),
            child: const Text(
              'Create new account',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ],
    );
  }
  Widget _buildStepByStepSignUpForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LinearProgressIndicator(
          value: _signUpStep / 4,
          backgroundColor: const Color(0xFFE4E6EB),
          color: const Color(0xFF1877F2),
          minHeight: 5,
          borderRadius: BorderRadius.circular(8),
        ),
        const SizedBox(height: 14),
        if (_signUpStep == 1) ...[
          const Text(
            'Step 1 of 4: Verify Phone or Email & Create Password',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          _buildPhoneOrEmailSwitch(),
          const SizedBox(height: 12),
          _buildPhoneOrEmailInput(),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Create New Password (min 6 chars)',
              prefixIcon: const Icon(Icons.lock_outline),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(
                icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          if (_otpSent) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Enter 6-Digit OTP Code',
                prefixIcon: const Icon(Icons.pin_outlined),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: _isLoading
                  ? null
                  : (_otpSent ? _verifySignUpOtp : _sendSignUpOtp),
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      _otpSent ? 'Verify OTP & Next' : 'Send 6-Digit OTP',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
            ),
          ),
        ],
        if (_signUpStep == 2) ...[
          const Text(
            "Step 2 of 4: What's your name & age?",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _firstNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'First name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _lastNameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: 'Last name *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _ageController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Your Age (e.g. 22)',
              prefixIcon: const Icon(Icons.person_outline),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: () {
                if (_firstNameController.text.trim().isEmpty ||
                    _lastNameController.text.trim().isEmpty) {
                  _showSnack('Please enter your First and Last name.',
                      isError: true);
                  return;
                }
                final ageVal = int.tryParse(_ageController.text.trim()) ?? 0;
                if (ageVal < 13) {
                  _showSnack('Minimum age is 13 years.', isError: true);
                  return;
                }
                setState(() => _signUpStep = 3);
              },
              child: const Text('Next',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
        if (_signUpStep == 3) ...[
          const Text(
            "Step 3 of 4: What's your gender?",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 10),
          ...['Female', 'Male', 'Other'].map(
            (g) => RadioListTile<String>(
              contentPadding: EdgeInsets.zero,
              title: Text(g, style: const TextStyle(fontWeight: FontWeight.w600)),
              value: g,
              groupValue: _selectedGender,
              activeColor: const Color(0xFF1877F2),
              onChanged: (val) {
                if (val != null) setState(() => _selectedGender = val);
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: () => setState(() => _signUpStep = 4),
              child: const Text('Next',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
        if (_signUpStep == 4) ...[
          const Text(
            "Step 4 of 4: Choose your Date of Birth",
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _pickBirthday,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFF1877F2), width: 1.5),
                borderRadius: BorderRadius.circular(12),
                color: const Color(0xFFE7F3FF),
              ),
              child: Row(
                children: [
                  const Icon(Icons.calendar_month, color: Color(0xFF1877F2)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _selectedDob == null
                          ? 'Tap to open Calendar & select Birthday'
                          : '${_selectedDob!.day}/${_selectedDob!.month}/${_selectedDob!.year}  (Age: ${_calculateAge(_selectedDob!)} yrs)',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: _isLoading ? null : _completeStepByStepSignUp,
              child: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('Create Account',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => setState(() => _mode = 0),
            child: const Text('Already have an account? Log In'),
          ),
        ),
      ],
    );
  }
  Widget _buildForgotOtpForm() {
    return Column(
      children: [
        _buildPhoneOrEmailSwitch(),
        const SizedBox(height: 12),
        _buildPhoneOrEmailInput(),
        const SizedBox(height: 12),
        if (_otpSent) ...[
          TextField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Enter 6-Digit Recovery OTP',
              prefixIcon: const Icon(Icons.pin_outlined),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _newPasswordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              labelText: 'Set New Password (min 6 chars)',
              prefixIcon: const Icon(Icons.lock_reset),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              suffixIcon: IconButton(
                icon: Icon(
                    _obscurePassword ? Icons.visibility : Icons.visibility_off),
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
            onPressed: _isLoading
                ? null
                : (_otpSent
                    ? _verifyForgotOtpAndSetPassword
                    : _sendForgotOtp),
            child: _isLoading
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    _otpSent ? 'Verify OTP & Recover Account' : 'Send Recovery OTP',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
          ),
        ),
        const SizedBox(height: 10),
        TextButton(
          onPressed: () => setState(() => _mode = 0),
          child: const Text('Back to Log In'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset(
                  'image_dde703ea.jpg',
                  width: 96,
                  height: 96,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 8),
                Text(
                  _mode == 0
                      ? 'Connect with friends and the world around you.'
                      : _mode == 1
                          ? 'Create your NB Tok Global account'
                          : 'Recover your account via OTP',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF65676B),
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 22),
                if (_mode == 0) _buildLoginForm(),
                if (_mode == 1) _buildStepByStepSignUpForm(),
                if (_mode == 2) _buildForgotOtpForm(),
                const SizedBox(height: 24),
                const Text(
                  'from NB Global',
                  style: TextStyle(
                    fontSize: 13.5,
                    color: Color(0xFF65676B),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
