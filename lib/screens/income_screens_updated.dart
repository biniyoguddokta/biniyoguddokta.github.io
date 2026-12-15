import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import 'add_transaction_screen.dart';

/// প্রিমিয়াম আয় (Income) পেজ
/// - শুধু Admin: Add / Edit / Delete
/// - Member: শুধু দেখতে পারবে
class IncomePremiumScreen extends StatefulWidget {
  final String? userRole;

  const IncomePremiumScreen({super.key, this.userRole});

  @override
  State<IncomePremiumScreen> createState() => _IncomePremiumScreenState();
}

class _IncomePremiumScreenState extends State<IncomePremiumScreen> {
  static const Color _navy = Color(0xFF0F2744);
  static const Color _emerald = Color(0xFF0F8A5F);
  static const Color _gold = Color(0xFFC6A15B);
  static const Color _canvas = Color(0xFFF4F7FB);
  static const Color _card = Color(0xFFFFFFFF);
  static const Color _muted = Color(0xFF6B7A90);

  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _role = 'Member';
  String _query = '';

  bool get _isAdmin {
    final r = _role.trim().toLowerCase();
    return r == 'admin' || r == 'administrator';
  }

  @override
  void initState() {
    super.initState();
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    if (widget.userRole != null && widget.userRole!.trim().isNotEmpty) {
      _role = widget.userRole!;
    } else {
      final prefs = await SharedPreferences.getInstance();
      _role = prefs.getString('userRole') ?? 'Member';
    }
    if (mounted) setState(() {});
    await _load();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _loading = true);

    try {
      final res = await ApiService.getTransactions();
      if (!mounted) return;

      final rows = <Map<String, dynamic>>[];
      if (res is List) {
        for (final raw in res) {
          if (raw is! Map) continue;
          final map = Map<String, dynamic>.from(raw);
          final type = (map['Type'] ?? map['type'] ?? '').toString().trim();
          final status = (map['Status'] ?? map['status'] ?? 'Paid')
              .toString()
              .trim()
              .toLowerCase();
          if (type != 'আয়' && type != 'আয়' && type.toLowerCase() != 'income') {
            continue;
          }
          if (status == 'deleted' || status == 'বাতিল' || status == 'cancelled') {
            continue;
          }
          rows.add(map);
        }
      }

      rows.sort((a, b) {
        final da = _parseDate(a['Date'] ?? a['date']);
        final db = _parseDate(b['Date'] ?? b['date']);
        return db.compareTo(da);
      });

      setState(() {
        _items = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('ডাটা লোড করা যায়নি: $e', error: true);
    }
  }

  // ── FIX #1: রোবাস্ট তারিখ পার্সিং ──
  // আগে শুধু ISO ফরম্যাট (`substring(0,10)`) কাজ করত; "15/12/2026"
  // এর মতো ফরম্যাটে fail হয়ে epoch 0 → "তারিখ নেই" → sort-এ নিচে চলে যেত।
  // এখন ISO fast-path অক্ষুণ্ণ রেখে common ফরম্যাটগুলোও চেষ্টা করি।
  DateTime _parseDate(dynamic value) {
    final raw = (value ?? '').toString().trim();
    if (raw.isEmpty) return DateTime.fromMillisecondsSinceEpoch(0);

    // ১) ISO fast-path (আগের আচরণ অপরিবর্তিত)
    if (raw.length >= 10) {
      final iso = DateTime.tryParse(raw.substring(0, 10));
      if (iso != null) return iso;
    }

    // ২) Common ফরম্যাটগুলো চেষ্টা করি
    const patterns = [
      'yyyy-MM-dd',
      'yyyy/MM/dd',
      'dd/MM/yyyy',
      'dd-MM-yyyy',
      'MM/dd/yyyy',
      'MM-dd-yyyy',
      'dd MMM yyyy',
      'dd MMMM yyyy',
    ];
    for (final p in patterns) {
      try {
        return DateFormat(p).parseStrict(raw);
      } catch (_) {
        // পরের ফরম্যাটে যাই
      }
    }

    // ৩) Last resort — full datetime string
    return DateTime.tryParse(raw) ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  double _amountOf(Map<String, dynamic> m) {
    return double.tryParse(
          '${m['Amount'] ?? m['amount'] ?? 0}'.replaceAll(',', '').trim(),
        ) ??
        0;
  }

  String _money(double v) => '৳ ${NumberFormat('#,##0').format(v)}';

  String _dateLabel(dynamic value) {
    final d = _parseDate(value);
    if (d.millisecondsSinceEpoch == 0) return 'তারিখ নেই';
    return DateFormat('dd MMM yyyy').format(d);
  }

  String _rowIndexOf(Map<String, dynamic> m) {
    return (m['RowIndex'] ??
            m['rowIndex'] ??
            m['ID'] ??
            m['Id'] ??
            m['id'] ??
            m['_docId'] ??
            '')
        .toString();
  }

  List<Map<String, dynamic>> get _filtered {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _items;
    return _items.where((m) {
      final name = (m['MemberName'] ?? m['memberName'] ?? '').toString().toLowerCase();
      final note = (m['Note'] ?? m['note'] ?? '').toString().toLowerCase();
      final method =
          (m['PaymentMethod'] ?? m['paymentMethod'] ?? '').toString().toLowerCase();
      return name.contains(q) || note.contains(q) || method.contains(q);
    }).toList();
  }

  double get _total => _filtered.fold<double>(0, (s, m) => s + _amountOf(m));

  void _toast(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: error ? const Color(0xFFB42318) : _emerald,
      ),
    );
  }

  Future<void> _onAdd() async {
    if (!_isAdmin) {
      _toast('শুধু অ্যাডমিন নতুন আয় যোগ করতে পারবেন।', error: true);
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddTransactionScreen(type: 'আয়'),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _onEdit(Map<String, dynamic> item) async {
    if (!_isAdmin) return;

    final amountCtrl = TextEditingController(
      text: _amountOf(item).toStringAsFixed(0),
    );
    final noteCtrl = TextEditingController(
      text: (item['Note'] ?? item['note'] ?? '').toString(),
    );
    final nameCtrl = TextEditingController(
      text: (item['MemberName'] ?? item['memberName'] ?? '').toString(),
    );
    final dateCtrl = TextEditingController(
      text: _parseDate(item['Date'] ?? item['date'])
          .toIso8601String()
          .substring(0, 10),
    );
    String method =
        (item['PaymentMethod'] ?? item['paymentMethod'] ?? 'HAND CASH').toString();
    if (method.trim().isEmpty) method = 'HAND CASH';

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModal) {
            return Container(
              margin: const EdgeInsets.only(top: 48),
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 18,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(20),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'আয় সম্পাদনা',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: _navy,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'অ্যাডমিন হিসেবে রেকর্ড আপডেট করুন',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    const SizedBox(height: 18),
                    _field(nameCtrl, 'উৎস / সদস্য / খাত', Icons.person_outline_rounded),
                    const SizedBox(height: 12),
                    _field(
                      amountCtrl,
                      'পরিমাণ (৳)',
                      Icons.payments_outlined,
                      keyboard: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    _field(noteCtrl, 'নোট', Icons.notes_rounded),
                    const SizedBox(height: 12),
                    _field(
                      dateCtrl,
                      'তারিখ (YYYY-MM-DD)',
                      Icons.event_rounded,
                      readOnly: true,
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: DateTime.tryParse(dateCtrl.text) ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null) {
                          setModal(() {
                            dateCtrl.text =
                                DateFormat('yyyy-MM-dd').format(picked);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: method,
                      decoration: _dec('পেমেন্ট মাধ্যম', Icons.account_balance_wallet_outlined),
                      items: const [
                        DropdownMenuItem(value: 'HAND CASH', child: Text('HAND CASH')),
                        DropdownMenuItem(value: 'BANK ACCOUNT', child: Text('BANK ACCOUNT')),
                        DropdownMenuItem(value: 'MFS ACCOUNT', child: Text('MFS ACCOUNT')),
                      ],
                      onChanged: (v) => setModal(() => method = v ?? method),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _navy,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text(
                          'সেভ করুন',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (ok != true || !mounted) return;

    final amount = amountCtrl.text.trim();
    if (amount.isEmpty || (double.tryParse(amount) ?? 0) <= 0) {
      _toast('সঠিক পরিমাণ লিখুন।', error: true);
      return;
    }

    // ── FIX #2: SAFE EDIT — আগে ADD, পরে DELETE ──
    // আগের কোডে আগে পুরনো রেকর্ড Deleted করে তারপর নতুন add করা হত।
    // Add fail করলে ডেটা স্থায়ীভাবে হারিয়ে যেত।
    // এখন ক্রম উল্টে দিয়েছি:
    //   - Add fail → পুরনো রেকর্ড অটুট (কোনো ডেটা লস নেই)
    //   - Add সফল + Delete fail → duplicate warning, user ম্যানুয়ালি ডিলিট করবে
    //   - দুটোই সফল → happy path
    final rowIndex = _rowIndexOf(item);
    try {
      // ধাপ ১: নতুন রেকর্ড যোগ (নিরাপদ দিক)
      final response = await ApiService.addTransaction(
        type: 'আয়',
        amount: amount,
        note: noteCtrl.text.trim(),
        memberName:
            nameCtrl.text.trim().isEmpty ? 'আয়' : nameCtrl.text.trim(),
        status: 'Paid',
        date: dateCtrl.text.trim(),
        paymentMethod: method,
      );
      final status = response['status']?.toString() ?? '';
      final message = response['message']?.toString() ?? '';
      final addSuccess = status == 'success' ||
          message == 'Success' ||
          message == 'Saved' ||
          message.contains('302');

      if (!addSuccess) {
        // Add fail → পুরনো রেকর্ড এখনো অটুট আছে
        _toast(message.isEmpty ? 'আপডেট ব্যর্থ' : message, error: true);
        return;
      }

      // ধাপ ২: নতুন রেকর্ড সফলভাবে সেভ হয়েছে → এখন পুরনোটা মুছি
      if (rowIndex.isNotEmpty) {
        try {
          final delRes = await ApiService.updateTransactionStatus(
            rowIndex: rowIndex,
            status: 'Deleted',
          );
          final delStatus = delRes['status']?.toString() ?? '';
          final delMessage = delRes['message']?.toString() ?? '';
          final delSuccess = delStatus == 'success' ||
              delMessage.toLowerCase().contains('success') ||
              delMessage.contains('302');

          if (!delSuccess) {
            // নতুন রেকর্ড আছে, পুরনোটা নেইনি → duplicate
            _toast(
              'নতুন রেকর্ড সেভ হয়েছে, কিন্তু পুরনোটি মুছতে পারিনি। ম্যানুয়ালি ডিলিট করুন।',
              error: true,
            );
            await _load();
            return;
          }
        } catch (e) {
          // একই পরিস্থিতি — duplicate থেকে যাবে
          _toast(
            'নতুন রেকর্ড সেভ হয়েছে, কিন্তু পুরনোটি মুছতে পারিনি: $e',
            error: true,
          );
          await _load();
          return;
        }
      }

      _toast('আয় রেকর্ড আপডেট হয়েছে');
      await _load();
    } catch (e) {
      // Add call নিজেই throw করলে — পুরনো রেকর্ড এখনো আছে
      _toast('আপডেট ব্যর্থ: $e', error: true);
    }
  }

  Future<void> _onDelete(Map<String, dynamic> item) async {
    if (!_isAdmin) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('আয় মুছবেন?'),
        content: Text(
          '${_money(_amountOf(item))} টাকার এই রেকর্ডটি মুছে ফেলা হবে।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('না'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB42318),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('মুছুন'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    final rowIndex = _rowIndexOf(item);
    if (rowIndex.isEmpty) {
      _toast('এই রেকর্ডের ID পাওয়া যায়নি।', error: true);
      return;
    }

    try {
      final res = await ApiService.updateTransactionStatus(
        rowIndex: rowIndex,
        status: 'Deleted',
      );
      final status = res['status']?.toString() ?? '';
      final message = res['message']?.toString() ?? '';
      if (status == 'success' ||
          message.toLowerCase().contains('success') ||
          message.contains('302')) {
        _toast('রেকর্ড মুছে ফেলা হয়েছে');
        await _load();
      } else {
        _toast(message.isEmpty ? 'মুছা যায়নি' : message, error: true);
      }
    } catch (e) {
      _toast('মুছা যায়নি: $e', error: true);
    }
  }

  InputDecoration _dec(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _navy.withOpacity(.75)),
      filled: true,
      fillColor: const Color(0xFFF7FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE6EDF5)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE6EDF5)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _emerald, width: 1.4),
      ),
    );
  }

  Widget _field(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    TextInputType? keyboard,
    bool readOnly = false,
    VoidCallback? onTap,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      readOnly: readOnly,
      onTap: onTap,
      decoration: _dec(label, icon),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = _filtered;

    return Scaffold(
      backgroundColor: _canvas,
      floatingActionButton: _isAdmin
          ? FloatingActionButton.extended(
              onPressed: _onAdd,
              backgroundColor: _navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'নতুন আয়',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            )
          : null,
      body: RefreshIndicator(
        color: _emerald,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _heroHeader()),
            if (_loading)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(child: CircularProgressIndicator()),
              )
            else ...[
              SliverToBoxAdapter(child: _searchBar()),
              if (list.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _emptyState(),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => _incomeCard(list[i]),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _heroHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.of(context).padding.top + 12,
        20,
        22,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0F2744), Color(0xFF145C4B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
              ),
              const Expanded(
                child: Text(
                  'আয়',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(.08),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.white.withOpacity(.10)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: _gold.withOpacity(.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(Icons.trending_up_rounded, color: _gold),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'মোট আয়',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'প্রিমিয়াম সারাংশ',
                            style: TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (_isAdmin)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _gold.withOpacity(.18),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'Admin',
                          style: TextStyle(
                            color: _gold,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _money(_total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _pill('${_filtered.length}টি রেকর্ড'),
                    _pill('${_items.length}টি মোট'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: TextField(
        onChanged: (v) => setState(() => _query = v),
        decoration: InputDecoration(
          hintText: 'উৎস, নোট বা পেমেন্ট খুঁজুন...',
          prefixIcon: const Icon(Icons.search_rounded, color: _muted),
          filled: true,
          fillColor: _card,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE6EDF5)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: Color(0xFFE6EDF5)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: _emerald, width: 1.3),
          ),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F6EF),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Icon(Icons.inbox_outlined, color: _emerald, size: 34),
            ),
            const SizedBox(height: 14),
            const Text(
              'কোনো আয় রেকর্ড নেই',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: _navy,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'নতুন আয় যোগ করলে এখানে দেখাবে',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _incomeCard(Map<String, dynamic> item) {
    final amount = _amountOf(item);
    final name = (item['MemberName'] ?? item['memberName'] ?? 'আয় উৎস').toString();
    final note = (item['Note'] ?? item['note'] ?? '').toString().trim();
    final method =
        (item['PaymentMethod'] ?? item['paymentMethod'] ?? '').toString().trim();
    final date = _dateLabel(item['Date'] ?? item['date']);

    return Container(
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EEF5)),
        boxShadow: [
          BoxShadow(
            color: _navy.withOpacity(.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE8F7EF), Color(0xFFDDF3E8)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(15),
              ),
              child: const Icon(Icons.south_west_rounded, color: _emerald),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    [
                      date,
                      if (method.isNotEmpty) method,
                      if (note.isNotEmpty) note,
                    ].join(' • '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: _muted,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _money(amount),
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: _emerald,
                    ),
                  ),
                ],
              ),
            ),
            if (_isAdmin)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _iconAction(
                    icon: Icons.edit_rounded,
                    color: _navy,
                    bg: const Color(0xFFEEF3F9),
                    onTap: () => _onEdit(item),
                  ),
                  const SizedBox(width: 6),
                  _iconAction(
                    icon: Icons.delete_outline_rounded,
                    color: const Color(0xFFB42318),
                    bg: const Color(0xFFFDECEC),
                    onTap: () => _onDelete(item),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _iconAction({
    required IconData icon,
    required Color color,
    required Color bg,
    required VoidCallback onTap,
  }) {
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Icon(icon, size: 18, color: color),
        ),
      ),
    );
  }
}