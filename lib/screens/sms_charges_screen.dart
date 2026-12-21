import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class SmsChargesScreen extends StatefulWidget {
  const SmsChargesScreen({super.key});
  @override
  State<SmsChargesScreen> createState() => _SmsChargesScreenState();
}

class _SmsChargesScreenState extends State<SmsChargesScreen> {
  List<dynamic> _items = [];
  bool _loading = true;
  bool _admin = false;
  static const _navy = Color(0xFF142F52);

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final role = (prefs.getString('userRole') ?? '').trim().toLowerCase();
      final data = await ApiService.getSmsCharges();
      if (!mounted) return;
      setState(() {
        _admin = role == 'admin' || role == 'administrator';
        _items = data is List ? data : [];
        _loading = false;
      });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  void _msg(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? Colors.red : Colors.green));
  }

  Future<void> _edit([Map<String, dynamic>? item]) async {
    final title = TextEditingController(text: (item?['title'] ?? '').toString());
    final rate = TextEditingController(text: (item?['rate'] ?? '').toString());
    final detail = TextEditingController(text: (item?['description'] ?? '').toString());
    final formKey = GlobalKey<FormState>();
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: Text(item == null ? 'নতুন SMS চার্জ' : 'চার্জ সম্পাদনা'),
      content: Form(key: formKey, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextFormField(controller: title, decoration: const InputDecoration(labelText: 'শিরোনাম'), validator: (v) => v == null || v.trim().isEmpty ? 'শিরোনাম লিখুন' : null),
        TextFormField(controller: rate, decoration: const InputDecoration(labelText: 'রেট / চার্জ'), validator: (v) => v == null || v.trim().isEmpty ? 'রেট লিখুন' : null),
        TextFormField(controller: detail, maxLines: 3, decoration: const InputDecoration(labelText: 'সংক্ষিপ্ত বিবরণ')),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('বাতিল')),
        ElevatedButton(onPressed: () { if (formKey.currentState!.validate()) Navigator.pop(c, true); }, child: const Text('সেভ'))],
    ));
    if (ok == true) {
      try {
        final result = await ApiService.saveSmsCharge({
          if (item != null) 'id': item['id'] ?? item['_docId'],
          'title': title.text.trim(), 'rate': rate.text.trim(), 'description': detail.text.trim(),
        });
        if (result['status'] != 'success') throw StateError(result['message']?.toString() ?? 'সেভ হয়নি');
        await _load(); _msg('চার্জ সংরক্ষণ হয়েছে।');
      } catch (e) { _msg('সংরক্ষণ হয়নি: $e', error: true); }
    }
    title.dispose(); rate.dispose(); detail.dispose();
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = (item['id'] ?? item['_docId'] ?? '').toString();
    if (id.isEmpty) return;
    final yes = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('চার্জ মুছবেন?'), content: Text('${item['title'] ?? ''} মুছে ফেলা হবে।'),
      actions: [TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('না')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('মুছুন'))]));
    if (yes != true) return;
    try { final r = await ApiService.deleteSmsCharge(id); if (r['status'] != 'success') throw StateError(r['message']?.toString() ?? 'ডিলিট হয়নি'); await _load(); }
    catch (e) { _msg('ডিলিট হয়নি: $e', error: true); }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F7FA),
    appBar: AppBar(title: const Text('SMS চার্জ তালিকা'), backgroundColor: _navy, foregroundColor: Colors.white,
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]),
    floatingActionButton: _admin ? FloatingActionButton.extended(backgroundColor: _navy, foregroundColor: Colors.white,
      onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('চার্জ যোগ')) : null,
    body: _loading ? const Center(child: CircularProgressIndicator()) : _items.isEmpty
      ? const Center(child: Text('এখনো কোনো SMS চার্জ যোগ করা হয়নি।'))
      : ListView.separated(padding: const EdgeInsets.all(14), itemCount: _items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (context, i) {
          final item = Map<String, dynamic>.from(_items[i] as Map);
          return Card(child: ListTile(
            leading: const CircleAvatar(backgroundColor: Color(0xFFEAF0FA), child: Icon(Icons.sms_outlined, color: _navy)),
            title: Text((item['title'] ?? 'SMS চার্জ').toString(), style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text((item['description'] ?? '').toString()),
            trailing: _admin ? PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _edit(item); if (v == 'delete') _delete(item); },
              itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('এডিট')), PopupMenuItem(value: 'delete', child: Text('ডিলিট'))])
              : Text((item['rate'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.bold, color: _navy)),
          ));
        }),
  );
}
