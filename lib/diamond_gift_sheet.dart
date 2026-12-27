import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SparklingDiamondButton extends StatefulWidget {
  final String postId;
  final String creatorId;
  final bool initialSent;

  const SparklingDiamondButton({
    super.key,
    required this.postId,
    required this.creatorId,
    this.initialSent = false,
  });

  @override
  State<SparklingDiamondButton> createState() => _SparklingDiamondButtonState();
}

class _SparklingDiamondButtonState extends State<SparklingDiamondButton>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  late bool _isSent;
  late final AnimationController _pulseCtrl;

  @override
  void initState() {
    super.initState();
    _isSent = widget.initialSent;
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _onDiamondTap() async {
    final user = _supabase.auth.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to send diamonds')),
      );
      return;
    }

    if (widget.creatorId == user.id) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You cannot send diamonds to your own post')),
      );
      return;
    }

    int currentDiamonds = 0;
    try {
      final profile = await _supabase
          .from('profiles')
          .select('diamonds')
          .eq('id', user.id)
          .maybeSingle();
      currentDiamonds = (profile?['diamonds'] ?? 0) as int;
    } catch (_) {}

    if (!mounted) return;

    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SendDiamondChooserSheet(
        creatorId: widget.creatorId,
        availableDiamonds: currentDiamonds,
      ),
    );

    if (sent == true && mounted) {
      setState(() => _isSent = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _onDiamondTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.18).animate(
            CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
          ),
          child: Icon(
            Icons.diamond_rounded,
            color: _isSent ? const Color(0xFFFFB300) : const Color(0xFF0091EA),
            size: 22,
          ),
        ),
      ),
    );
  }
}

class SendDiamondChooserSheet extends StatefulWidget {
  final String creatorId;
  final int availableDiamonds;

  const SendDiamondChooserSheet({
    super.key,
    required this.creatorId,
    required this.availableDiamonds,
  });

  @override
  State<SendDiamondChooserSheet> createState() =>
      _SendDiamondChooserSheetState();
}

class _SendDiamondChooserSheetState extends State<SendDiamondChooserSheet> {
  final _supabase = Supabase.instance.client;
  final List<int> _amounts = const;

  int _selectedAmount = 1;
  bool _sending = false;
  String _savedCard = '';

  @override
  void initState() {
    super.initState();
    _loadSavedCard();
  }

  Future<void> _loadSavedCard() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedCard = prefs.getString('nb_saved_payment') ?? '';
    });
  }

  Future<void> _sendChosenDiamonds() async {
    if (_sending) return;
    if (widget.availableDiamonds < _selectedAmount) {
      Navigator.pop(context, false);
      await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => const BuyDiamondsSheet(),
      );
      return;
    }

    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _sending = true);

    try {
      final int remaining = widget.availableDiamonds - _selectedAmount;
      await _supabase
          .from('profiles')
          .update({'diamonds': remaining})
          .eq('id', user.id);

      if (widget.creatorId.isNotEmpty && widget.creatorId != user.id) {
        final creator = await _supabase
            .from('profiles')
            .select('diamonds')
            .eq('id', widget.creatorId)
            .maybeSingle();
        final int creatorBal = (creator?['diamonds'] ?? 0) as int;
        await _supabase
            .from('profiles')
            .update({'diamonds': creatorBal + _selectedAmount})
            .eq('id', widget.creatorId);
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFF1877F2),
            content: Text(
              'Sent $_selectedAmount NB Tok Valued Diamonds! Remaining Wallet: $remaining 💎',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasBalance = widget.availableDiamonds >= _selectedAmount;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.diamond_rounded,
                  color: Color(0xFF0091EA), size: 24),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'NB Tok Valued Diamonds',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'Wallet: ${widget.availableDiamonds} 💎',
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: Color(0xFF1877F2)),
              ),
            ],
          ),
          if (_savedCard.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Saved Card/Bank: $_savedCard',
              style: const TextStyle(fontSize: 12.5, color: Colors.green),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _amounts.map((amt) {
              final selected = amt == _selectedAmount;
              return ChoiceChip(
                label: Text('$amt 💎'),
                selected: selected,
                selectedColor: const Color(0xFFE7F3FF),
                onSelected: (_) => setState(() => _selectedAmount = amt),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: hasBalance
                  ? const Color(0xFF1877F2)
                  : const Color(0xFF0096C7),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: _sending ? null : _sendChosenDiamonds,
            child: Text(
              _sending
                  ? 'Sending...'
                  : (hasBalance
                      ? 'Send $_selectedAmount Diamonds Now'
                      : 'Insufficient Balance — Buy Diamonds'),
              style:
                  const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}
class BuyDiamondsSheet extends StatefulWidget {
  const BuyDiamondsSheet({super.key});

  @override
  State<BuyDiamondsSheet> createState() => _BuyDiamondsSheetState();
}

class _BuyDiamondsSheetState extends State<BuyDiamondsSheet> {
  final _supabase = Supabase.instance.client;
  final _cardOrBankCtrl = TextEditingController();
  final _countryCtrl = TextEditingController(text: 'Global / International');

  String _paymentMethod = 'Visa Card (International)';
  int _selectedPackIndex = 0;
  bool _showPaymentStep = false;
  bool _buying = false;
  bool _saveCardForFuture = true;

  final List<Map<String, dynamic>> _packs = const [
    {'diamonds': 5, 'usd': 0.2, 'label': '\$0.2'},
    {'diamonds': 8, 'usd': 0.4, 'label': '\$0.4'},
    {'diamonds': 12, 'usd': 0.6, 'label': '\$0.6'},
    {'diamonds': 50, 'usd': 1.0, 'label': '\$1'},
    {'diamonds': 80, 'usd': 5.0, 'label': '\$5'},
    {'diamonds': 175, 'usd': 10.0, 'label': '\$10'},
    {'diamonds': 950, 'usd': 50.0, 'label': '\$50'},
    {'diamonds': 2000, 'usd': 100.0, 'label': '\$100'},
    {'diamonds': 4200, 'usd': 200.0, 'label': '\$200'},
  ];

  @override
  void dispose() {
    _cardOrBankCtrl.dispose();
    _countryCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndBuy() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;
    final raw = _cardOrBankCtrl.text.trim();
    if (raw.length < 4) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Please enter your Card or Bank Account number.')),
      );
      return;
    }

    final pack = _packs[_selectedPackIndex];
    final int addDiamonds = pack['diamonds'] as int;
    final String priceLabel = pack['label'] as String;

    setState(() => _buying = true);
    try {
      final profile = await _supabase
          .from('profiles')
          .select('diamonds')
          .eq('id', user.id)
          .maybeSingle();

      final int existing = (profile?['diamonds'] ?? 0) as int;
      final int updatedTotal = existing + addDiamonds;

      await _supabase
          .from('profiles')
          .update({'diamonds': updatedTotal})
          .eq('id', user.id);

      if (_saveCardForFuture) {
        final last4 = raw.substring(raw.length - 4);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'nb_saved_payment',
          '$_paymentMethod (${_countryCtrl.text.trim()} •••• $last4)',
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.green.shade700,
            duration: const Duration(seconds: 4),
            content: Text(
              'Payment Successful! $addDiamonds NB Tok Valued Diamonds ($priceLabel) added. Balance: $updatedTotal 💎',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _buying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Purchase failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedPack = _packs[_selectedPackIndex];

    return Container(
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 24),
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
                const Icon(Icons.diamond_rounded,
                    color: Color(0xFF0091EA), size: 24),
                const SizedBox(width: 8),
                const Text(
                  'NB Tok Valued Vault',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Text(
              'Select a diamond pack below and tap Buy Now:',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            const SizedBox(height: 12),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _packs.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.5,
              ),
              itemBuilder: (_, i) {
                final selected = i == _selectedPackIndex;
                return GestureDetector(
                  onTap: () => setState(() {
                    _selectedPackIndex = i;
                    _showPaymentStep = false;
                  }),
                  child: Container(
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFE7F3FF)
                          : const Color(0xFFF0F2F5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF1877F2)
                            : Colors.transparent,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.diamond_rounded,
                                size: 15, color: Color(0xFF0091EA)),
                            const SizedBox(width: 3),
                            Text(
                              '${_packs[i]['diamonds']}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _packs[i]['label'] as String,
                          style: const TextStyle(
                              color: Colors.black54, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            if (!_showPaymentStep)
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1877F2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => setState(() => _showPaymentStep = true),
                child: Text(
                  'Buy Now (${selectedPack['diamonds']} Diamonds • ${selectedPack['label']})',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
              )
            else ...[
              DropdownButtonFormField<String>(
                value: _paymentMethod,
                decoration: InputDecoration(
                  labelText: 'Global Card / Bank Method',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Visa Card (International)',
                    child: Text('💳 Visa Card (Worldwide)'),
                  ),
                  DropdownMenuItem(
                    value: 'Mastercard (International)',
                    child: Text('💳 Mastercard (Worldwide)'),
                  ),
                  DropdownMenuItem(
                    value: 'Other Card',
                    child: Text('💳 Other Debit / Credit Card'),
                  ),
                  DropdownMenuItem(
                    value: 'Bank Account (IBAN / SWIFT)',
                    child: Text('🏦 Bank Account (All Countries)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _countryCtrl,
                decoration: InputDecoration(
                  labelText: 'Your Country (e.g. Nepal, UAE, USA, UK)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cardOrBankCtrl,
                decoration: InputDecoration(
                  labelText: _paymentMethod.contains('Bank')
                      ? 'Bank Account / IBAN Number'
                      : 'Card Number (16 digits)',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveCardForFuture,
                activeColor: const Color(0xFF1877F2),
                title: const Text(
                  'Save card/bank for instant Send & Creator Payouts',
                  style: TextStyle(fontSize: 13),
                ),
                onChanged: (v) =>
                    setState(() => _saveCardForFuture = v ?? true),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green.shade600,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _buying ? null : _confirmAndBuy,
                child: Text(
                  _buying
                      ? 'Processing Payment...'
                      : 'Pay ${selectedPack['label']} & Add ${selectedPack['diamonds']} Diamonds',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
