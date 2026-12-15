import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  bool _loading = true;
  bool _saving = false;
  bool _isAdmin = false;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  List<dynamic> _members = [];
  List<dynamic> _transactions = [];
  String? _selectedMember;
  final TextEditingController _amount = TextEditingController();

  static const Color _purple = Color(0xFF6817D8);
  static const Color _green = Color(0xFF159B61);

  String _monthKey(DateTime date) => DateFormat('yyyy-MM').format(date);
  String _dateKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
  String get _monthTitle {
    const months = ['জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', 'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'];
    return '${months[_month.month - 1]} ${_month.year}';
  }
  double _number(dynamic value) =>
      double.tryParse((value ?? '0').toString().replaceAll(',', '')) ?? 0;

  @override
  void initState() {
    super.initState();
    _selectedDate = DateTime.now();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final results = await Future.wait([
        ApiService.getAllMembers(),
        ApiService.getTransactions(),
      ]);
      if (!mounted) return;
      setState(() {
        _isAdmin = (prefs.getString('userRole') ?? '').trim().toLowerCase() == 'admin';
        _members = results[0] is List ? results[0] as List : [];
        _transactions = results[1] is List ? results[1] as List : [];
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<dynamic> get _monthDeposits => _transactions.where((tx) {
    if (tx is! Map) return false;
    final date = (tx['Date'] ?? '').toString();
    final type = (tx['Type'] ?? '').toString().trim();
    final status = (tx['Status'] ?? 'Paid').toString().trim().toLowerCase();
    return date.startsWith(_monthKey(_month)) &&
        type == 'জমা' && (status == 'paid' || status == 'পরিশোধিত');
  }).toList().reversed.toList();

  bool _hasPaid(String memberName) => _monthDeposits.any((tx) =>
      (tx['MemberName'] ?? '').toString().trim().toLowerCase() ==
      memberName.trim().toLowerCase());

  double get _monthTotal =>
      _monthDeposits.fold<double>(0, (sum, tx) => sum + _number(tx['Amount']));

  List<dynamic> get _selectedDateDeposits => _monthDeposits.where((tx) {
    final raw = (tx['Date'] ?? '').toString().split(' ').first;
    return raw == _dateKey(_selectedDate);
  }).toList();

  bool _hasDepositOn(DateTime date) => _monthDeposits.any((tx) {
    final raw = (tx['Date'] ?? '').toString().split(' ').first;
    return raw == _dateKey(date);
  });

  List<String> get _paidMemberNames => _monthDeposits
      .map((tx) => (tx['MemberName'] ?? '').toString().trim())
      .where((name) => name.isNotEmpty).toSet().toList();

  Future<void> _chooseMonth() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _month,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'যে মাসের জমা দেখতে চান নির্বাচন করুন',
    );
    if (picked == null || !mounted) return;
    setState(() {
      _month = DateTime(picked.year, picked.month);
      _selectedDate = DateTime(picked.year, picked.month, 1);
      _selectedMember = null;
      _amount.clear();
    });
  }

  void _moveMonth(int offset) {
    setState(() {
      _month = DateTime(_month.year, _month.month + offset);
      final lastDay = DateTime(_month.year, _month.month + 1, 0).day;
      _selectedDate = DateTime(_month.year, _month.month,
          _selectedDate.day.clamp(1, lastDay).toInt());
      _selectedMember = null;
      _amount.clear();
    });
  }

  Future<void> _saveDeposit() async {
    if (!_isAdmin) return;
    final member = _selectedMember;
    final amount = _amount.text.trim();
    if (member == null || amount.isEmpty || _number(amount) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সদস্য নির্বাচন ও সঠিক জমার পরিমাণ লিখুন')),
      );
      return;
    }
    if (_hasPaid(member)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$member এই মাসে ইতিমধ্যে জমা দিয়েছেন')),
      );
      return;
    }
    if (mounted) setState(() => _saving = true);
    try {
      // Save only after a fresh server read, preventing duplicate monthly deposits.
      ApiService.clearCache();
      final latest = await ApiService.getTransactions();
      if (latest is! List) {
        throw Exception('লেনদেন যাচাই করা যায়নি। আবার চেষ্টা করুন।');
      }
      final duplicate = latest.any((tx) {
        if (tx is! Map) return false;
        final txDate = (tx['Date'] ?? '').toString();
        final txType = (tx['Type'] ?? '').toString().trim();
        final txStatus = (tx['Status'] ?? 'Paid').toString().trim().toLowerCase();
        final txName = (tx['MemberName'] ?? '').toString().trim().toLowerCase();
        return txDate.startsWith(_monthKey(_month)) &&
            txType == 'জমা' &&
            (txStatus == 'paid' || txStatus == 'পরিশোধিত') &&
            txName == member.trim().toLowerCase();
      });
      if (duplicate) {
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$member এই মাসে ইতিমধ্যে জমা দিয়েছেন')),
          );
        }
        return;
      }
      final response = await ApiService.addTransaction(
        type: 'জমা',
        amount: amount,
        note: 'মাসিক জমা',
        memberName: member,
        status: 'Paid',
        date: _dateKey(_selectedDate),
        paymentMethod: 'HAND CASH',
      );
      final message = (response['message'] ?? '').toString();
      if (response['status'] == 'success' ||
          message == 'Success' || message == 'Saved' || message.contains('302')) {
        _amount.clear();
        await _load();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('জমা সফলভাবে সংরক্ষণ হয়েছে'), backgroundColor: _green),
          );
        }
      } else {
        throw Exception(message.isEmpty ? 'জমা সংরক্ষণ করা যায়নি' : message);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _transactionId(Map tx) => (tx['rowIndex'] ?? tx['RowIndex'] ?? tx['id'] ?? tx['ID'] ?? tx['_docId'] ?? '').toString();

  Future<void> _editDeposit(Map tx) async {
    final id = _transactionId(tx);
    if (!_isAdmin || id.isEmpty) return;
    final amount = TextEditingController(text: (tx['Amount'] ?? tx['amount'] ?? '').toString());
    final note = TextEditingController(text: (tx['Note'] ?? tx['note'] ?? '').toString());
    DateTime date = DateTime.tryParse((tx['Date'] ?? tx['date'] ?? '').toString().split(' ').first) ?? DateTime.now();
    final dateText = TextEditingController(text: DateFormat('yyyy-MM-dd').format(date));
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('জমার তথ্য পরিবর্তন'),
      content: Form(key: formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'জমার পরিমাণ (৳)'), validator: (v) => _number(v) <= 0 ? 'সঠিক পরিমাণ লিখুন' : null),
        TextFormField(controller: dateText, readOnly: true, decoration: const InputDecoration(labelText: 'তারিখ', suffixIcon: Icon(Icons.calendar_month)), onTap: () async { final picked = await showDatePicker(context: dialogContext, initialDate: date, firstDate: DateTime(2020), lastDate: DateTime(2100)); if (picked != null) { date = picked; dateText.text = DateFormat('yyyy-MM-dd').format(date); } }),
        TextFormField(controller: note, decoration: const InputDecoration(labelText: 'বিবরণ')),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('বাতিল')), FilledButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(dialogContext, true); }, child: const Text('সংরক্ষণ'))],
    ));
    if (ok != true) { amount.dispose(); note.dispose(); dateText.dispose(); return; }
    try {
      final result = await ApiService.updateTransaction(rowIndex: id, type: 'জমা', amount: amount.text.trim(), note: note.text.trim(), memberName: (tx['MemberName'] ?? '').toString(), date: dateText.text.trim());
      if (result['status'] != 'success') throw Exception(result['message'] ?? 'আপডেট করা যায়নি');
      ApiService.clearCache(); await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('জমার তথ্য আপডেট হয়েছে')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); }
    amount.dispose(); note.dispose(); dateText.dispose();
  }

  Future<void> _deleteDeposit(Map tx) async {
    final id = _transactionId(tx);
    if (!_isAdmin || id.isEmpty) return;
    final confirm = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('জমা মুছে ফেলবেন?'),
      content: Text('${tx['MemberName'] ?? 'সদস্য'}-এর ৳${_number(tx['Amount']).toStringAsFixed(0)} জমার রেকর্ড স্থায়ীভাবে মুছে যাবে।'),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('না')), FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: Colors.red), child: const Text('মুছে ফেলুন'))],
    ));
    if (confirm != true) return;
    try {
      final result = await ApiService.deleteTransaction(rowIndex: id);
      if (result['status'] != 'success') throw Exception(result['message'] ?? 'মুছে ফেলা যায়নি');
      ApiService.clearCache(); await _load();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('জমার রেকর্ড মুছে ফেলা হয়েছে')));
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString().replaceFirst('Exception: ', '')))); }
  }

  Future<void> _showDepositActions(Map tx) async {
    if (!_isAdmin) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('এডিট করুন'),
            onTap: () => Navigator.pop(sheetContext, 'edit'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('ডিলিট করুন', style: TextStyle(color: Colors.red)),
            onTap: () => Navigator.pop(sheetContext, 'delete'),
          ),
        ]),
      ),
    );
    if (!mounted) return;
    if (action == 'edit') await _editDeposit(tx);
    if (action == 'delete') await _deleteDeposit(tx);
  }

  Widget _calendar() {
    final first = DateTime(_month.year, _month.month, 1);
    final days = DateTime(_month.year, _month.month + 1, 0).day;
    final offset = first.weekday - 1;
    final cells = <Widget>[];
    const labels = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহ', 'শুক্র', 'শনি', 'রবি'];
    for (final label in labels) {
      cells.add(Center(child: Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.black54))));
    }
    for (int i = 0; i < offset; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (int day = 1; day <= days; day++) {
      final date = DateTime(_month.year, _month.month, day);
      final selected = _dateKey(date) == _dateKey(_selectedDate);
      final isToday = _dateKey(date) == _dateKey(DateTime.now());
      final hasDeposit = _hasDepositOn(date);
      cells.add(InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: () => setState(() { _selectedDate = date; _selectedMember = null; _amount.clear(); }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            gradient: selected ? const LinearGradient(colors: [Color(0xFF762BE2), Color(0xFF4B35C9)], begin: Alignment.topLeft, end: Alignment.bottomRight) : null,
            color: selected ? null : (hasDeposit ? const Color(0xFFE9F8F0) : (isToday ? _purple.withOpacity(.08) : Colors.transparent)),
            borderRadius: BorderRadius.circular(13),
            border: isToday && !selected ? Border.all(color: _purple.withOpacity(.45)) : (hasDeposit && !selected ? Border.all(color: _green.withOpacity(.18)) : null),
            boxShadow: selected ? [BoxShadow(color: _purple.withOpacity(.22), blurRadius: 8, offset: const Offset(0, 3))] : null,
          ),
          child: Stack(alignment: Alignment.center, children: [
            Padding(padding: const EdgeInsets.only(bottom: 5), child: Text('$day', style: TextStyle(fontWeight: selected || isToday || hasDeposit ? FontWeight.w800 : FontWeight.w500, color: selected ? Colors.white : (hasDeposit ? _green : const Color(0xFF263247))))),
            if (hasDeposit) Positioned(bottom: 5, child: Container(width: 5, height: 5, decoration: BoxDecoration(color: selected ? const Color(0xFFFFD36A) : _green, shape: BoxShape.circle))),
          ]),
        ),
      ));
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Row(children: [
          IconButton(onPressed: () => _moveMonth(-1), icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(child: InkWell(onTap: _chooseMonth, child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_monthTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF263247))),
            const SizedBox(width: 6), const Icon(Icons.calendar_month, size: 18, color: _purple),
          ])))),
          IconButton(onPressed: () => _moveMonth(1), icon: const Icon(Icons.chevron_right_rounded)),
        ]),
        GridView.count(crossAxisCount: 7, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), children: cells),
        const SizedBox(height: 8),
        Row(children: [Container(width: 7, height: 7, decoration: const BoxDecoration(color: _green, shape: BoxShape.circle)), const SizedBox(width: 6), const Text('জমা হয়েছে', style: TextStyle(fontSize: 11, color: Colors.black54)), const SizedBox(width: 16), Container(width: 9, height: 9, decoration: BoxDecoration(border: Border.all(color: _purple), borderRadius: BorderRadius.circular(3))), const SizedBox(width: 6), const Text('আজকের তারিখ', style: TextStyle(fontSize: 11, color: Colors.black54)), const Spacer(), Text('${_paidMemberNames.length}/${_members.length} সদস্য', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: _green))]),
        const SizedBox(height: 8),
        Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9), decoration: BoxDecoration(color: const Color(0xFFF5F1FF), borderRadius: BorderRadius.circular(11)), child: Text('নির্বাচিত তারিখ: ${DateFormat('dd/MM/yyyy').format(_selectedDate)}  •  ${_selectedDateDeposits.length} জন জমা দিয়েছেন', style: const TextStyle(fontSize: 12, color: Color(0xFF4B35C9), fontWeight: FontWeight.w700))),
      ]),
    );
  }

  Widget _readOnlyView(List<dynamic> deposits) {
    final selectedDeposits = _selectedDateDeposits;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF6817D8), Color(0xFF3422C8)],
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'নির্বাচিত মাসের মোট জমা',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '৳ ${_monthTotal.toStringAsFixed(0)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_paidMemberNames.length} জন সদস্য জমা দিয়েছেন',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.savings_rounded,
                    color: Color(0xFFFFD36A), size: 48),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _calendar(),
          const SizedBox(height: 16),
          _readOnlyDepositSection(
            title: 'নির্বাচিত দিনের জমা',
            emptyMessage: 'এই তারিখে কোনো জমা পাওয়া যায়নি',
            records: selectedDeposits,
          ),
          const SizedBox(height: 14),
          _readOnlyDepositSection(
            title: 'এই মাসের সকল জমা',
            emptyMessage: 'এই মাসে কোনো জমা পাওয়া যায়নি',
            records: deposits,
          ),
        ],
      ),
    );
  }

  Widget _readOnlyDepositSection({
    required String title,
    required String emptyMessage,
    required List<dynamic> records,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded,
                  color: _purple, size: 19),
              const SizedBox(width: 8),
              Expanded(
                child: Text(title,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              Text('${records.length}টি',
                  style: const TextStyle(
                      color: _purple, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 8),
          if (records.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(emptyMessage,
                  style: const TextStyle(color: Colors.black54, fontSize: 12)),
            )
          else
            ...records.map((tx) {
              final name = (tx['MemberName'] ?? 'সদস্য').toString();
              final amount = _number(tx['Amount']);
              final rawDate = (tx['Date'] ?? '').toString();
              final note = (tx['Note'] ?? tx['note'] ?? 'মাসিক জমা').toString();
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  radius: 17,
                  backgroundColor: Color(0xFFE9F8F0),
                  child: Icon(Icons.check_rounded, color: _green, size: 18),
                ),
                title: Text(name,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('$note • $rawDate',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: Text(
                  '৳ ${amount.toStringAsFixed(0)}',
                  style: const TextStyle(
                    color: _green,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final deposits = _monthDeposits;
    final names = _members.whereType<Map>()
        .map((m) => (m['Name'] ?? '').toString().trim())
        .where((n) => n.isNotEmpty).toSet().toList()..sort();
    return Scaffold(
      backgroundColor: const Color(0xFFF7F5FC),
      appBar: AppBar(
        title: const Text('জমা ব্যবস্থাপনা', style: TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: _purple,
        foregroundColor: Colors.white,
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : !_isAdmin
              ? _readOnlyView(deposits)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF6817D8), Color(0xFF3422C8)]),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: _purple.withOpacity(.2), blurRadius: 16, offset: const Offset(0, 7))],
                      ),
                      child: Row(children: [
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Text('নির্বাচিত মাসের মোট জমা', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          const SizedBox(height: 7),
                          Text('৳ ${_monthTotal.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 27, fontWeight: FontWeight.w900)),
                          const SizedBox(height: 4),
                          Text('${deposits.length} জন সদস্য জমা দিয়েছেন', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                        ])),
                        const Icon(Icons.savings_rounded, color: Color(0xFFFFD36A), size: 48),
                      ]),
                    ),
                    const SizedBox(height: 16),
                    _calendar(),
                    const SizedBox(height: 10),
                    Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: _green.withOpacity(.13))), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [const Icon(Icons.verified_rounded, color: _green, size: 19), const SizedBox(width: 7), const Expanded(child: Text('নির্বাচিত দিনের জমাদানকারী সদস্য', style: TextStyle(fontWeight: FontWeight.w800, color: Color(0xFF263247)))), Text('${_selectedDateDeposits.length} জন', style: const TextStyle(color: _green, fontWeight: FontWeight.w900))]),
                      const SizedBox(height: 9),
                      if (_selectedDateDeposits.isEmpty) const Text('এই তারিখে কোনো সদস্য জমা দেননি', style: TextStyle(color: Colors.black54, fontSize: 12)) else Wrap(spacing: 7, runSpacing: 7, children: _selectedDateDeposits.map((tx) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: const Color(0xFFE9F8F0), borderRadius: BorderRadius.circular(20)), child: Text((tx['MemberName'] ?? 'সদস্য').toString(), style: const TextStyle(color: _green, fontWeight: FontWeight.w700, fontSize: 12)))).toList()),
                    ])),
                    const SizedBox(height: 18),
                    const Text('সদস্যের জমা গ্রহণ', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF263247))),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(15),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                      child: Column(children: [
                        DropdownButtonFormField<String>(
                          value: _selectedMember,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'সদস্য নির্বাচন করুন', border: OutlineInputBorder()),
                          items: names.map((name) => DropdownMenuItem(value: name, child: Text(_hasPaid(name) ? '$name — জমা সম্পন্ন' : name, overflow: TextOverflow.ellipsis))).toList(),
                          onChanged: (value) => setState(() => _selectedMember = value),
                        ),
                        if (_selectedMember != null && _hasPaid(_selectedMember!))
                          const Padding(padding: EdgeInsets.only(top: 8), child: Align(alignment: Alignment.centerLeft, child: Text('এই সদস্যের এই মাসের জমা ইতিমধ্যে সম্পন্ন হয়েছে। দ্বিতীয় জমা গ্রহণ করা যাবে না।', style: TextStyle(color: Colors.red, fontSize: 12)))),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amount,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(labelText: 'জমার পরিমাণ (৳)', prefixIcon: Icon(Icons.payments_outlined), border: OutlineInputBorder()),
                        ),
                        const SizedBox(height: 14),
                        SizedBox(width: double.infinity, child: FilledButton.icon(
                          onPressed: _saving || _selectedMember == null || _hasPaid(_selectedMember!) ? null : _saveDeposit,
                          style: FilledButton.styleFrom(backgroundColor: _green, padding: const EdgeInsets.symmetric(vertical: 14)),
                          icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.check_circle_outline),
                          label: Text(_saving ? 'সংরক্ষণ হচ্ছে...' : 'জমা সংরক্ষণ করুন'),
                        )),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    Row(children: [
                      const Expanded(child: Text('এই মাসের জমার তালিকা', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: Color(0xFF263247)))),
                      Text('${deposits.length}টি', style: const TextStyle(color: _purple, fontWeight: FontWeight.w800)),
                    ]),
                    const SizedBox(height: 9),
                    if (deposits.isEmpty)
                      Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: const Center(child: Text('এই মাসে কোনো জমা পাওয়া যায়নি')))
                    else
                      ...deposits.map((tx) {
                        final amount = _number(tx['Amount']);
                        final date = (tx['Date'] ?? '').toString().split(' ').first;
                        return GestureDetector(
                          onLongPress: _isAdmin ? () => _showDepositActions(tx) : null,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15)),
                            child: Row(children: [
                              const CircleAvatar(backgroundColor: Color(0xFFE7F7EF), child: Icon(Icons.person_rounded, color: _green)),
                              const SizedBox(width: 10),
                              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text((tx['MemberName'] ?? 'সদস্য').toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
                                Text(date, style: const TextStyle(fontSize: 11, color: Colors.black54)),
                              ])),
                              Text('৳ ${amount.toStringAsFixed(0)}', style: const TextStyle(color: _green, fontWeight: FontWeight.w900)),
                            ]),
                          ),
                        );
                      }),
                    const SizedBox(height: 12),
                  ]),
                ),
    );
  }
}
