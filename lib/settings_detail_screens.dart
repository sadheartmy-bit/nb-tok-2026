import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PersonalInfoScreen extends StatefulWidget {
  const PersonalInfoScreen({super.key});

  @override
  State<PersonalInfoScreen> createState() => _PersonalInfoScreenState();
}

class _PersonalInfoScreenState extends State<PersonalInfoScreen> {
  final _supabase = Supabase.instance.client;
  final _nameCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _websiteCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await _supabase
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      if (data != null && mounted) {
        _nameCtrl.text = (data['full_name'] ?? data['name'] ?? '').toString();
        _usernameCtrl.text = (data['username'] ?? '').toString();
        _bioCtrl.text = (data['bio'] ?? '').toString();
        _websiteCtrl.text = (data['website'] ?? '').toString();
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveProfile() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _saving = true);
    try {
      await _supabase.from('profiles').upsert({
        'id': user.id,
        'full_name': _nameCtrl.text.trim(),
        'username': _usernameCtrl.text.trim(),
        'bio': _bioCtrl.text.trim(),
        'website': _websiteCtrl.text.trim(),
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Personal information updated')),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = _supabase.auth.currentUser?.email ?? 'Guest Account';
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Personal Information',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                _card([
                  _field('Full Name', _nameCtrl, Icons.person_outline),
                  const SizedBox(height: 12),
                  _field('Username', _usernameCtrl, Icons.alternate_email),
                  const SizedBox(height: 12),
                  _field('Bio', _bioCtrl, Icons.info_outline, maxLines: 3),
                  const SizedBox(height: 12),
                  _field('Website / Link', _websiteCtrl, Icons.link),
                  const SizedBox(height: 14),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.email_outlined, color: Color(0xFF1877F2)),
                    title: const Text('Account Email', style: TextStyle(fontSize: 13, color: Colors.black54)),
                    subtitle: Text(email, style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.black87)),
                  ),
                ]),
                const SizedBox(height: 16),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _saving ? null : _saveProfile,
                  child: Text(
                    _saving ? 'Saving...' : 'Save Changes',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _card(List<Widget> children) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _field(String label, TextEditingController ctrl, IconData icon, {int maxLines = 1}) =>
      TextField(
        controller: ctrl,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: const Color(0xFF1877F2)),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
}

class PasswordSecurityScreen extends StatefulWidget {
  const PasswordSecurityScreen({super.key});

  @override
  State<PasswordSecurityScreen> createState() => _PasswordSecurityScreenState();
}

class _PasswordSecurityScreenState extends State<PasswordSecurityScreen> {
  final _supabase = Supabase.instance.client;
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _twoFactor = false;
  bool _loginAlerts = true;
  bool _updating = false;

  Future<void> _changePassword() async {
    final p1 = _passCtrl.text.trim();
    final p2 = _confirmCtrl.text.trim();
    if (p1.length < 6 || p1 != p2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Passwords must match and be at least 6 characters')),
      );
      return;
    }
    setState(() => _updating = true);
    try {
      await _supabase.auth.updateUser(UserAttributes(password: p1));
      _passCtrl.clear();
      _confirmCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Password updated successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Password & Security',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Change Password', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'New Password (min 6 chars)',
                    prefixIcon: const Icon(Icons.lock_outline, color: Color(0xFF1877F2)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Confirm New Password',
                    prefixIcon: const Icon(Icons.lock_reset, color: Color(0xFF1877F2)),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 14),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _updating ? null : _changePassword,
                  child: Text(_updating ? 'Updating...' : 'Update Password'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('Two-Factor Authentication'),
                  subtitle: const Text('Extra security layer when signing in'),
                  value: _twoFactor,
                  onChanged: (v) => setState(() => _twoFactor = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('Unrecognized Login Alerts'),
                  subtitle: const Text('Get notified if someone logs in from a new device'),
                  value: _loginAlerts,
                  onChanged: (v) => setState(() => _loginAlerts = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class PrivacyBlockedScreen extends StatefulWidget {
  const PrivacyBlockedScreen({super.key});

  @override
  State<PrivacyBlockedScreen> createState() => _PrivacyBlockedScreenState();
}

class _PrivacyBlockedScreenState extends State<PrivacyBlockedScreen> {
  final _supabase = Supabase.instance.client;
  bool _isPrivate = false;
  bool _allowComments = true;
  bool _allowMessages = true;
  List<String> _blockedUsers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPrivacy();
  }

  Future<void> _loadPrivacy() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await _supabase
          .from('profiles')
          .select()
          .eq('id', user.id)
          .maybeSingle();
      if (data != null && mounted) {
        _isPrivate = (data['is_private'] ?? false) as bool;
        _allowComments = (data['allow_comments'] ?? true) as bool;
        _allowMessages = (data['allow_messages'] ?? true) as bool;
        final rawBlocked = data['blocked_users'];
        if (rawBlocked is List) {
          _blockedUsers = rawBlocked.map((e) => e.toString()).toList();
        }
      }
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _savePrivacy() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    try {
      await _supabase.from('profiles').update({
        'is_private': _isPrivate,
        'allow_comments': _allowComments,
        'allow_messages': _allowMessages,
        'blocked_users': _blockedUsers,
      }).eq('id', user.id);
    } catch (_) {}
  }

  Future<void> _unblockUser(String blockedId) async {
    setState(() => _blockedUsers.remove(blockedId));
    await _savePrivacy();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User unblocked')),
      );
    }
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Privacy & Blocked Users',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: Column(
                    children: [
                      SwitchListTile(
                        activeColor: const Color(0xFF1877F2),
                        title: const Text('Private Account'),
                        subtitle: const Text('Only approved followers can view your posts'),
                        value: _isPrivate,
                        onChanged: (v) {
                          setState(() => _isPrivate = v);
                          _savePrivacy();
                        },
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        activeColor: const Color(0xFF1877F2),
                        title: const Text('Allow Comments'),
                        subtitle: const Text('Let users comment on your videos and posts'),
                        value: _allowComments,
                        onChanged: (v) {
                          setState(() => _allowComments = v);
                          _savePrivacy();
                        },
                      ),
                      const Divider(height: 1),
                      SwitchListTile(
                        activeColor: const Color(0xFF1877F2),
                        title: const Text('Allow Direct Messages'),
                        subtitle: const Text('Receive private messages from followers'),
                        value: _allowMessages,
                        onChanged: (v) {
                          setState(() => _allowMessages = v);
                          _savePrivacy();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Padding(
                  padding: EdgeInsets.only(left: 4, bottom: 6),
                  child: Text(
                    'Blocked Users',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black54),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                  child: _blockedUsers.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text('No blocked users yet', style: TextStyle(color: Colors.black54)),
                          ),
                        )
                      : Column(
                          children: _blockedUsers
                              .map(
                                (uid) => ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFFF0F2F5),
                                    child: Icon(Icons.person_off, color: Colors.black54),
                                  ),
                                  title: Text(uid, maxLines: 1, overflow: TextOverflow.ellipsis),
                                  trailing: TextButton(
                                    onPressed: () => _unblockUser(uid),
                                    child: const Text('Unblock', style: TextStyle(color: Color(0xFF1877F2))),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            ),
    );
  }
}

class LanguageRegionScreen extends StatefulWidget {
  const LanguageRegionScreen({super.key});

  @override
  State<LanguageRegionScreen> createState() => _LanguageRegionScreenState();
}

class _LanguageRegionScreenState extends State<LanguageRegionScreen> {
  final _supabase = Supabase.instance.client;
  String _selectedLang = 'English';
  String _selectedRegion = 'Global';

  final List<String> _languages = ['English', 'Nepali', 'Hindi', 'Arabic', 'Spanish'];
  final List<String> _regions = ['Global', 'Nepal', 'India', 'UAE', 'United States'];

  Future<void> _savePreferences() async {
    final user = _supabase.auth.currentUser;
    if (user != null) {
      try {
        await _supabase.from('profiles').update({
          'language': _selectedLang,
          'region': _selectedRegion,
        }).eq('id', user.id);
      } catch (_) {}
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved: $_selectedLang ($_selectedRegion)')),
      );
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Language & Region',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('App Language', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedLang,
                  items: _languages.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                  onChanged: (v) => setState(() => _selectedLang = v ?? 'English'),
                  decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                ),
                const SizedBox(height: 16),
                const Text('Content Region', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: _selectedRegion,
                  items: _regions.map((r) => DropdownMenuItem(value: r, child: Text(r))).toList(),
                  onChanged: (v) => setState(() => _selectedRegion = v ?? 'Global'),
                  decoration: InputDecoration(border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                ),
                const SizedBox(height: 18),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _savePreferences,
                  child: const Text('Save Preferences', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NotificationsDataScreen extends StatefulWidget {
  const NotificationsDataScreen({super.key});

  @override
  State<NotificationsDataScreen> createState() => _NotificationsDataScreenState();
}

class _NotificationsDataScreenState extends State<NotificationsDataScreen> {
  bool _pushLikes = true;
  bool _pushFollows = true;
  bool _pushEarnings = true;
  bool _dataSaver = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Notifications & Data Saver',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              children: [
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('Likes & Comments'),
                  subtitle: const Text('Notify when someone interacts with your post'),
                  value: _pushLikes,
                  onChanged: (v) => setState(() => _pushLikes = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('New Followers'),
                  subtitle: const Text('Notify when you gain a new follower'),
                  value: _pushFollows,
                  onChanged: (v) => setState(() => _pushFollows = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('Creator Earnings & Unlocks'),
                  subtitle: const Text('Alerts for 20-follower Pro Mode & \$10 payout unlock'),
                  value: _pushEarnings,
                  onChanged: (v) => setState(() => _pushEarnings = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  activeColor: const Color(0xFF1877F2),
                  title: const Text('Data Saver Mode'),
                  subtitle: const Text('Reduce video resolution on mobile data'),
                  value: _dataSaver,
                  onChanged: (v) => setState(() => _dataSaver = v),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HelpCenterScreen extends StatefulWidget {
  const HelpCenterScreen({super.key});

  @override
  State<HelpCenterScreen> createState() => _HelpCenterScreenState();
}

class _HelpCenterScreenState extends State<HelpCenterScreen> {
  final _supabase = Supabase.instance.client;
  final _msgCtrl = TextEditingController();
  bool _sending = false;

  Future<void> _submitReport() async {
    final text = _msgCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      final user = _supabase.auth.currentUser;
      await _supabase.from('support_tickets').insert({
        'user_id': user?.id,
        'message': text,
      });
    } catch (_) {}
    _msgCtrl.clear();
    if (mounted) {
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report sent to NB Tok Support')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Help Center & Report',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Report a Problem or Feedback', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 10),
                TextField(
                  controller: _msgCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: 'Describe your issue or suggestion...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1877F2),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _sending ? null : _submitReport,
                  child: Text(_sending ? 'Sending...' : 'Submit Report'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class DeleteAccountScreen extends StatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  State<DeleteAccountScreen> createState() => _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends State<DeleteAccountScreen> {
  final _supabase = Supabase.instance.client;
  bool _confirmed = false;
  bool _deleting = false;

  Future<void> _deleteAccount() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _deleting = true);
    try {
      await _supabase.from('profiles').delete().eq('id', user.id);
      await _supabase.auth.signOut();
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Delete Account',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red, size: 48),
              const SizedBox(height: 10),
              const Text(
                'Permanently Delete Account?',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'This action cannot be undone. Your profile, followers balance, and posts will be permanently removed.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 12),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: Colors.red,
                title: const Text('I understand and want to delete my account'),
                value: _confirmed,
                onChanged: (v) => setState(() => _confirmed = v ?? false),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: (!_confirmed || _deleting) ? null : _deleteAccount,
                child: Text(_deleting ? 'Deleting...' : 'Delete My Account Forever'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
