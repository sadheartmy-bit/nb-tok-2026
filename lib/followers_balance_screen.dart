import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class FollowersBalanceScreen extends StatefulWidget {
  const FollowersBalanceScreen({super.key});

  @override
  State<FollowersBalanceScreen> createState() => _FollowersBalanceScreenState();
}

class _FollowersBalanceScreenState extends State<FollowersBalanceScreen> {
  final _supabase = Supabase.instance.client;
  final _bankCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  int _followersCount = 0;
  double _balance = 0.0;

  @override
  void initState() {
    super.initState();
    _loadBalance();
  }

  Future<void> _loadBalance() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await _supabase
          .from('profiles')
          .select('followers_count, followers_balance')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null && mounted) {
        final count = (data['followers_count'] ?? 0) as int;
        final bal = ((data['followers_balance'] ?? (count * 0.001)) as num).toDouble();
        setState(() {
          _followersCount = count;
          _balance = bal;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _requestPayout() async {
    if (_balance < 10.0 || _bankCtrl.text.trim().isEmpty) return;
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _submitting = true);
    try {
      await _supabase.from('payout_requests').insert({
        'user_id': user.id,
        'amount': _balance,
        'payment_details': _bankCtrl.text.trim(),
        'source': 'followers_balance',
      });
      _bankCtrl.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bank withdrawal request submitted!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isUnlocked = _balance >= 10.0;
    final double progress = (_balance / 10.0).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Followers Balance',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : RefreshIndicator(
              onRefresh: _loadBalance,
              color: const Color(0xFF1877F2),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      children: [
                        Icon(
                          isUnlocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
                          size: 42,
                          color: isUnlocked ? Colors.green : const Color(0xFF1877F2),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '\$${_balance.toStringAsFixed(3)}',
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.black87),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$_followersCount Real Followers • \$0.001 per follower',
                          style: const TextStyle(color: Colors.black54, fontSize: 13),
                        ),
                        const SizedBox(height: 14),
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(6),
                          backgroundColor: const Color(0xFFF0F2F5),
                          color: isUnlocked ? Colors.green : const Color(0xFF1877F2),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isUnlocked
                              ? 'Unlocked! Ready for bank withdrawal'
                              : 'Minimum \$10.00 required to unlock withdrawal',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isUnlocked ? Colors.green : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Bank Withdrawal', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _bankCtrl,
                          enabled: isUnlocked,
                          decoration: InputDecoration(
                            labelText: 'Bank Name, Account Number & Swift/Routing',
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isUnlocked ? const Color(0xFF1877F2) : Colors.grey.shade400,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: (!isUnlocked || _submitting) ? null : _requestPayout,
                          child: Text(isUnlocked ? 'Withdraw to Bank' : 'Locked Below \$10.00'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
