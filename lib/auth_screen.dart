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

  // 0 = Facebook Login, 1 = 6-Step Sign Up, 2 = Forgot Password, 3 = Welcome Screen
  int _mode = 0;
  int _signUpStep = 1;
  bool _isPhoneMode = false;
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _saveLoginInfo = true;
  String _createdFirstName = '';

  String _selectedCountryCode = '+971';
  static const List<Map<String, String>> _countries = [
    {'code': '+971', 'name': 'UAE (+971)'},
    {'code': '+977', 'name': 'Nepal (+977)'},
    {'code': '+91', 'name': 'India (+91)'},
    {'code': '+966', 'name': 'Saudi Arabia (+966)'},
    {'code': '+974', 'name': 'Qatar (+974)'},
    {'code': '+965', 'name': 'Kuwait (+965)'},
    {'code': '+968', 'name': 'Oman (+968)'},
    {'code': '+973', 'name': 'Bahrain (+973)'},
    {'code': '+60', 'name': 'Malaysia (+60)'},
    {'code': '+82', 'name': 'South Korea (+82)'},
    {'code': '+81', 'name': 'Japan (+81)'},
    {'code': '+1', 'name': 'USA / Canada (+1)'},
    {'code': '+44', 'name': 'UK (+44)'},
    {'code': '+61', 'name': 'Australia (+61)'},
    {'code': '+49', 'name': 'Germany (+49)'},
    {'code': '+33', 'name': 'France (+33)'},
    {'code': '+880', 'name': 'Bangladesh (+880)'},
    {'code': '+92', 'name': 'Pakistan (+92)'},
    {'code': '+94', 'name': 'Sri Lanka (+94)'},
    {'code': '+63', 'name': 'Philippines (+63)'},
    {'code': '+62', 'name': 'Indonesia (+62)'},
    {'code': '+66', 'name': 'Thailand (+66)'},
    {'code': '+86', 'name': 'China (+86)'},
    {'code': '+7', 'name': 'Russia (+7)'},
    {'code': '+55', 'name': 'Brazil (+55)'},
    {'code': '+27', 'name': 'South Africa (+27)'},
  ];

  final _loginContactController = TextEditingController();
  final _loginPasswordController = TextEditingController();
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _otpController = TextEditingController();

  DateTime _selectedDob = DateTime(2000, 1, 1);
  String _selectedGender = 'Female';

  @override
  void dispose() {
    _loginContactController.dispose();
    _loginPasswordController.dispose();
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.red.shade700 : Colors.green.shade700,
      ),
    );
  }

  String _formattedPhone([String? customRaw]) {
    final raw = (customRaw ?? _phoneController.text).trim().replaceAll(' ', '');
    if (raw.startsWith('+')) return raw;
    final clean = raw.startsWith('0') ? raw.substring(1) : raw;
    return '$_selectedCountryCode$clean';
  }

  int _calculateAge(DateTime dob) {
    final now = DateTime.now();
    int age = now.year - dob.year;
    if (now.month < dob.month || (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age;
  }

  Future<void> _handleLogin() async {
    final input = _loginContactController.text.trim();
    final pass = _loginPasswordController.text.trim();
    if (input.isEmpty || pass.isEmpty) {
      _showSnack('Please enter mobile number or email and password.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      if (input.contains('@')) {
        await _supabase.auth.signInWithPassword(email: input, password: pass);
      } else {
        await _supabase.auth.signInWithPassword(phone: _formattedPhone(input), password: pass);
      }
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Connection error. Please check your internet.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
  Future<void> _sendSignUpOtp({bool isResend = false}) async {
    final pass = _passwordController.text.trim();
    if (pass.length < 6) {
      _showSnack('Password must be at least 6 characters.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      if (_isPhoneMode) {
        final phone = _formattedPhone();
        if (isResend) {
          await _supabase.auth.resend(type: OtpType.sms, phone: phone);
        } else {
          await _supabase.auth.signUp(phone: phone, password: pass);
        }
        _showSnack('6-digit SMS code sent to $phone');
      } else {
        final email = _emailController.text.trim();
        if (isResend) {
          await _supabase.auth.resend(type: OtpType.signup, email: email);
        } else {
          await _supabase.auth.signUp(email: email, password: pass);
        }
        _showSnack('6-digit code sent to $email');
      }
      if (!mounted) return;
      setState(() => _signUpStep = 6);
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Unable to send code. Check internet connection.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verifyOtpAndFinish() async {
    final code = _otpController.text.trim();
    if (code.length < 6) {
      _showSnack('Please enter the 6-digit confirmation code.', isError: true);
      return;
    }
    setState(() => _isLoading = true);
    try {
      final AuthResponse res;
      if (_isPhoneMode) {
        res = await _supabase.auth.verifyOTP(
          type: OtpType.sms,
          phone: _formattedPhone(),
          token: code,
        );
      } else {
        res = await _supabase.auth.verifyOTP(
          type: OtpType.signup,
          email: _emailController.text.trim(),
          token: code,
        );
      }

      final user = res.user ?? _supabase.auth.currentUser;
      final firstName = _firstNameController.text.trim();
      final lastName = _lastNameController.text.trim();
      final fullName = '$firstName $lastName'.trim();

      if (user != null) {
        final baseUsername = firstName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
        final suffix = user.id.substring(0, 5);
        await _supabase.from('profiles').upsert({
          'id': user.id,
          'full_name': fullName,
          'username': '${baseUsername.isEmpty ? 'user' : baseUsername}_$suffix',
          'dob': _selectedDob.toIso8601String().split('T').first,
          'age': _calculateAge(_selectedDob),
          'gender': _selectedGender,
          if (!_isPhoneMode) 'email': _emailController.text.trim(),
          if (_isPhoneMode) 'phone': _formattedPhone(),
        });
      }

      if (!mounted) return;
      setState(() {
        _createdFirstName = firstName;
        _mode = 3; // Show Facebook-style Welcome Screen
      });
    } on AuthException catch (e) {
      _showSnack(e.message, isError: true);
    } catch (_) {
      _showSnack('Verification failed. Please check the code and try again.', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickBirthday() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDob,
      firstDate: DateTime(1940),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDob = picked);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: _mode == 3
            ? _buildWelcomeView()
            : _mode == 0
                ? _buildLoginView()
                : _buildSignUpWizard(),
      ),
    );
  }

    Widget _buildLoginView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      child: Column(
        children: [
          const SizedBox(height: 18),
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(
              color: Color(0xFF1877F2),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Text(
              'NB',
              style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'NB Tok Global',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF1C1E21)),
          ),
          const SizedBox(height: 32),
          TextField(
            controller: _loginContactController,
            decoration: InputDecoration(
              hintText: 'Mobile number or email',
              filled: true,
              fillColor: const Color(0xFFF5F6F7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _loginPasswordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              hintText: 'Password',
              filled: true,
              fillColor: const Color(0xFFF5F6F7),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              suffixIcon: IconButton(
                icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleLogin,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              child: _isLoading
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                    )
                  : const Text('Log In', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _openForgotPasswordSheet,
            child: const Text(
              'Forgot password?',
              style: TextStyle(color: Color(0xFF1C1E21), fontSize: 14.5, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 60),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: OutlinedButton(
              onPressed: () {
                setState(() {
                  _mode = 1;
                  _signUpStep = 1;
                });
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF1877F2), width: 1.4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              ),
              child: const Text(
                'Create new account',
                style: TextStyle(color: Color(0xFF1877F2), fontSize: 15.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 22),
          const Text('from', style: TextStyle(fontSize: 12, color: Colors.black45)),
          const Text(
            'NB Global',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF1877F2), letterSpacing: 0.5),
          ),
          const SizedBox(height: 8),
          const Text(
            'Terms • Privacy Policy',
            style: TextStyle(fontSize: 11.5, color: Colors.black45),
          ),
        ],
      ),
    );
  }
  Widget _buildSignUpWizard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: () {
                  if (_signUpStep > 1) {
                    setState(() => _signUpStep--);
                  } else {
                    setState(() => _mode = 0);
                  }
                },
              ),
              Text(
                'Step $_signUpStep of 6',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black54),
              ),
            ],
          ),
          LinearProgressIndicator(
            value: _signUpStep / 6,
            backgroundColor: Colors.grey.shade200,
            color: const Color(0xFF1877F2),
          ),
          const SizedBox(height: 22),
          Expanded(
            child: SingleChildScrollView(
              child: _buildCurrentStepBody(),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildCurrentStepBody() {
    switch (_signUpStep) {
      case 1:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _isPhoneMode ? "What's your mobile number?" : "What's your email address?",
              style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              _isPhoneMode
                  ? 'Enter the mobile number where you can be reached.'
                  : 'Enter the email address where you can be reached.',
              style: const TextStyle(fontSize: 14.5, color: Colors.black54),
            ),
            const SizedBox(height: 20),
            if (_isPhoneMode)
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5F6F7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _selectedCountryCode,
                        items: _countries
                            .map((c) => DropdownMenuItem(value: c['code'], child: Text(c['name']!)))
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
                        hintText: 'Mobile number',
                        filled: true,
                        fillColor: const Color(0xFFF5F6F7),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              )
            else
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'Email address',
                  filled: true,
                  fillColor: const Color(0xFFF5F6F7),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            const SizedBox(height: 20),
            _primaryButton('Next', () {
              if (_isPhoneMode && _phoneController.text.trim().length < 6) {
                _showSnack('Please enter a valid mobile number.', isError: true);
                return;
              }
              if (!_isPhoneMode && !_emailController.text.trim().contains('@')) {
                _showSnack('Please enter a valid email address.', isError: true);
                return;
              }
              setState(() => _signUpStep = 2);
            }),
            const SizedBox(height: 14),
            Center(
              child: TextButton(
                onPressed: () => setState(() => _isPhoneMode = !_isPhoneMode),
                child: Text(
                  _isPhoneMode ? 'Sign up with email address' : 'Sign up with mobile number',
                  style: const TextStyle(color: Color(0xFF1877F2), fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        );
      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("What's your name?", style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Enter the name you use in real life.', style: TextStyle(fontSize: 14.5, color: Colors.black54)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _firstNameController,
                    decoration: InputDecoration(
                      hintText: 'First name',
                      filled: true,
                      fillColor: const Color(0xFFF5F6F7),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _lastNameController,
                    decoration: InputDecoration(
                      hintText: 'Last name',
                      filled: true,
                      fillColor: const Color(0xFFF5F6F7),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            _primaryButton('Next', () {
              if (_firstNameController.text.trim().isEmpty || _lastNameController.text.trim().isEmpty) {
                _showSnack('Please enter both first and last name.', isError: true);
                return;
              }
              setState(() => _signUpStep = 3);
            }),
          ],
        );
      case 3:
        final age = _calculateAge(_selectedDob);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("What's your birthday?", style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Tap below to select your date of birth.', style: TextStyle(fontSize: 14.5, color: Colors.black54)),
            const SizedBox(height: 20),
            InkWell(
              onTap: _pickBirthday,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F6F7),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade400),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_selectedDob.year}-${_selectedDob.month.toString().padLeft(2, '0')}-${_selectedDob.day.toString().padLeft(2, '0')} ($age years old)',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const Icon(Icons.calendar_month, color: Color(0xFF1877F2)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            _primaryButton('Next', () {
              if (age < 13) {
                _showSnack('You must be at least 13 years old to join NB Tok.', isError: true);
                return;
              }
              setState(() => _signUpStep = 4);
            }),
          ],
        );
      case 4:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text("What's your gender?", style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            for (final g in ['Female', 'Male', 'Custom'])
              RadioListTile<String>(
                title: Text(g, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500)),
                value: g,
                groupValue: _selectedGender,
                onChanged: (val) {
                  if (val != null) setState(() => _selectedGender = val);
                },
              ),
            const SizedBox(height: 18),
            _primaryButton('Next', () => setState(() => _signUpStep = 5)),
          ],
        );
      case 5:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Create a password', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text('Create a password with at least 6 letters or numbers.', style: TextStyle(fontSize: 14.5, color: Colors.black54)),
            const SizedBox(height: 20),
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: 'Password',
                filled: true,
                fillColor: const Color(0xFFF5F6F7),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                suffixIcon: IconButton(
                  icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 22),
            _primaryButton('Next', () => _sendSignUpOtp()),
          ],
        );
      default:
        final target = _isPhoneMode ? _formattedPhone() : _emailController.text.trim();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Enter the confirmation code', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'To confirm your account, enter the 6-digit code we sent to $target.',
              style: const TextStyle(fontSize: 14.5, color: Colors.black54),
            ),
            const SizedBox(height: 20),
            TextField(
              controller: _otpController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: InputDecoration(
                hintText: '6-digit code',
                filled: true,
                fillColor: const Color(0xFFF5F6F7),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            _primaryButton('Confirm', _verifyOtpAndFinish),
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: _isLoading ? null : () => _sendSignUpOtp(isResend: true),
                child: const Text(
                  "I didn't get the code (Resend)",
                  style: TextStyle(color: Color(0xFF1877F2), fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        );
    }
  }

  Widget _buildWelcomeView() {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(color: Colors.green.shade50, shape: BoxShape.circle),
            child: Icon(Icons.check_circle, color: Colors.green.shade600, size: 64),
          ),
          const SizedBox(height: 22),
          Text(
            'Welcome to NB Tok Global,\n$_createdFirstName!',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF1C1E21)),
          ),
          const SizedBox(height: 10),
          const Text(
            'Your account has been verified and is ready. Start watching, creating, and earning today!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Colors.black54),
          ),
          const SizedBox(height: 24),
          CheckboxListTile(
            value: _saveLoginInfo,
            onChanged: (v) => setState(() => _saveLoginInfo = v ?? true),
            title: const Text('Save your login info?', style: TextStyle(fontWeight: FontWeight.w600)),
            subtitle: const Text('Log in with 1 tap next time on this device.'),
          ),
          const SizedBox(height: 24),
          _primaryButton('Continue to NB Tok', () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(builder: (_) => const HomeScreen()),
            );
          }),
        ],
      ),
    );
  }

  Widget _primaryButton(String label, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF1877F2),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        ),
        child: _isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
              )
            : Text(label, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
      ),
    );
  }
    void _openForgotPasswordSheet() {
    final resetEmailCtrl = TextEditingController();
    final resetCodeCtrl = TextEditingController();
    final newPassCtrl = TextEditingController();
    bool codeSent = false;
    bool busy = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.only(
            left: 22,
            right: 22,
            top: 22,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Reset Password', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(
                codeSent
                    ? 'Enter the 6-digit code sent to your email and choose a new password.'
                    : 'Enter your registered email address to receive a 6-digit reset code.',
                style: const TextStyle(fontSize: 13.5, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: resetEmailCtrl,
                enabled: !codeSent,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(
                  hintText: 'Email address',
                  filled: true,
                  fillColor: const Color(0xFFF5F6F7),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              if (codeSent) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: resetCodeCtrl,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    hintText: '6-digit code',
                    filled: true,
                    fillColor: const Color(0xFFF5F6F7),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newPassCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: 'New password (min 6 characters)',
                    filled: true,
                    fillColor: const Color(0xFFF5F6F7),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final email = resetEmailCtrl.text.trim();
                          if (!email.contains('@')) {
                            _showSnack('Please enter a valid email.', isError: true);
                            return;
                          }
                          setSheetState(() => busy = true);
                          try {
                            if (!codeSent) {
                              await _supabase.auth.resetPasswordForEmail(email);
                              setSheetState(() => codeSent = true);
                              _showSnack('6-digit reset code sent to $email');
                            } else {
                              final code = resetCodeCtrl.text.trim();
                              final newPass = newPassCtrl.text.trim();
                              if (code.length < 6 || newPass.length < 6) {
                                _showSnack('Enter 6-digit code and 6+ char password.', isError: true);
                                setSheetState(() => busy = false);
                                return;
                              }
                              await _supabase.auth.verifyOTP(
                                type: OtpType.recovery,
                                email: email,
                                token: code,
                              );
                              await _supabase.auth.updateUser(UserAttributes(password: newPass));
                              if (!mounted) return;
                              Navigator.pop(ctx);
                              _showSnack('Password updated! You can now log in.');
                            }
                          } on AuthException catch (e) {
                            _showSnack(e.message, isError: true);
                          } catch (_) {
                            _showSnack('Reset failed. Check connection.', isError: true);
                          } finally {
                            if (ctx.mounted) setSheetState(() => busy = false);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                  child: Text(
                    busy ? 'Please wait...' : (codeSent ? 'Update Password' : 'Send Reset Code'),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
