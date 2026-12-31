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
      duration: const Duration(milliseconds: 2400),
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
          scale: Tween<double>(begin: 0.90, end: 1.18).animate(
            CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
          ),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFFF8E1),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFB300).withOpacity(0.55),
                  blurRadius: 10,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(
                  Icons.diamond_rounded,
                  color: _isSent
                      ? const Color(0xFFFF6F00)
                      : const Color(0xFFFFB300),
                  size: 21,
                ),
                const Positioned(
                  top: -3,
                  right: -3,
                  child: Icon(
                    Icons.auto_awesome,
                    size: 10,
                    color: Color(0xFFFFD54F),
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

  // 30 Golden Premium NB Tok Valued Diamonds ($0.1 = 3 Diamonds rate)
  final List<Map<String, dynamic>> _giftItems = const [
    {'name': 'Golden Spark', 'diamonds': 3, 'usd': '\$0.1', 'sku': 'nbtok_gem_3'},
    {'name': 'Sweet Star', 'diamonds': 6, 'usd': '\$0.2', 'sku': 'nbtok_gem_6'},
    {'name': 'Golden Rose', 'diamonds': 9, 'usd': '\$0.3', 'sku': 'nbtok_gem_9'},
    {'name': 'Lucky Coin', 'diamonds': 12, 'usd': '\$0.4', 'sku': 'nbtok_gem_12'},
    {'name': 'Sun Gem', 'diamonds': 15, 'usd': '\$0.5', 'sku': 'nbtok_gem_15'},
    {'name': 'Love Heart', 'diamonds': 18, 'usd': '\$0.6', 'sku': 'nbtok_gem_18'},
    {'name': 'Golden Bell', 'diamonds': 24, 'usd': '\$0.8', 'sku': 'nbtok_gem_24'},
    {'name': 'Royal Crown', 'diamonds': 30, 'usd': '\$1', 'sku': 'nbtok_gem_30'},
    {'name': 'Fireworks', 'diamonds': 36, 'usd': '\$1.2', 'sku': 'nbtok_gem_36'},
    {'name': 'Golden Wings', 'diamonds': 45, 'usd': '\$1.5', 'sku': 'nbtok_gem_45'},
    {'name': 'Magic Lamp', 'diamonds': 54, 'usd': '\$1.8', 'sku': 'nbtok_gem_54'},
    {'name': 'Diamond Ring', 'diamonds': 60, 'usd': '\$2', 'sku': 'nbtok_gem_60'},
    {'name': 'Golden Trophy', 'diamonds': 75, 'usd': '\$2.5', 'sku': 'nbtok_gem_75'},
    {'name': 'Shooting Star', 'diamonds': 90, 'usd': '\$3', 'sku': 'nbtok_gem_90'},
    {'name': 'Dubai Pearl', 'diamonds': 105, 'usd': '\$3.5', 'sku': 'nbtok_gem_105'},
    {'name': 'Everest Gem', 'diamonds': 120, 'usd': '\$4', 'sku': 'nbtok_gem_120'},
    {'name': 'Golden Lion', 'diamonds': 150, 'usd': '\$5', 'sku': 'nbtok_gem_150'},
    {'name': 'Golden Eagle', 'diamonds': 180, 'usd': '\$6', 'sku': 'nbtok_gem_180'},
    {'name': 'Luxury Yacht', 'diamonds': 225, 'usd': '\$7.5', 'sku': 'nbtok_gem_225'},
    {'name': 'Sports Car', 'diamonds': 270, 'usd': '\$9', 'sku': 'nbtok_gem_270'},
    {'name': 'Royal Falcon', 'diamonds': 300, 'usd': '\$10', 'sku': 'nbtok_gem_300'},
    {'name': 'Golden Palace', 'diamonds': 450, 'usd': '\$15', 'sku': 'nbtok_gem_450'},
    {'name': 'Private Jet', 'diamonds': 600, 'usd': '\$20', 'sku': 'nbtok_gem_600'},
    {'name': 'Diamond Dragon', 'diamonds': 900, 'usd': '\$30', 'sku': 'nbtok_gem_900'},
    {'name': 'Burj Tower', 'diamonds': 1200, 'usd': '\$40', 'sku': 'nbtok_gem_1200'},
    {'name': 'Golden Sun', 'diamonds': 1500, 'usd': '\$50', 'sku': 'nbtok_gem_1500'},
    {'name': 'Golden Planet', 'diamonds': 2250, 'usd': '\$75', 'sku': 'nbtok_gem_2250'},
    {'name': 'Galaxy King', 'diamonds': 3000, 'usd': '\$100', 'sku': 'nbtok_gem_3000'},
    {'name': 'Universe Crown', 'diamonds': 4500, 'usd': '\$150', 'sku': 'nbtok_gem_4500'},
    {'name': 'NB Global Legend', 'diamonds': 9000, 'usd': '\$300', 'sku': 'nbtok_gem_9000'},
  ];

  int _selectedIndex = 0;
  bool _sending = false;
  String _savedCard = '';
  late int _currentBal;

  @override
  void initState() {
    super.initState();
    _currentBal = widget.availableDiamonds;
    _glowCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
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

  Future<void> _openWalletStore() async {
    final added = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BuyDiamondsSheet(autoSendMode: false),
    );
    if (added != null && added > 0 && mounted) {
      setState(() => _currentBal += added);
      await _loadSavedCard();
    }
  }

  Future<void> _sendSelectedGift() async {
    if (_sending) return;
    final gift = _giftItems[_selectedIndex];
    final int needed = gift['diamonds'] as int;

    // Strict check: Only verified real purchase adds diamonds
    if (_currentBal < needed) {
      final bought = await showModalBottomSheet<int>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => BuyDiamondsSheet(
          autoSendMode: true,
          requiredDiamonds: needed - _currentBal,
        ),
      );
      if (bought == null || bought <= 0) return;
      _currentBal += bought;
      await _loadSavedCard();
    }

    if (_currentBal < needed) return;

    final user = _supabase.auth.currentUser;
    if (user == null) return;
    setState(() => _sending = true);

    try {
      final int remaining = _currentBal - needed;
      await _supabase
          .from('profiles')
          .update({'diamonds': remaining})
          .eq('id', user.id);

      // 30% Creator Share / 70% Owner Share
      if (widget.creatorId.isNotEmpty && widget.creatorId != user.id) {
        final creator = await _supabase
            .from('profiles')
            .select('diamonds')
            .eq('id', widget.creatorId)
            .maybeSingle();
        final int creatorBal = (creator?['diamonds'] ?? 0) as int;
        final int creatorShare = (needed * 0.30).ceil();
        await _supabase
            .from('profiles')
            .update({'diamonds': creatorBal + creatorShare})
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
    final bool hasBalance = _currentBal >= needed;
    final bool hasSavedCard = _savedCard.isNotEmpty;

    String mainBtnLabel;
    if (_sending) {
      mainBtnLabel = 'Sending...';
    } else if (hasBalance) {
      mainBtnLabel = 'Send ${selectedGift['name']} ($needed Diamonds)';
    } else if (hasSavedCard) {
      mainBtnLabel =
          '1-Tap Instant Buy & Send (${selectedGift['usd']})';
    } else {
      mainBtnLabel =
          'Add Card & Send (${selectedGift['usd']})';
    }

    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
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
                scale: Tween<double>(begin: 0.92, end: 1.15).animate(_glowCtrl),
                child: const Icon(
                  Icons.diamond_rounded,
                  color: Color(0xFFFFD54F),
                  size: 28,
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'NB Tok Valued Vault',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFD54F),
                  ),
                ),
              ),
              GestureDetector(
                onTap: _openWalletStore,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFB300).withOpacity(0.22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFFB300)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$_currentBal 💎',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFFD54F),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '+ Buy',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              hasSavedCard
                  ? '1-Tap Card Ready: $_savedCard'
                  : 'No card connected yet • Tap "+ Buy" or send to connect card',
              style: TextStyle(
                fontSize: 12,
                color: hasSavedCard
                    ? const Color(0xFF81C784)
                    : const Color(0xFFFFD54F),
              ),
            ),
          ),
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
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ScaleTransition(
                          scale: Tween<double>(begin: 0.92, end: 1.12)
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
                          '${item['diamonds']} 💎 (${item['usd']})',
                          style: TextStyle(
                            fontSize: 10.5,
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
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
              onPressed: _sending ? null : _sendSelectedGift,
              child: Text(
                mainBtnLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BuyDiamondsSheet extends StatefulWidget {
  final bool autoSendMode;
  final int requiredDiamonds;

  const BuyDiamondsSheet({
    super.key,
    this.autoSendMode = false,
    this.requiredDiamonds = 0,
  });

  @override
  State<BuyDiamondsSheet> createState() => _BuyDiamondsSheetState();
}

class _BuyDiamondsSheetState extends State<BuyDiamondsSheet> {
  final _supabase = Supabase.instance.client;
  final _cardCtrl = TextEditingController();
  final _countryCtrl = TextEditingController();

  String _cardType = 'Visa / Dollar Card (Worldwide)';
  String _savedCardSummary = '';
  int _selectedPackIndex = 0;
  bool _showCardForm = true;
  bool _buying = false;
  bool _saveCardForFuture = true;

  // Rate: $0.1 = 3 Diamonds up to $300 = 9,000 Diamonds
  final List<Map<String, dynamic>> _packs = const [
    {'diamonds': 3, 'usd': 0.1, 'label': '\$0.1', 'sku': 'nbtok_gem_3'},
    {'diamonds': 6, 'usd': 0.2, 'label': '\$0.2', 'sku': 'nbtok_gem_6'},
    {'diamonds': 9, 'usd': 0.3, 'label': '\$0.3', 'sku': 'nbtok_gem_9'},
    {'diamonds': 12, 'usd': 0.4, 'label': '\$0.4', 'sku': 'nbtok_gem_12'},
    {'diamonds': 15, 'usd': 0.5, 'label': '\$0.5', 'sku': 'nbtok_gem_15'},
    {'diamonds': 30, 'usd': 1.0, 'label': '\$1', 'sku': 'nbtok_gem_30'},
    {'diamonds': 60, 'usd': 2.0, 'label': '\$2', 'sku': 'nbtok_gem_60'},
    {'diamonds': 150, 'usd': 5.0, 'label': '\$5', 'sku': 'nbtok_gem_150'},
    {'diamonds': 300, 'usd': 10.0, 'label': '\$10', 'sku': 'nbtok_gem_300'},
    {'diamonds': 600, 'usd': 20.0, 'label': '\$20', 'sku': 'nbtok_gem_600'},
    {'diamonds': 1500, 'usd': 50.0, 'label': '\$50', 'sku': 'nbtok_gem_1500'},
    {'diamonds': 3000, 'usd': 100.0, 'label': '\$100', 'sku': 'nbtok_gem_3000'},
    {'diamonds': 6000, 'usd': 200.0, 'label': '\$200', 'sku': 'nbtok_gem_6000'},
    {'diamonds': 9000, 'usd': 300.0, 'label': '\$300', 'sku': 'nbtok_gem_9000'},
  ];

  @override
  void initState() {
    super.initState();
    if (widget.requiredDiamonds > 0) {
      final idx = _packs.indexWhere(
        (p) => (p['diamonds'] as int) >= widget.requiredDiamonds,
      );
      if (idx != -1) _selectedPackIndex = idx;
    }
    _loadSavedCard();
  }

  Future<void> _loadSavedCard() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('nb_saved_payment') ?? '';
    if (!mounted) return;
    setState(() {
      _savedCardSummary = saved;
      _showCardForm = saved.isEmpty;
    });
  }

  @override
  void dispose() {
    _cardCtrl.dispose();
    _countryCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmAndBuy() async {
    final user = _supabase.auth.currentUser;
    if (user == null) return;

    if (_showCardForm) {
      final raw = _cardCtrl.text.trim().replaceAll(' ', '');
      final country = _countryCtrl.text.trim();
      if (raw.length < 12 || country.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please enter your Country and valid 16-digit Card Number'),
          ),
        );
        return;
      }
      if (_saveCardForFuture) {
        final last4 = raw.substring(raw.length - 4);
        final prefs = await SharedPreferences.getInstance();
        final summary = '$_cardType ($country) ••••$last4';
        await prefs.setString('nb_saved_payment', summary);
        _savedCardSummary = summary;
      }
    }

    final pack = _packs[_selectedPackIndex];
    final int addDiamonds = pack['diamonds'] as int;
    final String priceLabel = pack['label'] as String;

    setState(() => _buying = true);
    try {
      // Strict Server Verification via verify-payment Edge Function
      // No free/demo diamonds allowed unless payment gateway confirms success
      final verifyRes = await _supabase.functions.invoke(
        'verify-payment',
        body: {
          'user_id': user.id,
          'product_id': pack['sku'],
          'diamonds': addDiamonds,
          'amount_usd': pack['usd'],
          'payment_method': _savedCardSummary,
        },
      );

      final data = verifyRes.data;
      final bool isVerified = (data is Map && data['verified'] == true);

      if (!isVerified) {
        if (mounted) {
          setState(() => _buying = false);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              backgroundColor: Colors.redAccent,
              content: Text(
                'Payment not verified yet. Complete Google Play Billing checkout to add Diamonds.',
              ),
            ),
          );
        }
        return;
      }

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

      if (mounted) {
        Navigator.pop(context, addDiamonds);
        if (!widget.autoSendMode) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: const Color(0xFFFF8F00),
              content: Text(
                'Verified! Added $addDiamonds Diamonds ($priceLabel). Total: $updatedTotal',
              ),
            ),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _buying = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Colors.redAccent,
            content: Text(
              'Payment verification required via Google Play Billing. No free diamonds added.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selectedPack = _packs[_selectedPackIndex];

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        MediaQuery.of(context).viewInsets.bottom + 22,
      ),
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
                const Icon(Icons.diamond_rounded, color: Color(0xFFFFD54F), size: 24),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'NB Tok Valued Vault • Diamond Store',
                    style: TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFFFD54F),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context, 0),
                  icon: const Icon(Icons.close, color: Colors.white70),
                ),
              ],
            ),
            const Text(
              'Select Diamonds (\$0.1 = 3 Diamonds up to \$300 = 9,000 Diamonds):',
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _packs.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.65,
              ),
              itemBuilder: (_, i) {
                final selected = i == _selectedPackIndex;
                return GestureDetector(
                  onTap: () => setState(() => _selectedPackIndex = i),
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
                        Text(
                          '${_packs[i]['diamonds']} 💎',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                            color: selected ? Colors.black : Colors.white,
                          ),
                        ),
                        Text(
                          _packs[i]['label'] as String,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: selected
                                ? Colors.black87
                                : const Color(0xFFFFD54F),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            if (!_showCardForm && _savedCardSummary.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF2E2410),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF81C784)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.credit_score_rounded, color: Color(0xFF81C784)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Card Connected: $_savedCardSummary',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _showCardForm = true),
                      child: const Text(
                        'Change',
                        style: TextStyle(color: Color(0xFFFFD54F)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ] else ...[
              DropdownButtonFormField<String>(
                value: _cardType,
                dropdownColor: const Color(0xFF2E2410),
                style: const TextStyle(color: Colors.white, fontSize: 13.5),
                decoration: InputDecoration(
                  labelText: 'International Card / Google Play Method',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Color(0xFFFFB300)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'Visa / Dollar Card (Worldwide)',
                    child: Text('Visa Card / Dollar Card (Nepal & Global)'),
                  ),
                  DropdownMenuItem(
                    value: 'Mastercard (Worldwide)',
                    child: Text('Mastercard (International / Dollar Card)'),
                  ),
                  DropdownMenuItem(
                    value: 'Google Pay / Play Billing',
                    child: Text('Google Pay / Play Store Card'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _cardType = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _countryCtrl,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: 'Country (e.g. Nepal, UAE, USA, UK, India)',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Color(0xFFFFB300)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _cardCtrl,
                keyboardType: TextInputType.number,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  labelText: '16-Digit Visa / Mastercard / Dollar Card Number',
                  labelStyle: const TextStyle(color: Color(0xFFFFD54F)),
                  enabledBorder: OutlineInputBorder(
                    borderSide: const BorderSide(color: Color(0xFFFFB300)),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _saveCardForFuture,
                activeColor: const Color(0xFFFFB300),
                checkColor: Colors.black,
                title: const Text(
                  'Save card for future 1-Tap Instant Buy & Send',
                  style: TextStyle(fontSize: 12.5, color: Colors.white),
                ),
                onChanged: (v) => setState(() => _saveCardForFuture = v ?? true),
              ),
            ],
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFB300),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _buying ? null : _confirmAndBuy,
              child: Text(
                _buying
                    ? 'Verifying Payment...'
                    : (widget.autoSendMode
                        ? '1-Tap Pay ${selectedPack['label']} & Send Gift Now'
                        : 'Buy ${selectedPack['diamonds']} Diamonds (${selectedPack['label']})'),
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VipSenderBadge extends StatelessWidget {
  final int totalDiamondsSent;
  const VipSenderBadge({super.key, required this.totalDiamondsSent});

  @override
  Widget build(BuildContext context) {
    if (totalDiamondsSent <= 0) return const SizedBox.shrink();
    String title = 'Diamond Supporter';
    Color color = const Color(0xFF00ACC1);
    if (totalDiamondsSent >= 10000) {
      title = 'NB Tok Legend';
      color = const Color(0xFFD500F9);
    } else if (totalDiamondsSent >= 2500) {
      title = 'VIP Crown Patron';
      color = const Color(0xFFFF6D00);
    } else if (totalDiamondsSent >= 500) {
      title = 'Gold Star Sender';
      color = const Color(0xFFFFB300);
    }
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color),
      ),
      child: Text(
        '💎 $title',
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}
