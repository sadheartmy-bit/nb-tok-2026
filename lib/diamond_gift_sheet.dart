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
      duration: const Duration(milliseconds: 900),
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
        const SnackBar(
            content: Text('You cannot send diamonds to your own post')),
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
          scale: Tween<double>(begin: 0.88, end: 1.24).animate(
            CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
          ),
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFF8E1),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFB300).withOpacity(0.5),
                  blurRadius: 8,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Icon(
              Icons.diamond_rounded,
              color: _isSent
                  ? const Color(0xFFFF6F00)
                  : const Color(0xFFFFB300),
              size: 21,
            ),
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

class _SendDiamondChooserSheetState extends State<SendDiamondChooserSheet>
    with SingleTickerProviderStateMixin {
  final _supabase = Supabase.instance.client;
  late final AnimationController _glowCtrl;

  // 30 Golden Premium NB Tok Valued Diamonds
  final List<Map<String, dynamic>> _giftItems = const [
    {'name': 'Golden Spark', 'diamonds': 1, 'usd': '\$0.1'},
    {'name': 'Sweet Star', 'diamonds': 2, 'usd': '\$0.2'},
    {'name': 'Golden Rose', 'diamonds': 3, 'usd': '\$0.3'},
    {'name': 'Lucky Coin', 'diamonds': 4, 'usd': '\$0.4'},
    {'name': 'Sun Gem', 'diamonds': 5, 'usd': '\$0.5'},
    {'name': 'Love Heart', 'diamonds': 6, 'usd': '\$0.6'},
    {'name': 'Golden Bell', 'diamonds': 8, 'usd': '\$0.8'},
    {'name': 'Royal Crown', 'diamonds': 10, 'usd': '\$1.0'},
    {'name': 'Fireworks', 'diamonds': 12, 'usd': '\$1.2'},
    {'name': 'Golden Wings', 'diamonds': 15, 'usd': '\$1.5'},
    {'name': 'Magic Lamp', 'diamonds': 18, 'usd': '\$1.8'},
    {'name': 'Diamond Ring', 'diamonds': 20, 'usd': '\$2.0'},
    {'name': 'Golden Trophy', 'diamonds': 25, 'usd': '\$2.5'},
    {'name': 'Shooting Star', 'diamonds': 30, 'usd': '\$3.0'},
    {'name': 'Dubai Pearl', 'diamonds': 35, 'usd': '\$3.5'},
    {'name': 'Everest Gem', 'diamonds': 40, 'usd': '\$4.0'},
    {'name': 'Golden Lion', 'diamonds': 50, 'usd': '\$5.0'},
    {'name': 'Golden Eagle', 'diamonds': 60, 'usd': '\$6.0'},
    {'name': 'Luxury Yacht', 'diamonds': 75, 'usd': '\$7.5'},
    {'name': 'Sports Car', 'diamonds': 90, 'usd': '\$9.0'},
    {'name': 'Royal Falcon', 'diamonds': 100, 'usd': '\$10'},
    {'name': 'Golden Palace', 'diamonds': 150, 'usd': '\$15'},
    {'name': 'Private Jet', 'diamonds': 200, 'usd': '\$20'},
    {'name': 'Diamond Dragon', 'diamonds': 300, 'usd': '\$30'},
    {'name': 'Burj Tower', 'diamonds': 400, 'usd': '\$40'},
    {'name': 'Golden Sun', 'diamonds': 500, 'usd': '\$50'},
    {'name': 'Golden Planet', 'diamonds': 750, 'usd': '\$75'},
    {'name': 'Galaxy King', 'diamonds': 1000, 'usd': '\$100'},
    {'name': 'Universe Crown', 'diamonds': 1500, 'usd': '\$150'},
    {'name': 'NB Global Legend', 'diamonds': 2000, 'usd': '\$200'},
  ];

  int _selectedIndex = 1;
  bool _sending = false;
  String _savedCard = '';

  @override
  void initState() {
    super.initState();
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    )..repeat(reverse: true);
    _loadSavedCard();
  }

  @override
  void dispose() {
    _glowCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadSavedCard() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _savedCard = prefs.getString('nb_saved_payment') ?? '';
    });
  }

  Future<void> _sendSelectedGift() async {
    if (_sending) return;
    final gift = _giftItems[_selectedIndex];
    final int needed = gift['diamonds'] as int;

    if (widget.availableDiamonds < needed) {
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
      final int remaining = widget.availableDiamonds - needed;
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
            .update({'diamonds': creatorBal + needed})
            .eq('id', widget.creatorId);
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFFF8F00),
            content: Text(
              'Sent ${gift['name']} ($needed Diamonds)! Remaining: $remaining',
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
    final selectedGift = _giftItems[_selectedIndex];
    final int needed = selectedGift['diamonds'] as int;
    final bool hasBalance = widget.availableDiamonds >= needed;

    return Container(
      height: MediaQuery.of(context).size.height * 0.68,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F1708), Color(0xFF120D04)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ScaleTransition(
                scale: Tween<double>(begin: 0.9, end: 1.2).animate(_glowCtrl),
                child: const Icon(Icons.diamond_rounded,
                    color: Color(0xFFFFD54F), size: 28),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'NB Tok Valued Diamonds',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFD54F),
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFB300).withOpacity(0.2),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFFFB300)),
                ),
                child: Text(
                  '${widget.availableDiamonds} Diamonds',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFD54F),
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (_savedCard.isNotEmpty) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Saved: $_savedCard',
                style: const TextStyle(
                    fontSize: 12, color: Color(0xFF81C784)),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Expanded(
            child: GridView.builder(
              itemCount: _giftItems.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                childAspectRatio: 0.92,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemBuilder: (_, i) {
                final item = _giftItems[i];
                final selected = i == _selectedIndex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedIndex = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: selected
                            ? [const Color(0xFFFFB300), const Color(0xFFFF6F00)]
                            : [const Color(0xFF2E2410), const Color(0xFF1F1708)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFFFFF59D)
                            : const Color(0xFFFFB300).withOpacity(0.35),
                        width: selected ? 2 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color:
                                    const Color(0xFFFFB300).withOpacity(0.45),
                                blurRadius: 10,
                              ),
                            ]
                          : [],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ScaleTransition(
                          scale: Tween<double>(begin: 0.92, end: 1.15)
                              .animate(_glowCtrl),
                          child: Icon(
                            Icons.diamond_rounded,
                            size: 28,
                            color: selected
                                ? Colors.white
                                : const Color(0xFFFFD54F),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          item['name'] as String,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: selected ? Colors.white : Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${item['diamonds']} (${item['usd']})',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: selected
                                ? const Color(0xFFFFF9C4)
                                : const Color(0xFFFFB300),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB300),
                foregroundColor: Colors.black,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24)),
              ),
              onPressed: _sending ? null : _sendSelectedGift,
              child: Text(
                _sending
                    ? 'Sending...'
                    : (hasBalance
                        ? 'Send ${selectedGift['name']} ($needed Diamonds)'
                        : 'Buy Diamonds (${selectedGift['usd']} & Up)'),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, fontSize: 15),
              ),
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
  int _selectedPackIndex = 1;
  bool _showPaymentStep = false;
  bool _buying = false;
  bool _saveCardForFuture = true;

  final List<Map<String, dynamic>> _packs = const [
    {'diamonds': 1, 'usd': 0.1, 'label': '\$0.1'},
    {'diamonds': 2, 'usd': 0.2, 'label': '\$0.2'},
    {'diamonds': 3, 'usd': 0.3, 'label': '\$0.3'},
    {'diamonds': 4, 'usd': 0.4, 'label': '\$0.4'},
    {'diamonds': 5, 'usd': 0.5, 'label': '\$0.5'},
    {'diamonds': 12, 'usd': 1.0, 'label': '\$1'},
    {'diamonds': 30, 'usd': 2.0, 'label': '\$2'},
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
          '$_paymentMethod (${_countryCtrl.text.trim()} **** $last4)',
        );
      }

      if (mounted) {
        Navigator.pop(context, true);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: const Color(0xFFFF8F00),
            duration: const Duration(seconds: 4),
            content: Text(
              'Payment Successful! $addDiamonds Diamonds ($priceLabel) added. Balance: $updatedTotal',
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
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1F1708), Color(0xFF120D04)],
        ),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.diamond_rounded,
                    color: Color(0xFFFFD54F), size: 24),
                const SizedBox(width: 8),
                const Text(
                  'NB Tok Valued Vault',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFD54F)),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const Text(
              'Select a golden pack (\$0.1 to \$200) and tap Buy Now:',
              style: TextStyle(fontSize: 12, color: Colors.white70),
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
                childAspectRatio: 1.55,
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
                          ? const Color(0xFFFFB300)
                          : const Color(0xFF2E2410),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFFFFF59D)
                            : const Color(0xFFFFB300).withOpacity(0.4),
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.diamond_rounded,
                                size: 15,
                                color: selected
                                    ? Colors.black
                                    : const Color(0xFFFFD54F)),
                            const SizedBox(width: 3),
                            Text(
                              '${_packs[i]['diamonds']}',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: selected
                                      ? Colors.black
                                      : Colors.white),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          _packs[i]['label'] as String,
                          style: TextStyle(
                              color: selected
                                  ? Colors.black87
                                  : const Color(0xFFFFD54F),
                              fontWeight: FontWeight.w600,
                              fontSize: 12),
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
                  backgroundColor: const Color(0xFFFFB300),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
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
                dropdownColor: const Color(0xFF2E2410),
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Global Card / Bank Method',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFFFFB300)),
                      borderRadius: BorderRadius.circular(10)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Visa Card (International)',
                    child: Text('Visa Card (Worldwide)'),
                  ),
                  DropdownMenuItem(
                    value: 'Mastercard (International)',
                    child: Text('Mastercard (Worldwide)'),
                  ),
                  DropdownMenuItem(
                    value: 'Other Card',
                    child: Text('Other Debit / Credit Card'),
                  ),
                  DropdownMenuItem(
                    value: 'Bank Account (IBAN / SWIFT)',
                    child: Text('Bank Account (All Countries)'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _paymentMethod = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _countryCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Your Country (e.g. Nepal, UAE, USA, UK)',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFFFFB300)),
                      borderRadius: BorderRadius.circular(10)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cardOrBankCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: _paymentMethod.contains('Bank')
                      ? 'Bank Account / IBAN Number'
                      : 'Card Number (16 digits)',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                      borderSide: const BorderSide(color: Color(0xFFFFB300)),
                      borderRadius: BorderRadius.circular(10)),
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveCardForFuture,
                activeColor: const Color(0xFFFFB300),
                checkColor: Colors.black,
                title: const Text(
                  'Save card/bank for instant Send & Creator Payouts',
                  style: TextStyle(fontSize: 13, color: Colors.white),
                ),
                onChanged: (v) =>
                    setState(() => _saveCardForFuture = v ?? true),
              ),
              const SizedBox(height: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFB300),
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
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
