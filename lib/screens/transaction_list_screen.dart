import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import 'add_transaction_screen.dart';

class TransactionListScreen extends StatefulWidget {
  final String type;
  final String? userRole;

  const TransactionListScreen({
    super.key,
    required this.type,
    this.userRole,
  });

  @override
  State<TransactionListScreen> createState() => _TransactionListScreenState();
}

class _TransactionListScreenState extends State<TransactionListScreen> {
  List<dynamic> transactions = [];
  bool isLoading = true;
  String currentUserRole = 'Member';

  static const Color _navy = Color(0xFF142F52);
  static const Color _green = Color(0xFF159B68);
  static const Color _canvas = Color(0xFFF3F6FB);

  // Admin-only controls are available on the deposit list.
  bool get isAdmin => currentUserRole.trim().toLowerCase() == 'admin' ||
      currentUserRole.trim().toLowerCase() == 'administrator';

  bool get _canManageTransactions =>
      isAdmin && ['জমা', 'খরচ'].contains(widget.type.trim());

  String get _typeLabel => widget.type.trim().isEmpty ? 'লেনদেন' : widget.type.trim();
  Color get _completedColor => _typeLabel == 'খরচ'
      ? const Color(0xFFE58A8A)
      : _green;

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    if (widget.userRole != null && widget.userRole!.trim().isNotEmpty) {
      currentUserRole = widget.userRole!;
    } else {
      final prefs = await SharedPreferences.getInstance();
      currentUserRole = prefs.getString('userRole') ?? 'Member';
    }

    if (!mounted) return;
    setState(() {});
    await _fetchData();
  }

  Future<void> _fetchData() async {
    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      final res = await ApiService.getTransactions();
      if (!mounted) return;

      if (res is List) {
        final filtered = res.where((tx) {
          return tx is Map &&
              (tx['Type'] ?? '').toString().trim() == widget.type.trim();
        }).toList().reversed.toList();

        setState(() {
          transactions = filtered;
          isLoading = false;
        });
      } else {
        setState(() => isLoading = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      debugPrint('Transaction Loading Error: $e');
    }
  }

  Future<void> _addTransaction() async {
    if (!isAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('আপনার নতুন হিসাব যোগ করার অনুমতি নেই।'),
        ),
      );
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AddTransactionScreen(type: widget.type),
      ),
    );

    if (mounted) await _fetchData();
  }

  String? _rowIndex(dynamic tx) {
    if (tx is! Map) return null;
    final value = tx['rowIndex'] ?? tx['RowIndex'] ?? tx['_rowIndex'] ??
        tx['rowNumber'] ?? tx['RowNumber'] ?? tx['SheetRow'] ?? tx['sheetRow'];
    final result = value?.toString().trim();
    return result == null || result.isEmpty ? null : result;
  }

  bool _requestSucceeded(Map<String, dynamic> result) =>
      result['status']?.toString().toLowerCase() == 'success' ||
      result['success'] == true;

  Future<void> _showRecordActions(dynamic tx) async {
    if (!_canManageTransactions) return;
    final rowIndex = _rowIndex(tx);
    if (rowIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('এই রেকর্ডের RowIndex পাওয়া যায়নি। আপডেট/ডিলিট করা যাচ্ছে না।')),
      );
      return;
    }

    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 42, height: 4, decoration: BoxDecoration(
                color: Colors.black12, borderRadius: BorderRadius.circular(8),
              )),
              const SizedBox(height: 15),
              ListTile(
                leading: const Icon(Icons.edit_rounded, color: _navy),
                title: Text('${_typeLabel}র তথ্য এডিট করুন', style: TextStyle(fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(sheetContext, 'edit'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                title: Text('${_typeLabel}র রেকর্ড ডিলিট করুন', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w700)),
                onTap: () => Navigator.pop(sheetContext, 'delete'),
              ),
            ],
          ),
        ),
      ),
    );

    if (!mounted || action == null) return;
    if (action == 'edit') {
      await _editTransaction(tx, rowIndex);
    } else if (action == 'delete') {
      await _deleteTransaction(rowIndex);
    }
  }

  Future<void> _editTransaction(dynamic tx, String rowIndex) async {
    if (tx is! Map) return;
    final amountController = TextEditingController(text: _amount(tx['Amount']).toStringAsFixed(2).replaceAll(RegExp(r'\.00$'), ''));
    final memberController = TextEditingController(text: (tx['MemberName'] ?? '').toString());
    final noteController = TextEditingController(text: (tx['Note'] ?? '').toString());
    final dateController = TextEditingController(text: (tx['Date'] ?? '').toString().split(' ').first);
    bool saving = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('${_typeLabel}র তথ্য এডিট', style: TextStyle(fontWeight: FontWeight.w800, color: _navy)),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: memberController, decoration: const InputDecoration(labelText: 'সদস্যের নাম', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: '${_typeLabel}র পরিমাণ', prefixText: '৳ ', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(controller: noteController, decoration: const InputDecoration(labelText: 'বিবরণ / নোট', border: OutlineInputBorder())),
              const SizedBox(height: 12),
              TextField(
                controller: dateController,
                readOnly: true,
                decoration: const InputDecoration(labelText: 'তারিখ', suffixIcon: Icon(Icons.calendar_month), border: OutlineInputBorder()),
                onTap: () async {
                  final initial = DateTime.tryParse(dateController.text) ?? DateTime.now();
                  final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(2000), lastDate: DateTime(2100));
                  if (picked != null) dateController.text = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}';
                },
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('বাতিল')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: _navy, foregroundColor: Colors.white),
              onPressed: saving ? null : () async {
                final amount = double.tryParse(amountController.text.trim().replaceAll(',', ''));
                if (memberController.text.trim().isEmpty || amount == null || amount <= 0 || DateTime.tryParse(dateController.text.trim()) == null) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('সদস্যের নাম, সঠিক পরিমাণ ও তারিখ দিন।')));
                  return;
                }
                setDialogState(() => saving = true);
                try {
                  final result = await ApiService.updateTransaction(
                    rowIndex: rowIndex,
                    type: widget.type,
                    amount: amount.toString(),
                    note: noteController.text.trim(),
                    memberName: memberController.text.trim(),
                    date: dateController.text.trim(),
                  );
                  if (!mounted) return;
                  if (_requestSucceeded(result)) {
                    Navigator.pop(dialogContext);
                    ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text('${_typeLabel}র তথ্য আপডেট হয়েছে।')));
                    await _fetchData();
                  } else {
                    setDialogState(() => saving = false);
                    ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(result['message']?.toString() ?? 'আপডেট করা যায়নি।')));
                  }
                } catch (e) {
                  if (mounted) setDialogState(() => saving = false);
                  ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text('আপডেট ব্যর্থ: $e')));
                }
              },
              child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Text('আপডেট করুন'),
            ),
          ],
        ),
      ),
    );
    amountController.dispose();
    memberController.dispose();
    noteController.dispose();
    dateController.dispose();
  }

  Future<void> _deleteTransaction(String rowIndex) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${_typeLabel}র রেকর্ড ডিলিট করবেন?'),
        content: Text('ডিলিট করলে এই ${_typeLabel}র রেকর্ড স্থায়ীভাবে মুছে যাবে.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('বাতিল')),
          ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white), onPressed: () => Navigator.pop(dialogContext, true), child: const Text('ডিলিট করুন')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      final result = await ApiService.deleteTransaction(rowIndex: rowIndex);
      if (!mounted) return;
      if (_requestSucceeded(result)) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${_typeLabel}র রেকর্ড ডিলিট হয়েছে।')));
        await _fetchData();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result['message']?.toString() ?? 'ডিলিট করা যায়নি।')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ডিলিট ব্যর্থ: $e')));
    }
  }

  String _monthKey(dynamic tx) {
    final raw = (tx is Map ? tx['Date'] : '').toString().trim();
    if (raw.length >= 7 && raw[4] == '-') return raw.substring(0, 7);
    return 'তারিখ অনির্ধারিত';
  }

  String _monthLabel(String key) {
    if (key == 'তারিখ অনির্ধারিত' || key.length < 7) return key;

    const months = [
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল',
      'মে', 'জুন', 'জুলাই', 'আগস্ট',
      'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
    ];

    final month = int.tryParse(key.substring(5, 7));
    if (month == null || month < 1 || month > 12) return key;
    return '${months[month - 1]} ${key.substring(0, 4)}';
  }

  String _dateLabel(dynamic value) {
    final raw = (value ?? '').toString().split(' ').first;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw.isEmpty ? 'তারিখ নেই' : raw;

    return '${parsed.day.toString().padLeft(2, '0')}/'
        '${parsed.month.toString().padLeft(2, '0')}/'
        '${parsed.year}';
  }

  double _amount(dynamic value) {
    return double.tryParse(
          (value ?? '0').toString().replaceAll(',', '').trim(),
        ) ??
        0;
  }

  // Existing records without a Status value remain treated as completed,
  // matching the previous transaction-list behavior.
  bool _isPaid(dynamic tx) {
    final raw = (tx is Map ? tx['Status'] : '').toString().trim().toLowerCase();
    return raw.isEmpty ||
        raw == 'paid' ||
        raw == 'পরিশোধিত' ||
        raw == 'সম্পন্ন';
  }

  Map<String, List<dynamic>> get _monthlyGroups {
    final groups = <String, List<dynamic>>{};

    for (final tx in transactions) {
      final key = _monthKey(tx);
      (groups[key] ??= <dynamic>[]).add(tx);
    }

    final keys = groups.keys.toList()
      ..sort((a, b) {
        if (a == 'তারিখ অনির্ধারিত') return 1;
        if (b == 'তারিখ অনির্ধারিত') return -1;
        return b.compareTo(a);
      });

    return {for (final key in keys) key: groups[key]!};
  }

  double _totalOf(List<dynamic> items) {
    return items.fold<double>(
      0,
      (sum, tx) => sum + _amount(tx is Map ? tx['Amount'] : 0),
    );
  }

  Widget _summaryPill(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(.14),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: const Color(0xFFD2F7E5), size: 14),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() {
    final total = _totalOf(transactions);
    final completed = transactions.where(_isPaid).length;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF173B65), Color(0xFF246B78)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: _navy.withOpacity(.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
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
                  color: Colors.white.withOpacity(.14),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_rounded,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  '${widget.type} এর সারসংক্ষেপ',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.verified_rounded,
                color: Color(0xFFB8F1D4),
                size: 23,
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            '৳ ${total.toStringAsFixed(0)}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 29,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _summaryPill(
                Icons.receipt_long_rounded,
                '${transactions.length}টি রেকর্ড',
              ),
              _summaryPill(
                Icons.check_circle_rounded,
                '$completedটি সম্পন্ন',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _memberDepositTile(dynamic tx) {
    final map = tx is Map ? tx : <dynamic, dynamic>{};
    final paid = _isPaid(tx);
    final name = (map['MemberName'] ?? 'অজানা সদস্য').toString();
    final note = (map['Note'] ?? '').toString().trim();
    final amount = _amount(map['Amount']);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: _canManageTransactions ? () => _showRecordActions(tx) : null,
      child: Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFD),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFEDF1F6)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: paid
                  ? const Color(0xFFE5F6EE)
                  : const Color(0xFFFFF3E4),
              shape: BoxShape.circle,
            ),
            child: Icon(
              paid ? Icons.check_rounded : Icons.schedule_rounded,
              color: paid ? _green : const Color(0xFFDA8A22),
              size: 22,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF1D2B3D),
                  ),
                ),
                const SizedBox(height: 4),
                // আগে এখানে সবসময় "জমা" লেখা থাকত; এখন widget.type অনুযায়ী
                // (জমা/খরচ/আয়/বিনিয়োগ) সঠিক শব্দ দেখাবে।
                Text(
                  '${note.isEmpty ? widget.type : note} • ${_dateLabel(map['Date'])}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '৳ ${amount.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 4),
              // আগে এখানে সবসময় "জমা সম্পন্ন" লেখা থাকত — এখন widget.type
              // অনুযায়ী "খরচ সম্পন্ন" / "আয় সম্পন্ন" / "বিনিয়োগ সম্পন্ন" দেখাবে।
              Text(
                paid ? '${widget.type} সম্পন্ন' : 'অপেক্ষমাণ',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                  color: paid ? _completedColor : const Color(0xFFDA8A22),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
    );
  }

  Widget _monthCard(String key, List<dynamic> items, bool initiallyExpanded) {
    final completed = items.where(_isPaid).length;
    final total = _totalOf(items);

    return Container(
      margin: const EdgeInsets.only(bottom: 13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EDF4)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF183653).withOpacity(.045),
            blurRadius: 13,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 13),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF1FA),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.calendar_month_rounded, color: _navy),
          ),
          title: Text(
            _monthLabel(key),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: _navy,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            // আগে এখানে সবসময় "জমা সম্পন্ন" লেখা থাকত — এখন widget.type
            // অনুযায়ী সঠিক শব্দ দেখাবে (যেমন "৩ / ৫টি খরচ সম্পন্ন")।
            child: Text(
              '$completed / ${items.length}টি ${widget.type} সম্পন্ন',
              style: const TextStyle(
                fontSize: 11,
                color: _green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '৳ ${total.toStringAsFixed(0)}',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              // আগে এখানে সবসময় "টি জমা" লেখা থাকত — এখন widget.type অনুযায়ী।
              Text(
                '${items.length}টি ${widget.type}',
                style: const TextStyle(color: Colors.black45, fontSize: 10),
              ),
            ],
          ),
          children: items.map(_memberDepositTile).toList(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = _monthlyGroups;
    final monthEntries = groups.entries.toList();

    return Scaffold(
      backgroundColor: _canvas,
      appBar: AppBar(
        title: Text(
          '${widget.type} এর তালিকা',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _fetchData,
            tooltip: 'রিফ্রেশ',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchData,
        child: isLoading
            ? const Center(child: CircularProgressIndicator())
            : transactions.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 180),
                      const Icon(
                        Icons.receipt_long_outlined,
                        size: 54,
                        color: Color(0xFF9AA8B8),
                      ),
                      const SizedBox(height: 12),
                      Center(
                        child: Text(
                          'কোনো ${widget.type} পাওয়া যায়নি!',
                          style: const TextStyle(fontSize: 15, color: Colors.grey),
                        ),
                      ),
                    ],
                  )
                : ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(15, 16, 15, 90),
                    children: [
                      _summaryCard(),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          // আগে এখানে সবসময় "মাসভিত্তিক জমার হিসাব" লেখা থাকত —
                          // এখন widget.type অনুযায়ী (যেমন "মাসভিত্তিক খরচের হিসাব")।
                          Expanded(
                            child: Text(
                              'মাসভিত্তিক ${widget.type} এর হিসাব',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                color: _navy,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE8EEF8),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${groups.length} মাস',
                              style: const TextStyle(
                                fontSize: 11,
                                color: _navy,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (var i = 0; i < monthEntries.length; i++)
                        _monthCard(
                          monthEntries[i].key,
                          monthEntries[i].value,
                          i == 0,
                        ),
                    ],
                  ),
      ),

      // Keep the original Admin-only add button and permission check.
      floatingActionButton: isAdmin
          ? FloatingActionButton(
              backgroundColor: _navy,
              onPressed: _addTransaction,
              tooltip: 'নতুন হিসাব যোগ করুন',
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
    );
  }
}
