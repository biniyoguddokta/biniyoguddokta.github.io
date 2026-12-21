import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class LateFeeScreen extends StatefulWidget {
  const LateFeeScreen({super.key});
  @override
  State<LateFeeScreen> createState() => _LateFeeScreenState();
}

class _LateFeeScreenState extends State<LateFeeScreen> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  List<dynamic> _fees = [];
  List<dynamic> _members = [];
  bool _loading = true;
  bool _saving = false;
  bool _isAdmin = false;
  String? _memberName;
  String _status = 'Unpaid';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final role = (prefs.getString('userRole') ?? '').trim().toLowerCase();
      final results = await Future.wait([ApiService.getLateFees(), ApiService.getAllMembers()]);
      final fees = results[0] is List ? results[0] as List : <dynamic>[];
      final members = results[1] is List ? results[1] as List : <dynamic>[];
      if (!mounted) return;
      setState(() {
        _isAdmin = role == 'admin' || role == 'administrator';
        _fees = fees;
        _members = members;
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
      _message('বিলম্ব ফির তথ্য লোড করা যায়নি: $e', error: true);
    }
  }

  void _message(String value, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(value), backgroundColor: error ? Colors.red : Colors.green));
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', ''));
    if (_memberName == null || amount == null || amount <= 0) {
      _message('সদস্য নির্বাচন করে সঠিক পরিমাণ লিখুন।', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final member = _members.firstWhere((m) => (m['Name'] ?? m['name'] ?? '').toString() == _memberName);
      final result = await ApiService.addLateFee({
        'memberName': _memberName,
        'memberPhone': (member['Phone'] ?? member['phone'] ?? '').toString(),
        'amount': amount,
        'note': _note.text.trim(),
        'status': _status,
        'date': DateFormat('yyyy-MM-dd').format(DateTime.now()),
      });
      if (result['status'] != 'success') throw StateError(result['message']?.toString() ?? 'সংরক্ষণ হয়নি');
      _amount.clear();
      _note.clear();
      setState(() => _memberName = null);
      await _load();
      _message('বিলম্ব ফি সংরক্ষণ হয়েছে।');
    } catch (e) {
      _message('সংরক্ষণ করা যায়নি: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _changeStatus(Map fee) async {
    final id = (fee['id'] ?? fee['_docId'] ?? '').toString();
    if (id.isEmpty) return _message('রেকর্ড ID পাওয়া যায়নি।', error: true);
    final next = (fee['status'] ?? 'Unpaid') == 'Paid' ? 'Unpaid' : 'Paid';
    try {
      final result = await ApiService.updateLateFee({'id': id, 'status': next});
      if (result['status'] != 'success') throw StateError(result['message']?.toString() ?? 'আপডেট হয়নি');
      await _load();
    } catch (e) { _message('স্ট্যাটাস পরিবর্তন হয়নি: $e', error: true); }
  }

  Future<void> _delete(Map fee) async {
    final id = (fee['id'] ?? fee['_docId'] ?? '').toString();
    if (id.isEmpty) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('বিলম্ব ফি মুছবেন?'), content: const Text('এই হিস্ট্রি স্থায়ীভাবে মুছে যাবে।'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('বাতিল')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('মুছুন'))]));
    if (yes != true) return;
    try {
      final result = await ApiService.deleteLateFee(id);
      if (result['status'] != 'success') throw StateError(result['message']?.toString() ?? 'মুছা যায়নি');
      await _load();
    } catch (e) { _message('মুছতে সমস্যা: $e', error: true); }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF142F52);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(title: const Text('বিলম্ব ফি'), backgroundColor: navy, foregroundColor: Colors.white,
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
      body: _loading ? const Center(child: CircularProgressIndicator()) : Column(children: [
        if (_isAdmin) Container(
          color: Colors.white, padding: const EdgeInsets.all(14), child: Column(children: [
            DropdownButtonFormField<String>(value: _memberName, isExpanded: true,
              decoration: const InputDecoration(labelText: 'সদস্য নির্বাচন করুন', border: OutlineInputBorder()),
              items: _members.map((m) { final name = (m['Name'] ?? m['name'] ?? '').toString();
                return DropdownMenuItem(value: name, child: Text(name)); }).where((e) => e.value?.isNotEmpty == true).toList(),
              onChanged: (v) => setState(() => _memberName = v)),
            const SizedBox(height: 9),
            TextField(controller: _amount, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'বিলম্ব ফি (৳)', border: OutlineInputBorder())),
            const SizedBox(height: 9),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'কারণ / নোট', border: OutlineInputBorder())),
            const SizedBox(height: 9),
            DropdownButtonFormField<String>(value: _status, decoration: const InputDecoration(labelText: 'পরিশোধের অবস্থা', border: OutlineInputBorder()),
              items: const [DropdownMenuItem(value: 'Unpaid', child: Text('বাকি')), DropdownMenuItem(value: 'Paid', child: Text('পরিশোধিত'))],
              onChanged: (v) => setState(() => _status = v ?? 'Unpaid')),
            const SizedBox(height: 10),
            SizedBox(width: double.infinity, child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: navy, foregroundColor: Colors.white),
              onPressed: _saving ? null : _save, icon: const Icon(Icons.add), label: Text(_saving ? 'সংরক্ষণ হচ্ছে...' : 'বিলম্ব ফি যোগ করুন'))),
          ])),
        Expanded(child: _fees.isEmpty ? const Center(child: Text('কোনো বিলম্ব ফি হিস্ট্রি নেই')) : ListView.separated(
          padding: const EdgeInsets.all(12), itemCount: _fees.length, separatorBuilder: (_, __) => const SizedBox(height: 7),
          itemBuilder: (context, index) {
            final fee = Map<String, dynamic>.from(_fees[index] as Map);
            final paid = (fee['status'] ?? fee['Status'] ?? 'Unpaid').toString() == 'Paid';
            final name = (fee['memberName'] ?? fee['MemberName'] ?? 'সদস্য').toString();
            final amount = (fee['amount'] ?? fee['Amount'] ?? 0).toString();
            final date = (fee['date'] ?? fee['Date'] ?? '').toString();
            return Card(child: ListTile(
              leading: CircleAvatar(backgroundColor: (paid ? Colors.green : Colors.orange).withOpacity(.12), child: Icon(Icons.receipt_long, color: paid ? Colors.green : Colors.orange)),
              title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${fee['note'] ?? fee['Note'] ?? 'বিলম্ব ফি'}\n$date'),
              isThreeLine: true,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('৳ $amount', style: const TextStyle(fontWeight: FontWeight.bold, color: navy)),
                  Text(paid ? 'পরিশোধিত' : 'বাকি', style: TextStyle(fontSize: 11, color: paid ? Colors.green : Colors.orange)),
                ]),
                if (_isAdmin) PopupMenuButton<String>(onSelected: (v) { if (v == 'status') _changeStatus(fee); if (v == 'delete') _delete(fee); },
                  itemBuilder: (_) => [PopupMenuItem(value: 'status', child: Text(paid ? 'বাকি করুন' : 'পরিশোধিত করুন')), const PopupMenuItem(value: 'delete', child: Text('ডিলিট'))]),
              ]),
            ));
          })),
      ]),
    );
  }
}
