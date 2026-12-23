import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'diamond_gift_sheet.dart';

class CreatorWalletScreen extends StatefulWidget {
  const CreatorWalletScreen({super.key});

  @override
  State<CreatorWalletScreen> createState() => _CreatorWalletScreenState();
}

class _CreatorWalletScreenState extends State<CreatorWalletScreen> {
  final _supabase = Supabase.instance.client;
  bool _loading = true;
  bool _converting = false;
  int _diamonds = 0;
  double _usdBalance = 0.0;

  @override
  void initState() {
    super.initState();
    _loadWallet();
  }

  Future<void> _loadWallet() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      final data = await _supabase
          .from('profiles')
          .select('diamonds, usd_balance')
          .eq('id', user.id)
          .maybeSingle();

      if (data != null && mounted) {
        setState(() {
          _diamonds = (data['diamonds'] ?? 0) as int;
          _usdBalance = ((data['usd_balance'] ?? 0) as num).toDouble();
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _convertDiamondsToUsd() async {
    if (_diamonds < 200 || _converting) return;
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    setState(() => _converting = true);
    final int oldDiamonds = _diamonds;
    final double addedUsd = oldDiamonds / 20.0;
    final double newUsd = _usdBalance + addedUsd;

    try {
      await _supabase.from('profiles').update({
        'diamonds': 0,
        'usd_balance': newUsd,
      }).eq('id', user.id);

      if (mounted) {
        setState(() {
          _diamonds = 0;
          _usdBalance = newUsd;
          _converting = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            content: Text(
              'Converted $oldDiamonds Diamonds into \$${addedUsd.toStringAsFixed(2)}! Diamonds reset to 0.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _converting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Conversion failed: $e')),
        );
      }
    }
  }

  void _openWithdrawModal() {
    if (_usdBalance < 10.0) return;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _WithdrawPayoutSheet(
        availableUsd: _usdBalance,
        onSuccess: (withdrawnAmount) {
          setState(() {
            _usdBalance = (_usdBalance - withdrawnAmount).clamp(0.0, 999999.0);
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double diamondUsdValue = _diamonds / 20.0;
    final bool canConvert = _diamonds >= 200;
    final bool canWithdraw = _usdBalance >= 10.0;
    final double progress = (_usdBalance / 10.0).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFFF0F2F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        iconTheme: const IconThemeData(color: Colors.black87),
        title: const Text(
          'Creator Wallet',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final bought = await showModalBottomSheet<bool>(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const BuyDiamondsSheet(),
              );
              if (bought == true) _loadWallet();
            },
            icon: const Icon(Icons.add_circle, color: Color(0xFF1877F2), size: 18),
            label: const Text(
              'Buy Diamonds',
              style: TextStyle(color: Color(0xFF1877F2), fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Color(0xFF1877F2)))
          : RefreshIndicator(
              onRefresh: _loadWallet,
              color: const Color(0xFF1877F2),
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.diamond_rounded, color: Color(0xFF0091EA), size: 28),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_diamonds Diamonds',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Cash Value: \$${diamondUsdValue.toStringAsFixed(2)} (Min 200 💎 = \$10.00)',
                                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canConvert
                                ? const Color(0xFF0091EA)
                                : Colors.grey.shade300,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: (canConvert && !_converting) ? _convertDiamondsToUsd : null,
                          icon: const Icon(Icons.currency_exchange),
                          label: Text(
                            _converting
                                ? 'Converting...'
                                : (canConvert
                                    ? 'Convert $_diamonds Diamonds to \$${diamondUsdValue.toStringAsFixed(2)}'
                                    : 'Need ${200 - _diamonds} More Diamonds to Convert'),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Cash Balance (Ready for Payout)',
                          style: TextStyle(fontSize: 13, color: Colors.black54),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '\$${_usdBalance.toStringAsFixed(2)}',
                          style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(6),
                          backgroundColor: const Color(0xFFF0F2F5),
                          color: canWithdraw ? Colors.green : const Color(0xFF1877F2),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          canWithdraw
                              ? 'Unlocked! Ready to withdraw to Bank or Visa/Mastercard.'
                              : 'Minimum \$10.00 required to withdraw.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: canWithdraw ? Colors.green : Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 14),
                                                ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: canWithdraw
                                ? const Color(0xFF1877F2)
                                : Colors.grey.shade400,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: canWithdraw ? _openWithdrawModal : null,
                          icon: Icon(canWithdraw ? Icons.account_balance : Icons.lock_outline),
                          label: Text(
                            canWithdraw ? 'Withdraw to Bank / Card' : 'Locked Below \$10.00',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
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


class _WithdrawPayoutSheet extends StatefulWidget {
  final double availableUsd;
  final ValueChanged<double> onSuccess;

  const _WithdrawPayoutSheet({
    required this.availableUsd,
    required this.onSuccess,
  });

  @override
  State<_WithdrawPayoutSheet> createState() => _WithdrawPayoutSheetState();
}

class _WithdrawPayoutSheetState extends State<_WithdrawPayoutSheet> {
  final _supabase = Supabase.instance.client;
  final _nameCtrl = TextEditingController();
  final _numberCtrl = TextEditingController();
  final _customBankCtrl = TextEditingController();

  bool _isCardMode = false;
  String _selectedCardType = 'Visa';
  String _selectedCountry = 'Nepal';
  String _selectedBank = 'Nabil Bank Ltd';
  bool _submitting = false;

  static final List<String> _all194Countries = List.of(<String>{
    'Afghanistan', 'Albania', 'Algeria', 'Andorra', 'Angola', 'Antigua and Barbuda',
    'Argentina', 'Armenia', 'Australia', 'Austria', 'Azerbaijan', 'Bahamas',
    'Bahrain', 'Bangladesh', 'Barbados', 'Belarus', 'Belgium', 'Belize', 'Benin',
    'Bhutan', 'Bolivia', 'Bosnia and Herzegovina', 'Botswana', 'Brazil', 'Brunei',
    'Bulgaria', 'Burkina Faso', 'Burundi', 'Cabo Verde', 'Cambodia', 'Cameroon',
    'Canada', 'Central African Republic', 'Chad', 'Chile', 'China', 'Colombia',
    'Comoros', 'Congo', 'Costa Rica', 'Croatia', 'Cuba', 'Cyprus', 'Czechia',
    'Denmark', 'Djibouti', 'Dominica', 'Dominican Republic', 'Ecuador', 'Egypt',
    'El Salvador', 'Equatorial Guinea', 'Eritrea', 'Estonia', 'Eswatini', 'Ethiopia',
    'Fiji', 'Finland', 'France', 'Gabon', 'Gambia', 'Georgia', 'Germany', 'Ghana',
    'Greece', 'Grenada', 'Guatemala', 'Guinea', 'Guinea-Bissau', 'Guyana', 'Haiti',
    'Honduras', 'Hungary', 'Iceland', 'India', 'Indonesia', 'Iran', 'Iraq', 'Ireland',
    'Israel', 'Italy', 'Jamaica', 'Japan', 'Jordan', 'Kazakhstan', 'Kenya', 'Kiribati',
    'Kuwait', 'Kyrgyzstan', 'Laos', 'Latvia', 'Lebanon', 'Lesotho', 'Liberia', 'Libya',
    'Liechtenstein', 'Lithuania', 'Luxembourg', 'Madagascar', 'Malawi', 'Malaysia',
    'Maldives', 'Mali', 'Malta', 'Marshall Islands', 'Mauritania', 'Mauritius',
    'Mexico', 'Micronesia', 'Moldova', 'Monaco', 'Mongolia', 'Montenegro', 'Morocco',
    'Mozambique', 'Myanmar', 'Namibia', 'Nauru', 'Nepal', 'Netherlands', 'New Zealand',
    'Nicaragua', 'Niger', 'Nigeria', 'North Korea', 'North Macedonia', 'Norway', 'Oman',
    'Pakistan', 'Palau', 'Palestine', 'Panama', 'Papua New Guinea', 'Paraguay', 'Peru',
    'Philippines', 'Poland', 'Portugal', 'Qatar', 'Romania', 'Russia', 'Rwanda',
    'Saint Kitts and Nevis', 'Saint Lucia', 'Saint Vincent', 'Samoa', 'San Marino',
    'Sao Tome and Principe', 'Saudi Arabia', 'Senegal', 'Serbia', 'Seychelles',
    'Sierra Leone', 'Singapore', 'Slovakia', 'Slovenia', 'Solomon Islands', 'Somalia',
    'South Africa', 'South Korea', 'South Sudan', 'Spain', 'Sri Lanka', 'Sudan',
    'Suriname', 'Sweden', 'Switzerland', 'Syria', 'Taiwan', 'Tajikistan', 'Tanzania',
    'Thailand', 'Timor-Leste', 'Togo', 'Tonga', 'Trinidad and Tobago', 'Tunisia',
    'Turkey', 'Turkmenistan', 'Tuvalu', 'Uganda', 'Ukraine', 'United Arab Emirates',
    'United Kingdom', 'United States', 'Uruguay', 'Uzbekistan', 'Vanuatu',
    'Vatican City', 'Venezuela', 'Vietnam', 'Yemen', 'Zambia', 'Zimbabwe',
  });

  List<String> _banksForCountry(String country) {
    if (country == 'Nepal') {
      return List.of(<String>{
        'Nabil Bank Ltd', 'NIC Asia Bank', 'Global IME Bank', 'Nepal Investment Mega Bank',
        'Rastriya Banijya Bank', 'Prabhu Bank', 'Siddhartha Bank', 'Everest Bank',
        'Himalayan Bank', 'Sanima Bank', 'Machhapuchchhre Bank', 'Kumari Bank',
        'Laxmi Sunrise Bank', 'Citizens Bank', 'Prime Commercial Bank', 'NMB Bank',
        'Nepal SBI Bank', 'Standard Chartered Nepal', 'Agricultural Development Bank',
      });
    } else if (country == 'United Arab Emirates') {
      return List.of(<String>{
        'Emirates NBD', 'First Abu Dhabi Bank (FAB)', 'Abu Dhabi Commercial Bank (ADCB)',
        'Dubai Islamic Bank', 'Mashreq Bank', 'Mbank (Al Maryah Community Bank)',
        'RAKBANK', 'Commercial Bank of Dubai',
      });
    } else if (country == 'India') {
      return List.of(<String>{
        'State Bank of India (SBI)', 'HDFC Bank', 'ICICI Bank', 'Axis Bank',
        'Punjab National Bank', 'Kotak Mahindra Bank', 'Bank of Baroda',
      });
    } else if (country == 'United States') {
      return List.of(<String>{'JPMorgan Chase', 'Bank of America', 'Wells Fargo', 'Citibank', 'Capital One'});
    } else if (country == 'United Kingdom') {
      return List.of(<String>{'HSBC UK', 'Barclays', 'Lloyds Bank', 'NatWest', 'Monzo'});
    }
    return List.of(<String>{'National / Commercial Bank (Enter Name Below)'});
  }

  Future<void> _submitWithdrawal() async {
    final holder = _nameCtrl.text.trim();
    final accOrCard = _numberCtrl.text.trim();
    if (holder.isEmpty || accOrCard.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter holder name and account/card number')),
      );
      return;
    }

    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _submitting = true);

    final double withdrawAmount = widget.availableUsd;
    final String bankLabel = _selectedBank.contains('Enter Name Below')
        ? _customBankCtrl.text.trim()
        : _selectedBank;
    final String methodDetails = _isCardMode
        ? '$_selectedCardType Card ($accOrCard) - $holder'
        : '$_selectedCountry | $bankLabel ($accOrCard) - $holder';

    try {
      await _supabase.from('payout_requests').insert({
        'user_id': user.id,
        'amount': withdrawAmount,
        'payment_details': methodDetails,
        'source': 'creator_wallet',
      });

      await _supabase
          .from('profiles')
          .update({'usd_balance': 0.0})
          .eq('id', user.id);

      widget.onSuccess(withdrawAmount);
      if (!mounted) return;
      Navigator.pop(context);

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 28),
              SizedBox(width: 8),
              Text('Congratulations!', style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
          content: Text(
            'Your withdrawal of \$${withdrawAmount.toStringAsFixed(2)} has been submitted automatically to:\n\n$methodDetails\n\nDeposit Time: 24–48 hours.\nRemaining Cash Balance: \$0.00 | Diamonds: 0',
          ),
          actions: [
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Withdrawal error: $e')),
        );
      }
    }
  }
  @override
  Widget build(BuildContext context) {
    final banks = _banksForCountry(_selectedCountry);
    if (!banks.contains(_selectedBank)) {
      _selectedBank = banks.first;
    }

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text(
                  'Withdraw Cash Balance',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                Text(
                  '\$${widget.availableUsd.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('🏦 Bank Account')),
                    selected: !_isCardMode,
                    selectedColor: const Color(0xFFE7F3FF),
                    onSelected: (_) => setState(() => _isCardMode = false),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ChoiceChip(
                    label: const Center(child: Text('💳 Visa / Mastercard')),
                    selected: _isCardMode,
                    selectedColor: const Color(0xFFE7F3FF),
                    onSelected: (_) => setState(() => _isCardMode = true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (!_isCardMode) ...[
              DropdownButtonFormField<String>(
                value: _selectedCountry,
                decoration: InputDecoration(
                  labelText: 'Select Country (194 Countries)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: _all194Countries
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedCountry = v ?? 'Nepal'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _selectedBank,
                decoration: InputDecoration(
                  labelText: 'Select Bank (Auto-Loaded)',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: banks
                    .map((b) => DropdownMenuItem(value: b, child: Text(b)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedBank = v ?? banks.first),
              ),
              if (_selectedBank.contains('Enter Name Below')) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _customBankCtrl,
                  decoration: InputDecoration(
                    labelText: 'Enter Your Official Bank Name',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Account Holder Full Name',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _numberCtrl,
                decoration: InputDecoration(
                  labelText: 'Bank Account Number / IBAN',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ] else ...[
              DropdownButtonFormField<String>(
                value: _selectedCardType,
                decoration: InputDecoration(
                  labelText: 'Select Card Network',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
                items: List.of(<String>{'Visa', 'Mastercard'})
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedCardType = v ?? 'Visa'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Cardholder Name',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _numberCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: '16-Digit Card Number',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1877F2),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _submitting ? null : _submitWithdrawal,
              child: Text(
                _submitting
                    ? 'Sending Payout...'
                    : 'Confirm & Withdraw \$${widget.availableUsd.toStringAsFixed(2)}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
