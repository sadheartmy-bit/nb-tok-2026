import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class PayoutSetupScreen extends StatefulWidget {
  final double availableBalance;
  const PayoutSetupScreen({super.key, this.availableBalance = 0.0});

  @override
  State<PayoutSetupScreen> createState() => _PayoutSetupScreenState();
}

class _PayoutSetupScreenState extends State<PayoutSetupScreen> {
  final _supabase = Supabase.instance.client;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;

  Map<String, dynamic>? _savedMethod;
  List<Map<String, dynamic>> _myWithdrawals = [];
  List<Map<String, dynamic>> _allOwnerRequests = [];

  String _country = 'Nepal';
  String _methodType = 'bank';
  String _selectedBank = 'NIC Asia Bank';
  final _holderController = TextEditingController();
  final _accountController = TextEditingController();
  final _swiftBranchController = TextEditingController();
  final _amountController = TextEditingController();

  static const String _ownerEmail = 'sadheartmy@gmail.com';

  final List<String> _nepalBanks = [
    'NIC Asia Bank',
    'Global IME Bank',
    'Nabil Bank',
    'Prabhu Bank',
    'Rastriya Banijya Bank',
    'Nepal Investment Mega Bank',
    'Siddhartha Bank',
    'Sanima Bank',
    'Himalayan Bank',
    'Citizens Bank International',
    'Kumari Bank',
    'Laxmi Sunrise Bank',
    'Machhapuchchhre Bank',
    'NMB Bank',
    'Agricultural Development Bank',
  ];

  bool get _isOwner =>
      (_supabase.auth.currentUser?.email ?? '').toLowerCase() == _ownerEmail;

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  @override
  void dispose() {
    _holderController.dispose();
    _accountController.dispose();
    _swiftBranchController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      if (mounted) setState(() => _isLoading = false);
      return;
    }

    try {
      final methodRes = await _supabase
          .from('payout_methods')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      final withdrawRes = await _supabase
          .from('withdrawal_requests')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      List<Map<String, dynamic>> ownerList = [];
      if (_isOwner) {
        final allRes = await _supabase
            .from('withdrawal_requests')
            .select()
            .order('created_at', ascending: false);
        ownerList = List<Map<String, dynamic>>.from(allRes);
      }

      if (mounted) {
        setState(() {
          _savedMethod = methodRes;
          _myWithdrawals = List<Map<String, dynamic>>.from(withdrawRes);
          _allOwnerRequests = ownerList;
          if (_savedMethod != null) {
            _country = (_savedMethod!['country'] ?? 'Nepal').toString();
            _methodType = (_savedMethod!['method_type'] ?? 'bank').toString();
            final bName = (_savedMethod!['bank_name'] ?? '').toString();
            if (_nepalBanks.contains(bName)) _selectedBank = bName;
            _holderController.text =
                (_savedMethod!['account_holder_name'] ?? '').toString();
            _accountController.text =
                (_savedMethod!['account_number'] ?? '').toString();
            _swiftBranchController.text =
                (_savedMethod!['swift_or_branch'] ?? '').toString();
          } else {
            _isEditing = true;
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isEditing = true;
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _savePayoutMethod() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    final holder = _holderController.text.trim();
    final accNum = _accountController.text.trim();
    final extra = _swiftBranchController.text.trim();

    if (holder.isEmpty || accNum.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter Account Holder Name and Account Number.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      String bankLabel = _selectedBank;
      if (_methodType == 'esewa') bankLabel = 'eSewa Wallet';
      if (_methodType == 'khalti') bankLabel = 'Khalti Wallet';
      if (_methodType == 'international_bank') {
        bankLabel = extra.isNotEmpty ? extra : 'International Bank (SWIFT)';
      }

      final payload = {
        'user_id': user.id,
        'country': _country,
        'method_type': _methodType,
        'bank_name': bankLabel,
        'account_holder_name': holder,
        'account_number': accNum,
        'swift_or_branch': extra,
        'is_verified': true,
        'updated_at': DateTime.now().toIso8601String(),
      };

      await _supabase
          .from('payout_methods')
          .upsert(payload, onConflict: 'user_id');

      if (mounted) {
        setState(() {
          _isEditing = false;
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.green,
            content: Text('Payout method saved permanently!'),
          ),
        );
        _loadAllData();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving payout method: $e')),
        );
      }
    }
  }
  Future<void> _submitWithdrawRequest() async {
    final user = _supabase.auth.currentUser;
    if (user == null || _savedMethod == null) return;

    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    if (amount < 10.0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Minimum withdrawal amount is \$10.00 USD.')),
      );
      return;
    }
    if (widget.availableBalance > 0 && amount > widget.availableBalance) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Insufficient available balance.')),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await _supabase.from('withdrawal_requests').insert({
        'user_id': user.id,
        'amount': amount,
        'currency': 'USD',
        'method_type': _savedMethod!['method_type'],
        'bank_name': _savedMethod!['bank_name'],
        'account_holder_name': _savedMethod!['account_holder_name'],
        'account_number': _savedMethod!['account_number'],
        'swift_or_branch': _savedMethod!['swift_or_branch'],
        'status': 'pending',
      });

      _amountController.clear();
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.green,
            content: Text(
                'Withdrawal request submitted! Payment arrives within 24-48 hours.'),
          ),
        );
        _loadAllData();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not submit request: $e')),
        );
      }
    }
  }

  Future<void> _ownerMarkAsPaid(String requestId) async {
    try {
      await _supabase.from('withdrawal_requests').update({
        'status': 'paid',
        'processed_at': DateTime.now().toIso8601String(),
      }).eq('id', requestId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.green,
            content: Text('Marked as PAID! Creator has been notified.'),
          ),
        );
        _loadAllData();
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _isOwner ? 2 : 1,
      child: Scaffold(
        backgroundColor: const Color(0xFFF0F2F5),
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0.5,
          title: const Text(
            'Payouts & Withdraw',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19),
          ),
          bottom: _isOwner
              ? const TabBar(
                  labelColor: Color(0xFF1877F2),
                  unselectedLabelColor: Colors.black54,
                  indicatorColor: Color(0xFF1877F2),
                  tabs: [
                    Tab(text: 'My Payouts'),
                    Tab(text: 'Owner Approvals'),
                  ],
                )
              : null,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _isOwner
                ? TabBarView(
                    children: [
                      _buildCreatorPayoutTab(),
                      _buildOwnerApprovalTab(),
                    ],
                  )
                : _buildCreatorPayoutTab(),
      ),
    );
  }

  Widget _buildCreatorPayoutTab() {
    final hasMethod = _savedMethod != null;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        if (!hasMethod)
          Container(
            margin: const EdgeInsets.only(bottom: 14),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF4E5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.orange.shade300),
            ),
            child: Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.orange.shade800),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Reminder: Add your bank or wallet payout account once so your earnings can be sent smoothly.',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF1877F2), Color(0xFF0D47A1)],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Available Payout Balance',
                style: TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
              const SizedBox(height: 6),
              Text(
                '\$${widget.availableBalance.toStringAsFixed(2)} USD',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Minimum payout: \$10.00 USD',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (hasMethod && !_isEditing)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified, color: Colors.green, size: 22),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Saved Payout Account',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _isEditing = true),
                      child: const Text('Edit'),
                    ),
                  ],
                ),
                const Divider(),
                Text(
                  '${_savedMethod!['bank_name']} (${_savedMethod!['country']})',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text('Holder: ${_savedMethod!['account_holder_name']}'),
                Text('Account / ID: ${_savedMethod!['account_number']}'),
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: (widget.availableBalance / 10.0).clamp(0.0, 1.0),
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(8),
                  backgroundColor: const Color(0xFFE4E6EB),
                  color: widget.availableBalance >= 10.0
                      ? Colors.green
                      : const Color(0xFF1877F2),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.availableBalance >= 10.0
                      ? 'Ready! You can withdraw your full \$${widget.availableBalance.toStringAsFixed(2)} USD now.'
                      : 'Reach \$10.00 USD minimum to unlock 1-tap withdraw (\$${(10.0 - widget.availableBalance).clamp(0.0, 10.0).toStringAsFixed(2)} more needed).',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: widget.availableBalance >= 10.0
                        ? Colors.green.shade700
                        : Colors.black54,
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: (_isSaving || widget.availableBalance < 10.0)
                        ? null
                        : () {
                            _amountController.text =
                                widget.availableBalance.toStringAsFixed(2);
                            _submitWithdrawRequest();
                          },
                    icon: const Icon(Icons.account_balance_wallet),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.grey.shade300,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    label: _isSaving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : Text(
                            widget.availableBalance >= 10.0
                                ? 'Withdraw Full Balance (\$${widget.availableBalance.toStringAsFixed(2)})'
                                : 'Minimum \$10.00 Required',
                            style: const TextStyle(
                                fontSize: 15.5, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Permanent Payout Setup',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Set up once to receive your earnings automatically.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  value: _country,
                  decoration: InputDecoration(
                    labelText: 'Country / Region',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Nepal', child: Text('Nepal')),
                    DropdownMenuItem(
                        value: 'UAE / Global',
                        child: Text('UAE / International')),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      _country = val;
                      _methodType =
                          val == 'Nepal' ? 'bank' : 'international_bank';
                    });
                  },
                ),
                const SizedBox(height: 12),
                if (_country == 'Nepal') ...[
                  DropdownButtonFormField<String>(
                    value: _methodType,
                    decoration: InputDecoration(
                      labelText: 'Payout Method',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'bank', child: Text('Nepali Bank Account')),
                      DropdownMenuItem(value: 'esewa', child: Text('eSewa')),
                      DropdownMenuItem(value: 'khalti', child: Text('Khalti')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _methodType = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_methodType == 'bank')
                    DropdownButtonFormField<String>(
                      value: _selectedBank,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Select Bank',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: _nepalBanks
                          .map(
                              (b) => DropdownMenuItem(value: b, child: Text(b)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedBank = val);
                      },
                    ),
                  if (_methodType == 'bank') const SizedBox(height: 12),
                ],
                TextField(
                  controller: _holderController,
                  decoration: InputDecoration(
                    labelText: 'Account Holder Full Name',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _accountController,
                  decoration: InputDecoration(
                    labelText: _methodType == 'esewa' || _methodType == 'khalti'
                        ? 'Wallet Mobile Number'
                        : (_country == 'Nepal'
                            ? 'Bank Account Number'
                            : 'IBAN / Account Number'),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _swiftBranchController,
                  decoration: InputDecoration(
                    labelText: _country == 'Nepal'
                        ? 'Branch Name (Optional)'
                        : 'Bank Name & SWIFT/BIC Code',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _savePayoutMethod,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1877F2),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isSaving
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            'Save Payout Method',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.bold),
                          ),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        const Text(
          'Withdrawal History',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        if (_myWithdrawals.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No withdrawal requests yet.',
                  style: TextStyle(color: Colors.black54)),
            ),
          )
        else
          ..._myWithdrawals.map((w) {
            final status = (w['status'] ?? 'pending').toString();
            final isPaid = status == 'paid';
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      isPaid ? Colors.green.shade100 : Colors.orange.shade100,
                  child: Icon(
                    isPaid ? Icons.check_circle : Icons.schedule,
                    color: isPaid ? Colors.green : Colors.orange.shade800,
                  ),
                ),
                title: Text(
                  '\$${w['amount']} USD — ${w['bank_name']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('Account: ${w['account_number']}'),
                trailing: Chip(
                  label: Text(
                    status.toUpperCase(),
                    style: TextStyle(
                      color: isPaid
                          ? Colors.green.shade900
                          : Colors.orange.shade900,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                  backgroundColor:
                      isPaid ? Colors.green.shade50 : Colors.orange.shade50,
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildOwnerApprovalTab() {
    if (_allOwnerRequests.isEmpty) {
      return const Center(child: Text('No creator withdrawal requests yet.'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _allOwnerRequests.length,
      itemBuilder: (context, index) {
        final req = _allOwnerRequests[index];
        final isPaid = req['status'] == 'paid';
        final accNum = (req['account_number'] ?? '').toString();

        return Card(
          margin: const EdgeInsets.only(bottom: 12),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '\$${req['amount']} USD — ${req['bank_name']}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Chip(
                      label: Text(
                        (req['status'] ?? 'pending').toString().toUpperCase(),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      backgroundColor: isPaid
                          ? Colors.green.shade100
                          : Colors.orange.shade100,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text('Holder: ${req['account_holder_name']}'),
                Row(
                  children: [
                    Expanded(child: Text('Account: $accNum')),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: accNum));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Account number copied!')),
                        );
                      },
                    ),
                  ],
                ),
                if (!isPaid) ...[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () =>
                          _ownerMarkAsPaid(req['id'].toString()),
                      icon: const Icon(Icons.check),
                      label: const Text('Mark as Paid'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
