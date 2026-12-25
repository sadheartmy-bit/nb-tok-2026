import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final _supabase = Supabase.instance.client;
  double _purchaseBalance = 0.0;
  double _cashBalance = 0.0; // Converted USD ready to withdraw
  int _liveDiamonds = 0; // Unconverted received diamonds
  bool _loading = true;
  int _selectedPkgIndex = 3;
  String _selectedRegion = 'nepal';

  static const List<Map<String, dynamic>> _packages = [
    {'icon': '🌱', 'diamonds': 1, 'usd': 0.02, 'npr': 3},
    {'icon': '🍀', 'diamonds': 5, 'usd': 0.10, 'npr': 14},
    {'icon': '🌿', 'diamonds': 10, 'usd': 0.20, 'npr': 27},
    {'icon': '💎', 'diamonds': 25, 'usd': 0.50, 'npr': 68},
    {'icon': '✨', 'diamonds': 50, 'usd': 1.00, 'npr': 135},
    {'icon': '🌟', 'diamonds': 100, 'usd': 2.00, 'npr': 270},
    {'icon': '💫', 'diamonds': 250, 'usd': 5.00, 'npr': 675},
    {'icon': '🔥', 'diamonds': 500, 'usd': 10.00, 'npr': 1350},
    {'icon': '⚡', 'diamonds': 750, 'usd': 15.00, 'npr': 2025},
    {'icon': '🎯', 'diamonds': 1000, 'usd': 20.00, 'npr': 2700},
    {'icon': '🏅', 'diamonds': 1500, 'usd': 30.00, 'npr': 4050},
    {'icon': '🎖️', 'diamonds': 2500, 'usd': 50.00, 'npr': 6750},
    {'icon': '👑', 'diamonds': 5000, 'usd': 100.00, 'npr': 13500},
    {'icon': '🚀', 'diamonds': 10000, 'usd': 200.00, 'npr': 27000},
    {'icon': '🌍', 'diamonds': 25000, 'usd': 500.00, 'npr': 67500},
    {'icon': '🏆', 'diamonds': 50000, 'usd': 1000.00, 'npr': 135000},
    {'icon': '💠', 'diamonds': 75000, 'usd': 1500.00, 'npr': 202500},
    {'icon': '🌌', 'diamonds': 100000, 'usd': 2000.00, 'npr': 270000},
  ];

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  Future<void> _loadWallet() async {
    try {
      final email = _supabase.auth.currentUser?.email;
      if (email != null) {
        final res = await _supabase
            .from('wallets')
            .select()
            .eq('user_email', email)
            .maybeSingle();
        final double earnedUsd =
            double.tryParse((res?['earned_diamonds'] ?? 0).toString()) ?? 0.0;
        if (mounted) {
          setState(() {
            _purchaseBalance =
                double.tryParse((res?['balance'] ?? 0).toString()) ?? 0.0;
            _cashBalance = earnedUsd;
            _liveDiamonds = (earnedUsd / 0.01).round();
            _loading = false;
          });
        }
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _convertDiamondsToCash() async {
    if (_liveDiamonds < 1000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Reach 1,000 Diamonds (\$10.00) to convert into cash.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    final double convertedUsd = _liveDiamonds * 0.01;
    setState(() {
      _cashBalance = convertedUsd;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Converted $_liveDiamonds Diamonds into \$${convertedUsd.toStringAsFixed(2)} USD!',
        ),
        backgroundColor: Colors.green,
      ),
    );
  }
  void _openWithdrawFormSheet() {
    if (_cashBalance < 100.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Minimum \$100.00 USD (10,000 Diamonds) required to withdraw.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    String payoutCountry = 'Nepal';
    String payoutMethod = 'Nepal Bank Transfer';
    final nameCtrl = TextEditingController();
    final accountCtrl = TextEditingController();
    final bankOrCardCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Withdraw \$${_cashBalance.toStringAsFixed(2)} USD',
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: payoutCountry,
                  decoration: const InputDecoration(
                    labelText: 'Select Country / Region',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Nepal', child: Text('🇳🇵 Nepal (NPR)')),
                    DropdownMenuItem(
                        value: 'All Countries',
                        child: Text('🌍 All Countries (International USD)')),
                  ],
                  onChanged: (val) {
                    setModalState(() {
                      payoutCountry = val ?? 'Nepal';
                      payoutMethod = payoutCountry == 'Nepal'
                          ? 'Nepal Bank Transfer'
                          : 'Visa / Mastercard';
                    });
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: payoutMethod,
                  decoration: const InputDecoration(
                    labelText: 'Select Payout Method',
                    border: OutlineInputBorder(),
                  ),
                  items: payoutCountry == 'Nepal'
                      ? const [
                          DropdownMenuItem(
                              value: 'Nepal Bank Transfer',
                              child: Text('Nepal Bank (Nabil, NIC Asia, Global IME, RBB, etc.)')),
                          DropdownMenuItem(
                              value: 'eSewa Wallet', child: Text('eSewa Mobile Wallet')),
                          DropdownMenuItem(
                              value: 'Khalti Wallet', child: Text('Khalti Digital Wallet')),
                        ]
                      : const [
                          DropdownMenuItem(
                              value: 'Visa / Mastercard',
                              child: Text('Visa / Mastercard (Global Card)')),
                          DropdownMenuItem(
                              value: 'International Bank SWIFT',
                              child: Text('International Bank (IBAN / SWIFT)')),
                          DropdownMenuItem(
                              value: 'PayPal Global', child: Text('PayPal Account')),
                        ],
                  onChanged: (val) =>
                      setModalState(() => payoutMethod = val ?? payoutMethod),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Account / Card Holder Full Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: bankOrCardCtrl,
                  decoration: InputDecoration(
                    labelText: payoutCountry == 'Nepal'
                        ? 'Bank Name (e.g. Nabil Bank) or Wallet'
                        : 'Bank Name / Card Type / SWIFT Code',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: accountCtrl,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: payoutMethod.contains('Visa')
                        ? '16-Digit Visa / Mastercard Number'
                        : payoutMethod.contains('PayPal')
                            ? 'PayPal Email Address'
                            : 'Bank Account / eSewa / Khalti Number',
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty ||
                          accountCtrl.text.trim().isEmpty) {
                        return;
                      }
                      final email = _supabase.auth.currentUser?.email ?? '';
                      await _supabase.from('withdrawal_requests').insert({
                        'user_email': email,
                        'amount_usd': _cashBalance,
                        'method':
                            '$payoutCountry - $payoutMethod (${bankOrCardCtrl.text.trim()}: ${accountCtrl.text.trim()})',
                        'status': 'pending',
                      });
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                                'Withdrawal request submitted! Payout arrives within 24–48 hours.'),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    },
                    child: const Text(
                      'Submit Withdrawal Request',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _startBuyGateway(String methodName) {
    final pkg = _packages[_selectedPkgIndex];
    final int diamonds = pkg['diamonds'] as int;
    final String price = _selectedRegion == 'nepal'
        ? 'NPR ${pkg['npr']}'
        : '\$${(pkg['usd'] as double).toStringAsFixed(2)} USD';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(methodName),
        content: Text(
          'Buy $diamonds Green Diamonds for $price.\n\nMerchant gateway is ready and activates live once official API keys are connected.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double convertProgress = (_liveDiamonds / 1000).clamp(0.0, 1.0);
    final double withdrawProgress = (_cashBalance / 100.0).clamp(0.0, 1.0);
    final String badgeTitle = _liveDiamonds >= 10000
        ? '👑 Diamond Legend'
        : _liveDiamonds >= 1000
            ? '💎 Verified Star Creator'
            : '🌱 Rising Creator';

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        title: const Text('Creator Diamond Wallet',
            style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0D47A1), Color(0xFF1877F2)],
                    ),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.amber.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.amberAccent),
                            ),
                            child: Text(
                              badgeTitle,
                              style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12),
                            ),
                          ),
                          Text(
                            'Wallet: \$${_purchaseBalance.toStringAsFixed(2)}',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          const Icon(Icons.diamond,
                              color: Colors.greenAccent, size: 34),
                          const SizedBox(width: 8),
                          Text(
                            '$_liveDiamonds Diamonds',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Value: \$${(_liveDiamonds * 0.01).toStringAsFixed(2)} USD  (1,000 💎 = \$10.00)',
                        style: const TextStyle(
                            color: Colors.greenAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: convertProgress,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(8),
                        backgroundColor: Colors.white24,
                        color: Colors.greenAccent,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Convert Goal: $_liveDiamonds / 1,000 Diamonds',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 11.5),
                      ),
                      const SizedBox(height: 12),
                      const Divider(color: Colors.white24),
                      Text(
                        'Withdrawable Cash: \$${_cashBalance.toStringAsFixed(2)} / \$100.00 USD',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 14),
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: withdrawProgress,
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(8),
                        backgroundColor: Colors.white24,
                        color: Colors.amberAccent,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _liveDiamonds >= 1000
                                    ? Colors.amber
                                    : Colors.white24,
                                foregroundColor: _liveDiamonds >= 1000
                                    ? Colors.black
                                    : Colors.white,
                              ),
                              onPressed: _convertDiamondsToCash,
                              child: const Text('Convert Diamonds',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _cashBalance >= 100.0
                                    ? Colors.green
                                    : Colors.white24,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: _openWithdrawFormSheet,
                              child: const Text('Withdraw (\$100+)',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('🇳🇵 Nepal (NPR)')),
                        selected: _selectedRegion == 'nepal',
                        onSelected: (_) =>
                            setState(() => _selectedRegion = 'nepal'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ChoiceChip(
                        label: const Center(child: Text('🌍 Global (USD)')),
                        selected: _selectedRegion == 'global',
                        onSelected: (_) =>
                            setState(() => _selectedRegion = 'global'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Buy Green Diamonds (18 Packages)',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 8),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _packages.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.0,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemBuilder: (_, i) {
                    final pkg = _packages[i];
                    final selected = i == _selectedPkgIndex;
                    final priceLabel = _selectedRegion == 'nepal'
                        ? 'रु ${pkg['npr']}'
                        : '\$${(pkg['usd'] as double).toStringAsFixed(2)}';
                    return InkWell(
                      onTap: () => setState(() => _selectedPkgIndex = i),
                      child: Container(
                        decoration: BoxDecoration(
                          color:
                              selected ? const Color(0xFFE8F5E9) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                selected ? Colors.green : Colors.grey.shade300,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(pkg['icon'].toString(),
                                style: const TextStyle(fontSize: 22)),
                            Text('${pkg['diamonds']} 💎',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13)),
                            Text(priceLabel,
                                style: TextStyle(
                                    color: Colors.grey.shade700, fontSize: 12)),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                if (_selectedRegion == 'nepal') ...[
                  _payTile('eSewa Mobile Wallet', 'Instant NPR payment',
                      Colors.green, Icons.account_balance_wallet),
                  _payTile('Khalti Digital Wallet', 'Wallet & Mobile Banking',
                      Colors.purple, Icons.wallet),
                  _payTile(
                      'ConnectIPS (All Nepal Banks)',
                      'Nabil, NIC Asia, Global IME, RBB & all banks',
                      Colors.blue,
                      Icons.account_balance),
                ] else ...[
                  _payTile('Google Play Billing', 'Official In-App Purchase',
                      Colors.teal, Icons.shop),
                  _payTile('Visa / Mastercard (Stripe)',
                      'Global Debit & Credit Cards', const Color(0xFF1877F2),
                      Icons.credit_card),
                ],
              ],
            ),
    );
  }

  Widget _payTile(String title, String sub, Color color, IconData icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => _startBuyGateway(title),
      ),
    );
  }
}
