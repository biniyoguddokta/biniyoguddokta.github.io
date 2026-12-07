import 'package:flutter/material.dart';
import '../services/online_business_service.dart';

class OnlineBusinessPage extends StatefulWidget {
  const OnlineBusinessPage({super.key, this.isAdmin = false, this.businessName = 'অনলাইন ব্যবসা', this.userName = ''});
  final bool isAdmin;
  final String businessName;
  final String userName;

  @override
  State<OnlineBusinessPage> createState() => _OnlineBusinessPageState();
}

class _OnlineBusinessPageState extends State<OnlineBusinessPage> {
  static const _green = Color(0xFF087A55);
  static const _dark = Color(0xFF103C35);
  static const _bg = Color(0xFFF3F6F5);
  bool _loading = true;
  String? _error;
  String _section = 'ড্যাশবোর্ড';
  Map<String, List<Map<String, dynamic>>> _data = {};

  List<Map<String, dynamic>> get _products => _data['products'] ?? [];
  List<Map<String, dynamic>> get _customers => _data['customers'] ?? [];
  List<Map<String, dynamic>> get _suppliers => _data['suppliers'] ?? [];
  List<Map<String, dynamic>> get _orders => _data['orders'] ?? [];
  List<Map<String, dynamic>> get _expenses => _data['expenses'] ?? [];
  double _n(dynamic v) => OnlineBusinessService.number(v);
  String _s(dynamic v) => OnlineBusinessService.text(v);
  String _money(double v) => '৳ ${v.toStringAsFixed(2)}';

  final _menus = const [
    ('ড্যাশবোর্ড', Icons.dashboard_rounded),
    ('পণ্য ও স্টক', Icons.inventory_2_rounded),
    ('অর্ডার', Icons.shopping_bag_rounded),
    ('গ্রাহক', Icons.groups_rounded),
    ('সাপ্লায়ার', Icons.local_shipping_rounded),
    ('আয়-ব্যয়', Icons.account_balance_wallet_rounded),
    ('ডেলিভারি', Icons.delivery_dining_rounded),
    ('রিপোর্ট', Icons.analytics_rounded),
  ];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final result = await OnlineBusinessService.loadAll();
      if (mounted) setState(() { _data = result; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try { await action(); await _load(); _message(success); }
    catch (e) { _message('কাজটি সম্পন্ন হয়নি: $e'); }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: _dark, foregroundColor: Colors.white, elevation: 0,
        title: Text(widget.businessName, style: const TextStyle(fontWeight: FontWeight.w800)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      drawer: Drawer(child: SafeArea(child: Column(children: [
        Container(width: double.infinity, padding: const EdgeInsets.all(22), color: _dark,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.storefront_rounded, color: Color(0xFF8BE0B8), size: 36),
            const SizedBox(height: 12), Text(widget.businessName, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
            Text(widget.isAdmin ? 'ADMIN MODE' : 'MEMBER • VIEW ONLY', style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ])),
        Expanded(child: ListView(children: _menus.map((m) => ListTile(
          selected: _section == m.$1, leading: Icon(m.$2, color: _section == m.$1 ? _green : Colors.blueGrey),
          title: Text(m.$1), onTap: () { Navigator.pop(context); setState(() => _section = m.$1); },
        )).toList())),
      ]))),
      floatingActionButton: widget.isAdmin && _section != 'ড্যাশবোর্ড' && _section != 'রিপোর্ট'
          ? FloatingActionButton.extended(backgroundColor: _green, foregroundColor: Colors.white,
              onPressed: _addCurrent, icon: const Icon(Icons.add_rounded), label: const Text('নতুন যোগ করুন')) : null,
      body: _loading ? const Center(child: CircularProgressIndicator())
          : _error != null ? _errorView() : RefreshIndicator(onRefresh: _load, child: _body()),
    );
  }

  Widget _errorView() => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.cloud_off_rounded, size: 48, color: Colors.redAccent), const SizedBox(height: 12),
    const Text('Firestore থেকে ডাটা লোড করা যায়নি', style: TextStyle(fontWeight: FontWeight.bold)),
    const SizedBox(height: 8), Text(_error!, textAlign: TextAlign.center), const SizedBox(height: 12),
    FilledButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
  ])));

  Widget _body() {
    switch (_section) {
      case 'পণ্য ও স্টক': return _productList();
      case 'অর্ডার': return _orderList();
      case 'গ্রাহক': return _partyList(true);
      case 'সাপ্লায়ার': return _partyList(false);
      case 'আয়-ব্যয়': return _accounts();
      case 'ডেলিভারি': return _simpleList(_data['deliveries'] ?? [], 'ডেলিভারি', Icons.delivery_dining_rounded);
      case 'রিপোর্ট': return _reports();
      default: return _dashboard();
    }
  }

  Widget _dashboard() {
    final sales = _orders.where((e) => _s(e['type']) == 'বিক্রয়').fold<double>(0, (s, e) => s + _n(e['totalAmount']));
    final purchase = _orders.where((e) => _s(e['type']) == 'ক্রয়').fold<double>(0, (s, e) => s + _n(e['totalAmount']));
    final due = _orders.fold<double>(0, (s, e) => s + _n(e['dueAmount']));
    final stock = _products.fold<double>(0, (s, e) => s + _n(e['stockQty']));
    return ListView(padding: const EdgeInsets.all(16), children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [_dark, _green]), borderRadius: BorderRadius.circular(22)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('অনলাইন ব্যবসা ব্যবস্থাপনা', style: TextStyle(color: Colors.white70)), const SizedBox(height: 8),
        Text(widget.userName.isEmpty ? 'ব্যবসার সারসংক্ষেপ' : 'স্বাগতম, ${widget.userName}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 14), Text('পণ্য, অর্ডার, গ্রাহক ও হিসাব এক জায়গায়', style: TextStyle(color: Colors.white.withOpacity(.85))),
      ])),
      const SizedBox(height: 16),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.55, children: [
        _stat('মোট বিক্রয়', _money(sales), Icons.trending_up_rounded, const Color(0xFF078A55)),
        _stat('মোট ক্রয়', _money(purchase), Icons.shopping_cart_rounded, const Color(0xFF2875C7)),
        _stat('মোট স্টক', '${stock.toStringAsFixed(0)} পিস', Icons.inventory_2_rounded, const Color(0xFF7951B5)),
        _stat('বকেয়া', _money(due), Icons.account_balance_wallet_rounded, const Color(0xFFD18B18)),
      ]),
      const SizedBox(height: 18), _sectionTitle('দ্রুত এক্সেস'),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 4, childAspectRatio: .85, children: _menus.skip(1).take(4).map((m) => InkWell(onTap: () => setState(() => _section = m.$1), child: Column(children: [CircleAvatar(radius: 25, backgroundColor: _green.withOpacity(.10), child: Icon(m.$2, color: _green)), const SizedBox(height: 7), Text(m.$1, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))]))).toList()),
      const SizedBox(height: 16), _sectionTitle('সাম্প্রতিক অর্ডার'),
      ..._orders.reversed.take(5).map(_orderTile),
      if (_orders.isEmpty) _empty('এখনো কোনো অর্ডার নেই'),
    ]);
  }

  Widget _stat(String title, String value, IconData icon, Color color) => Container(padding: const EdgeInsets.all(13), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(17), boxShadow: [BoxShadow(color: color.withOpacity(.18), blurRadius: 10, offset: const Offset(0, 4))]), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Icon(icon, color: Colors.white, size: 25), Text(title, style: const TextStyle(color: Colors.white70, fontSize: 11)), FittedBox(alignment: Alignment.centerLeft, child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)))]));
  Widget _sectionTitle(String value) => Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: _dark)));
  Widget _card({required Widget child}) => Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(15), border: Border.all(color: const Color(0xFFE6ECE9))), child: child);
  Widget _empty(String value) => Padding(padding: const EdgeInsets.all(28), child: Center(child: Text(value, style: const TextStyle(color: Colors.blueGrey))));

  Widget _productList() => ListView(padding: const EdgeInsets.all(14), children: [
    _sectionTitle('পণ্য ও স্টক • ${_products.length}টি'),
    ..._products.map((p) => _card(child: Row(children: [const CircleAvatar(backgroundColor: Color(0xFFE6F3EE), child: Icon(Icons.inventory_2_rounded, color: _green)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(p['name']), style: const TextStyle(fontWeight: FontWeight.bold)), Text('স্টক: ${_n(p['stockQty'])} • ক্রয়: ${_money(_n(p['costPrice']))} • বিক্রয়: ${_money(_n(p['sellPrice']))}', style: const TextStyle(fontSize: 12, color: Colors.blueGrey))])), if (widget.isAdmin) PopupMenuButton<String>(onSelected: (v) { if (v == 'edit') _productDialog(existing: p); if (v == 'delete') _confirmDelete(OnlineBusinessService.products, _s(p['id'])); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('সম্পাদনা')), PopupMenuItem(value: 'delete', child: Text('মুছুন'))])]))),
    if (_products.isEmpty) _empty('কোনো পণ্য যোগ করা হয়নি'),
  ]);

  Widget _partyList(bool customer) {
    final rows = customer ? _customers : _suppliers;
    return ListView(padding: const EdgeInsets.all(14), children: [
      _sectionTitle('${customer ? 'গ্রাহক' : 'সাপ্লায়ার'} • ${rows.length} জন'),
      ...rows.map((p) => _card(child: Row(children: [CircleAvatar(backgroundColor: const Color(0xFFE6F3EE), child: Icon(customer ? Icons.person_rounded : Icons.local_shipping_rounded, color: _green)), const SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_s(p['name']), style: const TextStyle(fontWeight: FontWeight.bold)), Text(_s(p['phone']), style: const TextStyle(color: Colors.blueGrey, fontSize: 12))])), if (widget.isAdmin) PopupMenuButton<String>(onSelected: (v) { final col = customer ? OnlineBusinessService.customers : OnlineBusinessService.suppliers; if (v == 'edit') _partyDialog(customer, existing: p); if (v == 'delete') _confirmDelete(col, _s(p['id'])); }, itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('সম্পাদনা')), PopupMenuItem(value: 'delete', child: Text('মুছুন'))])]))),
      if (rows.isEmpty) _empty('কোনো তথ্য নেই'),
    ]);
  }

  Widget _orderList() => ListView(padding: const EdgeInsets.all(14), children: [
    _sectionTitle('সকল অর্ডার • ${_orders.length}টি'),
    ..._orders.reversed.map(_orderTile), if (_orders.isEmpty) _empty('কোনো অর্ডার নেই'),
  ]);

  Widget _orderTile(Map<String, dynamic> o) => _card(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [Expanded(child: Text('${_s(o['type'])} • ${_s(o['partyName'])}', style: const TextStyle(fontWeight: FontWeight.bold))), Text(_money(_n(o['totalAmount'])), style: const TextStyle(fontWeight: FontWeight.w800, color: _green))]),
    const SizedBox(height: 6), Text('পরিশোধ: ${_money(_n(o['paidAmount']))}   বকেয়া: ${_money(_n(o['dueAmount']))}', style: const TextStyle(fontSize: 12, color: Colors.blueGrey)),
    const SizedBox(height: 7), Row(children: [Chip(label: Text(_s(o['paymentStatus']).isEmpty ? '—' : _s(o['paymentStatus']), style: const TextStyle(fontSize: 10)), visualDensity: VisualDensity.compact), const Spacer(), if (widget.isAdmin && _n(o['dueAmount']) > 0) TextButton.icon(onPressed: () => _paymentDialog(o), icon: const Icon(Icons.payments_outlined, size: 17), label: const Text('পেমেন্ট'))]),
  ]));

  Widget _accounts() => ListView(padding: const EdgeInsets.all(14), children: [
    _sectionTitle('ব্যয়ের তালিকা'),
    ..._expenses.reversed.map((e) => _card(child: ListTile(contentPadding: EdgeInsets.zero, leading: const CircleAvatar(child: Icon(Icons.receipt_long)), title: Text(_s(e['title'])), subtitle: Text(_s(e['category'])), trailing: Text(_money(_n(e['amount'])), style: const TextStyle(fontWeight: FontWeight.bold))))),
    if (_expenses.isEmpty) _empty('কোনো ব্যয় নেই'),
  ]);

  Widget _reports() {
    final sales = _orders.where((e) => _s(e['type']) == 'বিক্রয়').fold<double>(0, (s, e) => s + _n(e['totalAmount']));
    final purchases = _orders.where((e) => _s(e['type']) == 'ক্রয়').fold<double>(0, (s, e) => s + _n(e['totalAmount']));
    final paid = _orders.fold<double>(0, (s, e) => s + _n(e['paidAmount']));
    final due = _orders.fold<double>(0, (s, e) => s + _n(e['dueAmount']));
    return ListView(padding: const EdgeInsets.all(16), children: [
      _sectionTitle('ব্যবসার আর্থিক সারসংক্ষেপ'),
      _reportRow('মোট বিক্রয়', sales), _reportRow('মোট ক্রয়', purchases), _reportRow('মোট আদায়/পরিশোধ', paid), _reportRow('মোট বকেয়া', due),
      _reportRow('মোট ব্যয়', _expenses.fold<double>(0, (s, e) => s + _n(e['amount']))),
      const SizedBox(height: 12), const Text('নোট: লাভের সঠিক হিসাবের জন্য পণ্যের ক্রয়মূল্য, বিক্রয়মূল্য এবং রিটার্নের তথ্য সম্পূর্ণ থাকতে হবে.', style: TextStyle(color: Colors.blueGrey, fontSize: 12)),
    ]);
  }
  Widget _reportRow(String title, double amount) => _card(child: Row(children: [Expanded(child: Text(title)), Text(_money(amount), style: const TextStyle(fontWeight: FontWeight.w800, color: _dark))]));

  Widget _simpleList(List<Map<String, dynamic>> rows, String title, IconData icon) => ListView(padding: const EdgeInsets.all(14), children: [
    _sectionTitle('$title • ${rows.length}টি'),
    ...rows.map((r) => _card(child: ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon, color: _green), title: Text(_s(r['name']).isEmpty ? _s(r['title']) : _s(r['name'])), subtitle: Text(_s(r['status']))))),
    if (rows.isEmpty) _empty('কোনো তথ্য নেই'),
  ]);

  void _addCurrent() {
    switch (_section) {
      case 'পণ্য ও স্টক': _productDialog(); break;
      case 'গ্রাহক': _partyDialog(true); break;
      case 'সাপ্লায়ার': _partyDialog(false); break;
      case 'অর্ডার': _tradeDialog(); break;
      case 'আয়-ব্যয়': _expenseDialog(); break;
      case 'ডেলিভারি': _deliveryDialog(); break;
    }
  }

  Future<void> _productDialog({Map<String, dynamic>? existing}) async {
    final name = TextEditingController(text: _s(existing?['name']));
    final sku = TextEditingController(text: _s(existing?['sku']));
    final cost = TextEditingController(text: existing == null ? '' : _n(existing['costPrice']).toString());
    final price = TextEditingController(text: existing == null ? '' : _n(existing['sellPrice']).toString());
    final stock = TextEditingController(text: existing == null ? '0' : _n(existing['stockQty']).toString());
    final ok = await _formDialog('পণ্যের তথ্য', [
      _field(name, 'পণ্যের নাম'), _field(sku, 'SKU / কোড'), _field(cost, 'ক্রয়মূল্য', number: true), _field(price, 'বিক্রয়মূল্য', number: true), _field(stock, 'স্টক পরিমাণ', number: true),
    ]);
    if (ok == true) await _run(() => OnlineBusinessService.saveProduct({'id': _s(existing?['id']), 'name': name.text.trim(), 'sku': sku.text.trim(), 'costPrice': _n(cost.text), 'sellPrice': _n(price.text), 'stockQty': _n(stock.text)}), 'পণ্য সংরক্ষণ হয়েছে');
  }

  Future<void> _partyDialog(bool customer, {Map<String, dynamic>? existing}) async {
    final name = TextEditingController(text: _s(existing?['name']));
    final phone = TextEditingController(text: _s(existing?['phone']));
    final address = TextEditingController(text: _s(existing?['address']));
    final ok = await _formDialog(customer ? 'গ্রাহকের তথ্য' : 'সাপ্লায়ারের তথ্য', [_field(name, 'নাম'), _field(phone, 'মোবাইল'), _field(address, 'ঠিকানা')]);
    if (ok == true) {
      final data = {'id': _s(existing?['id']), 'name': name.text.trim(), 'phone': phone.text.trim(), 'address': address.text.trim()};
      await _run(() => customer ? OnlineBusinessService.saveCustomer(data) : OnlineBusinessService.saveSupplier(data), 'তথ্য সংরক্ষণ হয়েছে');
    }
  }

  Future<void> _tradeDialog() async {
    if (_products.isEmpty) { _message('আগে পণ্য যোগ করুন।'); return; }
    final partyName = TextEditingController();
    final qty = TextEditingController(text: '1');
    final paid = TextEditingController();
    final note = TextEditingController();
    String type = 'বিক্রয়';
    String? productId = _s(_products.first['id']);
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setD) => AlertDialog(
      title: const Text('নতুন ক্রয় / বিক্রয়'), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField<String>(value: type, decoration: const InputDecoration(labelText: 'লেনদেনের ধরন'), items: const ['বিক্রয়', 'ক্রয়'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setD(() => type = v ?? 'বিক্রয়')),
        DropdownButtonFormField<String>(value: productId, isExpanded: true, decoration: const InputDecoration(labelText: 'পণ্য'), items: _products.map((p) => DropdownMenuItem(value: _s(p['id']), child: Text(_s(p['name'])))).toList(), onChanged: (v) => setD(() => productId = v)),
        _field(partyName, 'গ্রাহক / সাপ্লায়ারের নাম'), _field(qty, 'পরিমাণ', number: true), _field(paid, 'পরিশোধ / আদায়', number: true), _field(note, 'নোট'),
      ])), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ'))],
    )));
    if (ok != true || productId == null) return;
    final product = _products.firstWhere((p) => _s(p['id']) == productId);
    final unitPrice = type == 'বিক্রয়' ? _n(product['sellPrice']) : _n(product['costPrice']);
    final quantity = _n(qty.text);
    if (quantity <= 0 || unitPrice < 0) { _message('পরিমাণ ও মূল্য সঠিক নয়।'); return; }
    await _run(() async { await OnlineBusinessService.createTrade(type: type, partyId: '', partyName: partyName.text.trim(), lines: [{'productId': productId, 'productName': _s(product['name']), 'quantity': quantity, 'unitPrice': unitPrice, 'unitCost': _n(product['costPrice'])}], paidAmount: _n(paid.text).clamp(0, quantity * unitPrice).toDouble(), paymentMethod: 'Cash', note: note.text.trim()); }, 'অর্ডার সংরক্ষণ হয়েছে');
  }

  Future<void> _paymentDialog(Map<String, dynamic> order) async {
    final amount = TextEditingController(text: _n(order['dueAmount']).toString());
    final ok = await _formDialog('বকেয়া পরিশোধ / আদায়', [_field(amount, 'টাকার পরিমাণ', number: true)]);
    if (ok == true) await _run(() => OnlineBusinessService.recordPayment(orderId: _s(order['id']), amount: _n(amount.text), method: 'Cash'), 'পেমেন্ট সংরক্ষণ হয়েছে');
  }

  Future<void> _expenseDialog() async {
    final title = TextEditingController(); final amount = TextEditingController(); final note = TextEditingController();
    final ok = await _formDialog('নতুন ব্যবসায়িক ব্যয়', [_field(title, 'ব্যয়ের খাত'), _field(amount, 'টাকার পরিমাণ', number: true), _field(note, 'নোট')]);
    if (ok == true) await _run(() => OnlineBusinessService.saveExpense(title: title.text.trim(), amount: _n(amount.text), note: note.text.trim()), 'ব্যয় সংরক্ষণ হয়েছে');
  }

  Future<void> _deliveryDialog() async {
    final name = TextEditingController(); final phone = TextEditingController(); final address = TextEditingController();
    final ok = await _formDialog('ডেলিভারি তথ্য', [_field(name, 'গ্রাহকের নাম'), _field(phone, 'মোবাইল'), _field(address, 'ঠিকানা')]);
    if (ok == true) await _run(() => OnlineBusinessService.saveDelivery({'name': name.text.trim(), 'phone': phone.text.trim(), 'address': address.text.trim(), 'status': 'প্রস্তুত'}), 'ডেলিভারি তথ্য সংরক্ষণ হয়েছে');
  }

  Widget _field(TextEditingController c, String label, {bool number = false}) => Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: c, keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, decoration: InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)), isDense: true)));

  Future<bool?> _formDialog(String title, List<Widget> fields) => showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: Text(title), content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: fields)), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ'))]));

  Future<void> _confirmDelete(String collection, String id) async {
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('মুছে ফেলবেন?'), content: const Text('এই রেকর্ডটি স্থায়ীভাবে মুছে যাবে।'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('মুছুন'))]));
    if (ok == true) await _run(() => OnlineBusinessService.deleteRecord(collection, id), 'রেকর্ড মুছে ফেলা হয়েছে');
  }
}
