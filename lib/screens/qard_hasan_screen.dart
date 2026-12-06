import 'package:flutter/material.dart';
import '../services/qard_hasan_service.dart';

class QardHasanScreen extends StatefulWidget {
  const QardHasanScreen({super.key, this.userRole = 'Member'});

  final String userRole;

  @override
  State<QardHasanScreen> createState() => _QardHasanScreenState();
}

class _QardHasanScreenState extends State<QardHasanScreen> {
  static const Color _green = Color(0xFF16513A);
  static const Color _darkGreen = Color(0xFF0D3524);
  static const Color _gold = Color(0xFFC8A045);
  static const Color _cream = Color(0xFFFAF7EF);

  late Future<Map<String, dynamic>> _data;
  bool _busy = false;

  bool get _isAdmin {
    final role = widget.userRole.trim().toLowerCase();
    return role == 'admin' || role == 'administrator';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = QardHasanService.getDashboard();
  }

  Future<void> _reload() async {
    setState(_load);
    await _data;
  }

  String _money(dynamic value) {
    final amount = value is num ? value.toDouble() :
        double.tryParse((value ?? '0').toString()) ?? 0;
    return '৳ ${amount.toStringAsFixed(0)}';
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _runBusy(Future<void> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      _message(success);
      await _reload();
    } catch (error) {
      _message('কাজটি সম্পন্ন হয়নি: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _newApplication() async {
    if (!_isAdmin) return;
    try {
      final members = await QardHasanService.getMembers();
      if (!mounted) return;
      if (members.isEmpty) {
        _message('Firestore-এ কোনো সক্রিয় সদস্য পাওয়া যায়নি।');
        return;
      }

      Map<String, dynamic>? selected;
      final amount = TextEditingController();
      final purpose = TextEditingController();
      final months = TextEditingController(text: '6');
      final formKey = GlobalKey<FormState>();

      final confirmed = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => StatefulBuilder(
          builder: (sheetContext, setSheetState) => Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            ),
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              decoration: const BoxDecoration(
                color: _cream,
                borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Form(
                key: formKey,
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black12,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'নতুন কর্জের আবেদন',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: _darkGreen,
                      ),
                    ),
                    const SizedBox(height: 15),
                    DropdownButtonFormField<Map<String, dynamic>>(
                      isExpanded: true,
                      decoration: _decoration('অ্যাপের সক্রিয় সদস্য নির্বাচন'),
                      items: members.map((member) {
                        return DropdownMenuItem<Map<String, dynamic>>(
                          value: member,
                          child: Text(
                            '${member['name']} • ${member['phone']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) =>
                          setSheetState(() => selected = value),
                      validator: (value) =>
                          value == null ? 'একজন সদস্য নির্বাচন করুন' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amount,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: _decoration('ঋণের পরিমাণ (৳)'),
                      validator: (value) {
                        final parsed = _parseAmount(value);
                        return parsed == null || parsed <= 0
                            ? 'সঠিক পরিমাণ লিখুন'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: months,
                      keyboardType: TextInputType.number,
                      decoration: _decoration('পরিশোধের মেয়াদ (মাস)'),
                      validator: (value) {
                        final parsed = int.tryParse((value ?? '').trim());
                        return parsed == null || parsed < 1
                            ? 'সঠিক মেয়াদ লিখুন'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: purpose,
                      maxLines: 3,
                      decoration: _decoration('ঋণের উদ্দেশ্য'),
                      validator: (value) => (value ?? '').trim().isEmpty
                          ? 'ঋণের উদ্দেশ্য লিখুন'
                          : null,
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: _green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () {
                          if (formKey.currentState?.validate() == true &&
                              selected != null) {
                            Navigator.pop(sheetContext, true);
                          }
                        },
                        child: const Text(
                          'আবেদন সংরক্ষণ',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      if (confirmed == true && selected != null) {
        final parsedAmount = _parseAmount(amount.text)!;
        final parsedMonths = int.parse(months.text.trim());
        await _runBusy(
          () => QardHasanService.submitApplication(
            member: selected!,
            amount: parsedAmount,
            purpose: purpose.text,
            months: parsedMonths,
          ),
          'কর্জের আবেদন সংরক্ষিত হয়েছে।',
        );
      }
      amount.dispose();
      purpose.dispose();
      months.dispose();
    } catch (error) {
      _message('সদস্যের তালিকা লোড হয়নি: $error');
    }
  }

  double? _parseAmount(String? value) => double.tryParse(
        (value ?? '').replaceAll(',', '').trim(),
      );

  Future<void> _disburse(Map<String, dynamic> loan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ঋণ বিতরণ নিশ্চিত করুন'),
        content: Text(
          '${loan['memberName'] ?? 'সদস্য'} • ${_money(loan['amount'])}\n'
          'বিতরণ করলে এই অর্থ মোট সম্পদ থেকে খরচ হিসেবে বাদ যাবে।',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ফিরে যান'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('বিতরণ নিশ্চিত করুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _runBusy(
      () => QardHasanService.approveAndDisburse(loan),
      'ঋণ বিতরণ সম্পন্ন হয়েছে। মোট সম্পদ থেকে অর্থ বাদ হয়েছে।',
    );
  }

  Future<void> _reject(Map<String, dynamic> loan) async {
    final reasonController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('আবেদন বাতিল'),
        content: TextField(
          controller: reasonController,
          maxLines: 2,
          decoration: _decoration('বাতিলের কারণ (ঐচ্ছিক)'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('ফিরে যান'),
          ),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('বাতিল করুন'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _runBusy(
        () => QardHasanService.rejectApplication(
          loanId: (loan['id'] ?? '').toString(),
          reason: reasonController.text,
        ),
        'আবেদন বাতিল করা হয়েছে।',
      );
    }
    reasonController.dispose();
  }

  Future<void> _collect(Map<String, dynamic> loan) async {
    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    final due = _parseAmount(
          (loan['outstandingAmount'] ??
                  (_parseAmount('${loan['amount']}')! -
                      _parseAmount('${loan['paidAmount'] ?? 0}')!))
              .toString(),
        ) ??
        0;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${loan['memberName'] ?? 'সদস্য'} • কিস্তি আদায়'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text('বর্তমান বকেয়া ${_money(due)}'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _decoration('আদায়ের পরিমাণ (৳)'),
                validator: (value) {
                  final parsed = _parseAmount(value);
                  if (parsed == null || parsed <= 0) return 'সঠিক পরিমাণ লিখুন';
                  if (parsed > due) return 'বকেয়ার চেয়ে বেশি আদায় করা যাবে না';
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: noteController,
                decoration: _decoration('নোট (ঐচ্ছিক)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState?.validate() == true) {
                Navigator.pop(dialogContext, true);
              }
            },
            child: const Text('আদায় সংরক্ষণ'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await _runBusy(
        () => QardHasanService.collectPayment(
          loan: loan,
          amount: _parseAmount(amountController.text)!,
          note: noteController.text,
        ),
        'কিস্তি আদায় হয়েছে। মোট সম্পদে অর্থ যোগ হয়েছে।',
      );
    }
    amountController.dispose();
    noteController.dispose();
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE8E0D0)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
          borderSide: const BorderSide(color: Color(0xFFE8E0D0)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _cream,
      appBar: AppBar(
        title: const Text(
          'কর্জে হাসানা',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: _darkGreen,
        elevation: 0,
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _green),
            );
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_rounded,
                        size: 42, color: Colors.black38),
                    const SizedBox(height: 10),
                    Text(
                      'ডেটা লোড হয়নি\n${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('আবার চেষ্টা করুন'),
                    ),
                  ],
                ),
              ),
            );
          }

          final data = snapshot.data ?? <String, dynamic>{};
          final pending = _asMaps(data['pendingLoans']);
          final active = _asMaps(data['activeLoans']);
          final completed = _asMaps(data['completedLoans']);
          final payments = _asMaps(data['payments']);

          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _verseCard(),
                const SizedBox(height: 18),
                const Text(
                  'আর্থিক সারসংক্ষেপ',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _darkGreen,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  childAspectRatio: 1.85,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  children: [
                    _stat('মোট বিতরণ', _money(data['disbursed']),
                        Icons.call_made_rounded),
                    _stat('মোট আদায়', _money(data['recovered']),
                        Icons.call_received_rounded),
                    _stat('বর্তমান বকেয়া', _money(data['outstanding']),
                        Icons.account_balance_wallet_rounded),
                    _stat('অপেক্ষমাণ আবেদন', '${pending.length}টি',
                        Icons.pending_actions_rounded),
                  ],
                ),
                if (_isAdmin) ...[
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _busy ? null : _newApplication,
                      icon: const Icon(Icons.add_circle_outline),
                      label: const Text(
                        'নতুন কর্জের আবেদন',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _green,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                _sectionTitle('অপেক্ষমাণ আবেদন', pending.length),
                if (pending.isEmpty)
                  _empty('কোনো অপেক্ষমাণ আবেদন নেই')
                else
                  ...pending.map((loan) => _loanCard(loan, type: 'pending')),
                const SizedBox(height: 18),
                _sectionTitle('চলমান ঋণ', active.length),
                if (active.isEmpty)
                  _empty('কোনো চলমান ঋণ নেই')
                else
                  ...active.map((loan) => _loanCard(loan, type: 'active')),
                const SizedBox(height: 18),
                _sectionTitle('সম্পন্ন ঋণ', completed.length),
                if (completed.isEmpty)
                  _empty('এখনো কোনো ঋণ সম্পন্ন হয়নি')
                else
                  ...completed.map((loan) => _loanCard(loan, type: 'completed')),
                const SizedBox(height: 18),
                _sectionTitle('আদায়ের ইতিহাস', payments.length),
                if (payments.isEmpty)
                  _empty('এখনো কোনো কিস্তি আদায় হয়নি')
                else
                  ...payments.map(_paymentCard),
                const SizedBox(height: 20),
                const Text(
                  'শরিয়াহ নির্দেশনা',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: _darkGreen,
                  ),
                ),
                const SizedBox(height: 9),
                _principleCard(),
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Center(
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: _green,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  List<Map<String, dynamic>> _asMaps(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Widget _verseCard() => Container(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [_green, _darkGreen],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(23),
          boxShadow: [
            BoxShadow(
              color: _green.withOpacity(.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: const Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.menu_book_rounded, color: _gold, size: 17),
                SizedBox(width: 7),
                Text(
                  'পবিত্র কুরআনের নির্দেশনা',
                  style: TextStyle(
                    color: _gold,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            SizedBox(height: 18),
            Text(
              'مَنْ ذَا الَّذِي يُقْرِضُ اللَّهَ قَرْضًا حَسَنًا فَيُضَاعِفَهُ لَهُ أَضْعَافًا كَثِيرَةً',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: 'Amiri',
                fontSize: 23,
                height: 1.9,
                color: Colors.white,
              ),
            ),
            SizedBox(height: 14),
            SizedBox(width: 42, child: Divider(color: _gold, thickness: 2)),
            SizedBox(height: 14),
            Text(
              '“কে আছে, যে আল্লাহকে উত্তম ঋণ প্রদান করবে? তাহলে তিনি তার জন্য তা বহুগুণে বৃদ্ধি করে দেবেন।”',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, height: 1.7, fontSize: 14),
            ),
            SizedBox(height: 10),
            Text(
              'সূরা আল-বাকারা • আয়াত ২৪৫',
              style: TextStyle(
                color: _gold,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ),
      );

  Widget _stat(String title, String value, IconData icon) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEFE8D8)),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFF4E9CE),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(icon, color: _green, size: 19),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Color(0xFF6B7A72), fontSize: 11)),
                  const SizedBox(height: 4),
                  FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value,
                      style: const TextStyle(
                        color: _darkGreen,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _sectionTitle(String title, int count) => Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: _darkGreen,
            ),
          ),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFECE5D5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '$count',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: _green,
              ),
            ),
          ),
        ],
      );

  Widget _empty(String message) => Container(
        margin: const EdgeInsets.only(top: 9),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF78857E)),
        ),
      );

  Widget _loanCard(Map<String, dynamic> loan, {required String type}) {
    final amount = _parseAmount('${loan['amount'] ?? 0}') ?? 0;
    final paid = _parseAmount('${loan['paidAmount'] ?? 0}') ?? 0;
    final due = _parseAmount('${loan['outstandingAmount'] ?? (amount - paid)}') ??
        (amount - paid);
    final pending = type == 'pending';
    final completed = type == 'completed';
    final double progress = amount <= 0
        ? 0.0
        : (paid / amount).clamp(0.0, 1.0).toDouble();

    return Container(
      margin: const EdgeInsets.only(top: 9),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEFE8D8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${loan['memberName'] ?? 'সদস্য'}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _darkGreen,
                    fontSize: 14,
                  ),
                ),
              ),
              Text(
                _money(amount),
                style: const TextStyle(
                  fontWeight: FontWeight.w900,
                  color: _green,
                  fontSize: 15,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${loan['memberPhone'] ?? ''} • ${loan['purpose'] ?? ''}',
            style: const TextStyle(fontSize: 11, color: Color(0xFF78857E)),
          ),
          if (!pending) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: const Color(0xFFECE8DF),
                color: _green,
              ),
            ),
            const SizedBox(height: 7),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'আদায়: ${_money(paid)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: _green,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  completed ? 'সম্পন্ন' : 'বকেয়া: ${_money(due)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF9A6A21),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
          if (_isAdmin && pending) ...[
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 6,
              children: [
                TextButton.icon(
                  onPressed: _busy ? null : () => _reject(loan),
                  icon: const Icon(Icons.close_rounded, size: 17),
                  label: const Text('বাতিল'),
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                ),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : () => _disburse(loan),
                  icon: const Icon(Icons.account_balance_wallet_outlined,
                      size: 17),
                  label: const Text('অনুমোদন ও বিতরণ'),
                ),
              ],
            ),
          ],
          if (_isAdmin && type == 'active') ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _busy || due <= 0 ? null : () => _collect(loan),
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: const Text('কিস্তি আদায়'),
                style: OutlinedButton.styleFrom(foregroundColor: _green),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _paymentCard(Map<String, dynamic> payment) => Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEFE8D8)),
        ),
        child: Row(
          children: [
            Container(
              width: 37,
              height: 37,
              decoration: BoxDecoration(
                color: const Color(0xFFE8F1EA),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(Icons.south_west_rounded,
                  color: _green, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${payment['memberName'] ?? 'সদস্য'}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _darkGreen,
                    ),
                  ),
                  if ((payment['note'] ?? '').toString().trim().isNotEmpty)
                    Text(
                      payment['note'].toString(),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF78857E),
                      ),
                    ),
                ],
              ),
            ),
            Text(
              '+ ${_money(payment['amount'])}',
              style: const TextStyle(
                color: _green,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      );

  Widget _principleCard() => Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFEFE8D8)),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'কর্জে হাসানা হলো সুদমুক্ত ঋণ। ঋণগ্রহীতা মূল অর্থ ফেরত দেবেন; ঋণের শর্ত হিসেবে অতিরিক্ত অর্থ বা সুবিধা নেওয়া যাবে না।',
              style: TextStyle(
                height: 1.65,
                fontSize: 12.5,
                color: Color(0xFF53645A),
              ),
            ),
            SizedBox(height: 8),
            Text(
              'ঋণ পরিশোধে অসচ্ছল ব্যক্তিকে সময় দেওয়া উচিত। • সূরা আল-বাকারা, আয়াত ২৮০',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: _green,
              ),
            ),
          ],
        ),
      );
}
