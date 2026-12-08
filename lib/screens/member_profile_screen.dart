import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/api_service.dart';
import '../services/pdf_document_service.dart';

// ---------- Dark + Navy থিম প্যালেট ----------
const Color kNavyBg = Color(0xFF0A1628);
const Color kNavyCard = Color(0xFF132A4C);
const Color kNavyCardAlt = Color(0xFF17315A);
const Color kNavyBorder = Color(0xFF24436F);
const Color kNavyAppBar = Color(0xFF0D1F3C);
const Color kGoldAccent = Color(0xFFD0A522);
const Color kTextPrimary = Colors.white;
const Color kTextSecondary = Colors.white70;
const Color kTextMuted = Colors.white38;

class MemberProfileScreen extends StatefulWidget {
  final Map<String, dynamic> member;

  const MemberProfileScreen({super.key, required this.member});

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  bool loading = true;
  String? error;

  List<Map<String, dynamic>> transactions = [];
  List<Map<String, dynamic>> investments = [];

  double deposits = 0,
      dues = 0,
      income = 0,
      expenses = 0,
      memberInvestment = 0;

  double societyInvestment = 0,
      societyProfit = 0,
      memberProfitShare = 0;

  int societyMemberCount = 0;
  int activeProjectCount = 0;

  List<Map<String, dynamic>> memberContracts = [];
  List<Map<String, dynamic>> memberProjects = [];

  bool _uploadingPhoto = false;
  bool _canEditPhoto = false;
  bool _canEditSocial = false;

  bool _isAdmin = false;
  bool _resettingPin = false;
  String _viewerPhone = '';

  String _whatsappLink = '';
  String _messengerLink = '';
  String _facebookLink = '';
  String _googleLink = '';
  List<Map<String, dynamic>> allTransactions = [];
  List<Map<String, dynamic>> allInvestments = [];
  List<Map<String, dynamic>> allMembers = [];

  String get _photoUrl => (widget.member['profilePic'] ?? widget.member['ProfilePicUrl'] ?? widget.member['profilePicUrl'] ?? widget.member['ProfilePic'] ?? widget.member['photoUrl'] ?? widget.member['photoURL'] ?? '').toString();

  ImageProvider? get _photoProvider {
    final raw = _photoUrl.trim();
    if (raw.isEmpty) return null;
    if (raw.startsWith('data:image/')) {
      final comma = raw.indexOf(',');
      if (comma > 0) {
        try { return MemoryImage(base64Decode(raw.substring(comma + 1))); } catch (_) { return null; }
      }
    }
    if (!raw.startsWith('http') && raw.length > 100) {
      try { return MemoryImage(base64Decode(raw)); } catch (_) { return null; }
    }
    return NetworkImage(raw);
  }

  String get memberName =>
      (widget.member['Name'] ?? widget.member['name'] ?? '').toString().trim();

  String get memberPhone =>
      (widget.member['Phone'] ?? widget.member['phone'] ?? '').toString().trim();

  double _amount(dynamic v) =>
      double.tryParse((v ?? '0').toString().replaceAll(',', '')) ?? 0;

  @override
  void initState() {
    super.initState();
    _loadPhotoPermission();
    _loadSocialLinks();
    _load();
  }

  String get _socialKey => memberPhone
      .replaceAll(RegExp(r'\D'), '')
      .replaceFirst(RegExp(r'^880'), '')
      .replaceFirst(RegExp(r'^0'), '');

  Future<void> _loadSocialLinks() async {
    final prefs = await SharedPreferences.getInstance();
    final currentPhone = (prefs.getString('userPhone') ?? '')
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^880'), '')
        .replaceFirst(RegExp(r'^0'), '');
    final isAdmin = (prefs.getString('userRole') ?? '').toLowerCase() == 'admin';
    if (!mounted) return;
    setState(() {
      _canEditSocial = isAdmin || (currentPhone.isNotEmpty && currentPhone == _socialKey);
      _whatsappLink = (widget.member['whatsappLink'] ?? widget.member['WhatsAppLink'] ?? '').toString();
      _messengerLink = (widget.member['messengerLink'] ?? widget.member['MessengerLink'] ?? '').toString();
      _facebookLink = (widget.member['facebookLink'] ?? widget.member['FacebookLink'] ?? '').toString();
      _googleLink = (widget.member['googleLink'] ?? widget.member['GoogleLink'] ?? '').toString();
    });
  }

  Future<void> _editSocialLinks() async {
    final wa = TextEditingController(text: _whatsappLink);
    final ms = TextEditingController(text: _messengerLink);
    final fb = TextEditingController(text: _facebookLink);
    final google = TextEditingController(text: _googleLink);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kNavyCard,
        title: const Text('সামাজিক যোগাযোগের লিংক', style: TextStyle(color: kTextPrimary)),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: fb, keyboardType: TextInputType.url, style: const TextStyle(color: kTextPrimary), decoration: const InputDecoration(labelText: 'Facebook লিংক', hintText: 'https://facebook.com/...')),
          const SizedBox(height: 12),
          TextField(controller: wa, keyboardType: TextInputType.url, style: const TextStyle(color: kTextPrimary), decoration: const InputDecoration(labelText: 'WhatsApp নম্বর / লিংক', hintText: '01XXXXXXXXX বা https://wa.me/...')),
          const SizedBox(height: 12),
          TextField(controller: google, keyboardType: TextInputType.url, style: const TextStyle(color: kTextPrimary), decoration: const InputDecoration(labelText: 'Google লিংক', hintText: 'https://...')),
          const SizedBox(height: 12),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: kGoldAccent, foregroundColor: Colors.black), onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ')),
        ],
      ),
    );
    if (ok == true) {
      try {
        final result = await ApiService.updateMemberProfile(
          phone: memberPhone,
          whatsappLink: wa.text.trim(),
          messengerLink: ms.text.trim(),
          facebookLink: fb.text.trim(),
          googleLink: google.text.trim(),
        );
        if (result['status'] != 'success') throw Exception(result['message'] ?? 'লিংক সংরক্ষণ হয়নি');
        widget.member['whatsappLink'] = wa.text.trim();
        widget.member['messengerLink'] = ms.text.trim();
        widget.member['facebookLink'] = fb.text.trim();
        widget.member['googleLink'] = google.text.trim();
        if (mounted) setState(() { _whatsappLink = wa.text.trim(); _messengerLink = ms.text.trim(); _facebookLink = fb.text.trim(); _googleLink = google.text.trim(); });
        ApiService.clearCache();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('সামাজিক যোগাযোগের লিংক সংরক্ষিত হয়েছে')));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('লিংক সংরক্ষণ হয়নি: $e')));
      }
    }
    wa.dispose();
    ms.dispose();
    fb.dispose();
    google.dispose();
  }

  Future<void> _openSocial(
    String raw, {
    required bool whatsapp,
  }) async {
    var value = raw.trim();

    if (value.isEmpty) return;

    if (whatsapp && !value.startsWith('http')) {
      var digits = value.replaceAll(RegExp(r'\D'), '');

      if (digits.startsWith('0')) {
        digits = '88$digits';
      }

      value = 'https://wa.me/$digits';
    }

    if (!whatsapp && !value.startsWith('http')) {
      value = 'https://m.me/${value.replaceAll('@', '')}';
    }

    final uri = Uri.tryParse(value);

    if (uri == null ||
        !await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        )) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('লিংকটি খোলা যায়নি')),
        );
      }
    }
  }

  Future<void> _loadPhotoPermission() async {
    final prefs = await SharedPreferences.getInstance();

    final currentPhone = (prefs.getString('userPhone') ?? '')
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^880'), '')
        .replaceFirst(RegExp(r'^0'), '');

    _viewerPhone = currentPhone;

    final targetPhone = memberPhone
        .replaceAll(RegExp(r'\D'), '')
        .replaceFirst(RegExp(r'^880'), '')
        .replaceFirst(RegExp(r'^0'), '');

    final isAdmin =
        (prefs.getString('userRole') ?? '').toLowerCase() == 'admin';

    if (mounted) {
      setState(() {
        _isAdmin = isAdmin;
        _canEditPhoto = isAdmin ||
            (currentPhone.isNotEmpty && currentPhone == targetPhone);
      });
    }
  }

  Future<void> _resetMemberPin() async {
    if (!_isAdmin || _resettingPin) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kNavyCard,
        title: const Text(
          'সদস্যের PIN Reset',
          style: TextStyle(color: kTextPrimary),
        ),
        content: Text(
          '$memberName ($memberPhone)-এর PIN 1234-এ Reset করতে চান?\n\n'
          'Reset করার পর সদস্য নতুন PIN 1234 দিয়ে লগইন করতে পারবেন।',
          style: const TextStyle(color: kTextSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'বাতিল',
              style: TextStyle(color: kTextSecondary),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: kGoldAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('PIN Reset করুন'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _resettingPin = true);

    try {
      final result = await ApiService.adminResetPin(
        phone: memberPhone,
      );

      if (!mounted) return;

      final success = result['status'] == 'success';
      final message = (result['message'] ??
              (success ? 'PIN Reset সফল হয়েছে।' : 'PIN Reset ব্যর্থ হয়েছে।'))
          .toString();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            success ? '$message নতুন PIN: 1234' : message,
          ),
          backgroundColor:
              success ? const Color(0xFF2E7D32) : Colors.red.shade700,
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('PIN Reset করা যায়নি: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _resettingPin = false);
      }
    }
  }

  Future<void> _changeMemberPhoto() async {
    if (!_canEditPhoto || _uploadingPhoto) return;
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 42,
      maxWidth: 520,
      maxHeight: 520,
    );
    if (image == null || !mounted) return;
    setState(() => _uploadingPhoto = true);
    try {
      final bytes = await image.readAsBytes();
      final data = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      if (data.length > 700000) throw Exception('ছবিটি বড়। ৫০০×৫০০ বা তার চেয়ে ছোট ছবি নির্বাচন করুন।');
      final result = await ApiService.updateProfilePic(phone: memberPhone, base64: data);
      if (result['status'] != 'success') throw Exception(result['message'] ?? 'সার্ভার ছবি গ্রহণ করেনি');
      widget.member['profilePic'] = data;
      for (final oldKey in ['ProfilePicUrl','profilePicUrl','ProfilePic','photoUrl','photoURL']) { widget.member.remove(oldKey); }
      final prefs = await SharedPreferences.getInstance();
      final currentPhone = (prefs.getString('userPhone') ?? '').replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^880'), '').replaceFirst(RegExp(r'^0'), '');
      if (currentPhone.isNotEmpty && currentPhone == _socialKey) {
        await prefs.setString('userPic', data);
      }
      ApiService.clearCache();
      if (mounted) {
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('প্রোফাইল ছবি আপডেট হয়েছে')));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('ছবি আপলোড হয়নি: $e')));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  Future<void> _openExternal(String raw) async {
    final value = raw.trim();
    if (value.isEmpty) return;
    final uri = Uri.tryParse(value.startsWith('http') ? value : 'https://$value');
    if (uri == null || !await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('লিংকটি খোলা যায়নি')));
    }
  }

  Future<void> _editFullProfile() async {
    if (!_isAdmin) return;
    final fields = <String, TextEditingController>{
      'Name': TextEditingController(text: '${widget.member['Name'] ?? ''}'),
      'Phone': TextEditingController(text: '${widget.member['Phone'] ?? ''}'),
      'Email': TextEditingController(text: '${widget.member['Email'] ?? ''}'),
      'Designation': TextEditingController(text: '${widget.member['Designation'] ?? ''}'),
      'Address': TextEditingController(text: '${widget.member['Address'] ?? ''}'),
      'MemberID': TextEditingController(text: '${widget.member['MemberID'] ?? ''}'),
      'Role': TextEditingController(text: '${widget.member['Role'] ?? 'Member'}'),
      'Status': TextEditingController(text: '${widget.member['Status'] ?? 'Active'}'),
      'JoinDate': TextEditingController(text: '${widget.member['JoinDate'] ?? ''}'),
    };
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: kNavyCard,
      title: const Text('সম্পূর্ণ প্রোফাইল সম্পাদনা', style: TextStyle(color: kTextPrimary)),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: fields.entries.map((e) => Padding(
        padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: e.value, style: const TextStyle(color: kTextPrimary), decoration: InputDecoration(labelText: {'Name':'নাম','Phone':'মোবাইল','Email':'ইমেইল','Designation':'পদবি','Address':'ঠিকানা','MemberID':'সদস্য নম্বর','Role':'অ্যাকাউন্টের ধরন','Status':'অবস্থা','JoinDate':'যোগদানের তারিখ'}[e.key], labelStyle: const TextStyle(color: kTextSecondary))),
      )).toList()))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('সংরক্ষণ'))],
    ));
    if (ok == true) {
      try {
        final patch = {for (final e in fields.entries) e.key: e.value.text.trim()};
        final prefs = await SharedPreferences.getInstance();
        final result = await ApiService.updateMemberProfile(phone: memberPhone, whatsappLink: _whatsappLink, messengerLink: _messengerLink, facebookLink: _facebookLink, googleLink: _googleLink, profileFields: patch, actorRole: prefs.getString('userRole') ?? '');
        if (result['status'] != 'success') throw Exception(result['message'] ?? 'সংরক্ষণ হয়নি');
        widget.member.addAll(patch);
        ApiService.clearCache();
        if (mounted) setState(() {});
      } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('প্রোফাইল আপডেট হয়নি: $e'))); }
    }
    for (final c in fields.values) { c.dispose(); }
  }

  Future<void> _deleteMemberProfile() async {
    if (!_isAdmin) return;
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: kNavyCard,
      title: const Text('প্রোফাইল মুছে ফেলবেন?', style: TextStyle(color: kTextPrimary)),
      content: Text('$memberName-এর সদস্য রেকর্ড Firestore থেকে মুছে যাবে। এই কাজটি ফিরিয়ে আনা যাবে না। Firebase Authentication লগইন অ্যাকাউন্ট আলাদাভাবে থাকবে।', style: const TextStyle(color: kTextSecondary)),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('বাতিল')), FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(ctx, true), child: const Text('মুছে ফেলুন'))],
    ));
    if (confirmed != true) return;
    try {
      final result = await ApiService.deleteMember(phone: memberPhone);
      if (result['status'] != 'success') throw Exception(result['message'] ?? 'মুছে ফেলা যায়নি');
      ApiService.clearCache();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('প্রোফাইল মুছে ফেলা যায়নি: $e')));
    }
  }

  DateTime? _statementDate(Map<String, dynamic> tx) {
    final raw = '${tx['Date'] ?? tx['date'] ?? tx['CreatedAt'] ?? tx['createdAt'] ?? ''}'.trim();
    if (raw.isEmpty) return null;
    final iso = DateTime.tryParse(raw);
    if (iso != null) return iso;
    final match = RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{4})').firstMatch(raw);
    if (match != null) {
      final a = int.tryParse(match.group(1)!);
      final b = int.tryParse(match.group(2)!);
      final y = int.tryParse(match.group(3)!);
      if (a != null && b != null && y != null) {
        // Existing ledger dates are commonly dd-MM-yyyy; tolerate yyyy-MM-dd above.
        return DateTime(y, b, a);
      }
    }
    return null;
  }

  // ---- ২. মেসেজ ৪ অনুযায়ী Theme এবং StatefulBuilder যুক্ত করা হয়েছে ----
  Future<Map<String, dynamic>?> _chooseStatementExport() async {
    var allMonths = true;
    var month = DateTime.now().month;
    var year = DateTime.now().year;
    const monthNames = ['জানুয়ারি','ফেব্রুয়ারি','মার্চ','এপ্রিল','মে','জুন','জুলাই','আগস্ট','সেপ্টেম্বর','অক্টোবর','নভেম্বর','ডিসেম্বর'];
    
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => Theme(
        data: Theme.of(dialogContext).copyWith(
          brightness: Brightness.dark,
          colorScheme: const ColorScheme.dark(
            primary: kGoldAccent,
            onPrimary: Colors.black,
            surface: kNavyCard,
            onSurface: Colors.white,
          ),
          textTheme: Theme.of(dialogContext).textTheme.apply(
            bodyColor: Colors.white,
            displayColor: Colors.white,
          ),
        ),
        child: StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            backgroundColor: kNavyCard,
            title: const Text('স্টেটমেন্টের সময় ও ফরম্যাট', style: TextStyle(color: kTextPrimary)),
            content: SizedBox(width: 360, child: Column(mainAxisSize: MainAxisSize.min, children: [
              
              // ---- ৩. Dropdown এ style এবং iconEnabledColor যুক্ত করা হয়েছে ----
              DropdownButtonFormField<bool>(
                value: allMonths, 
                dropdownColor: kNavyCardAlt, 
                style: const TextStyle(color: Colors.white),
                iconEnabledColor: kGoldAccent,
                decoration: const InputDecoration(
                  labelText: 'সময়কাল', 
                  labelStyle: TextStyle(color: kTextSecondary)
                ), 
                items: const [
                  DropdownMenuItem(value: true, child: Text('সব মাসের হিসাব')), 
                  DropdownMenuItem(value: false, child: Text('নির্দিষ্ট মাস'))
                ], 
                onChanged: (v) => setDialogState(() => allMonths = v ?? true)
              ),
              
              if (!allMonths) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: month, 
                  dropdownColor: kNavyCardAlt, 
                  style: const TextStyle(color: Colors.white),
                  iconEnabledColor: kGoldAccent,
                  decoration: const InputDecoration(
                    labelText: 'মাস',
                    labelStyle: TextStyle(color: kTextSecondary)
                  ), 
                  items: List.generate(12,(i)=>DropdownMenuItem(value:i+1,child:Text(monthNames[i]))), 
                  onChanged:(v)=>setDialogState(()=>month=v??month)
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: year, 
                  dropdownColor: kNavyCardAlt, 
                  style: const TextStyle(color: Colors.white),
                  iconEnabledColor: kGoldAccent,
                  decoration: const InputDecoration(
                    labelText: 'বছর',
                    labelStyle: TextStyle(color: kTextSecondary)
                  ), 
                  items: List.generate(25,(i)=>DateTime.now().year-i).map((y)=>DropdownMenuItem(value:y,child:Text('$y'))).toList(), 
                  onChanged:(v)=>setDialogState(()=>year=v??year)
                ),
              ],
            ])),
            actions: [
              TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('বাতিল')),
              OutlinedButton.icon(onPressed:()=>Navigator.pop(ctx,{'format':'png','all':allMonths,'month':month,'year':year}),icon:const Icon(Icons.image_outlined),label:const Text('PNG')),
              FilledButton.icon(onPressed:()=>Navigator.pop(ctx,{'format':'pdf','all':allMonths,'month':month,'year':year}),icon:const Icon(Icons.picture_as_pdf),label:const Text('PDF')),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _filterStatementRows(List<Map<String, dynamic>> source, Map<String, dynamic> period) {
    if (period['all'] == true) return List<Map<String, dynamic>>.from(source);
    final month = period['month'] as int;
    final year = period['year'] as int;
    return source.where((tx) {
      final date = _statementDate(tx);
      return date != null && date.month == month && date.year == year;
    }).toList();
  }

  Future<void> _exportStatement({required bool society}) async {
    final period = await _chooseStatementExport();
    if (period == null || !mounted) return;
    try {
      final source = society ? allTransactions : transactions;
      final selected = _filterStatementRows(source, period);
      if (selected.isEmpty) throw Exception('নির্বাচিত সময়ের কোনো লেনদেন পাওয়া যায়নি');
      final periodLabel = period['all'] == true ? 'সব মাস' : '${period['month']}/${period['year']}';
      final rows = <List<String>>[];
      if (society) {
        double totalDeposits=0, totalIncome=0, totalExpenses=0, totalInvestment=0;
        for (final tx in selected) {
          final type='${tx['Type'] ?? ''}'.trim();
          final status='${tx['Status'] ?? 'Paid'}'.toLowerCase();
          if (status!='paid' && status!='পরিশোধিত') continue;
          final amount=_amount(tx['Amount']);
          if (type=='জমা') totalDeposits+=amount;
          if (type=='আয়'||type=='লাভ'||type=='মুনাফা') totalIncome+=amount;
          if (type=='খরচ'||type=='ব্যয়') totalExpenses+=amount;
          if (type=='বিনিয়োগ'||type=='বিনিয়োগ'||type.toLowerCase()=='investment') totalInvestment+=amount;
        }
        rows.addAll([
          ['প্রতিবেদনের সময়কাল',periodLabel], ['সদস্য সংখ্যা','${allMembers.length}'], ['মোট লেনদেন','${selected.length}'],
          ['মোট জমা','৳ ${totalDeposits.toStringAsFixed(2)}'], ['মোট আয়','৳ ${totalIncome.toStringAsFixed(2)}'],
          ['মোট ব্যয়','৳ ${totalExpenses.toStringAsFixed(2)}'], ['মোট বিনিয়োগ','৳ ${totalInvestment.toStringAsFixed(2)}'],
          ['নিট (জমা + আয় - ব্যয়)','৳ ${(totalDeposits+totalIncome-totalExpenses).toStringAsFixed(2)}'],
        ]);
        for(final tx in selected){rows.add(['${tx['Date']??tx['date']??''} • ${tx['MemberName']??''} • ${tx['Type']??''}','৳ ${_amount(tx['Amount']).toStringAsFixed(2)} • ${tx['Status']??''}']);}
      } else {
        double totalDeposits=0,totalIncome=0,totalExpenses=0,totalDue=0,totalInvestment=0;
        for(final tx in selected){
          final amount=_amount(tx['Amount']); final type='${tx['Type']??''}'; final status='${tx['Status']??'Paid'}'.toLowerCase();
          final paid=status=='paid'||status=='পরিশোধিত';
          if(type=='জমা'&&paid) totalDeposits+=amount;
          if((type=='আয়'||type=='লাভ'||type=='মুনাফা')&&paid) totalIncome+=amount;
          if((type=='খরচ'||type=='ব্যয়')&&paid) totalExpenses+=amount;
          if(type=='বকেয়া'&&!paid) totalDue+=amount;
          if(type=='বিনিয়োগ'||type=='বিনিয়োগ'||type.toLowerCase()=='investment') totalInvestment+=amount;
        }
        rows.addAll([
          ['সদস্যের নাম',memberName], ['সদস্য নম্বর','${widget.member['MemberID']??'—'}'], ['মোবাইল',memberPhone], ['সময়কাল',periodLabel],
          ['মোট জমা','৳ ${totalDeposits.toStringAsFixed(2)}'], ['মোট আয়','৳ ${totalIncome.toStringAsFixed(2)}'], ['মোট ব্যয়','৳ ${totalExpenses.toStringAsFixed(2)}'],
          ['বকেয়া','৳ ${totalDue.toStringAsFixed(2)}'], ['বিনিয়োগ','৳ ${totalInvestment.toStringAsFixed(2)}'], ['লেনদেনের সংখ্যা','${selected.length}'],
        ]);
        for(final tx in selected){rows.add(['${tx['Date']??tx['date']??''} • ${tx['Type']??'লেনদেন'}','৳ ${_amount(tx['Amount']).toStringAsFixed(2)} • ${tx['Note']??tx['Description']??''}']);}
      }
      final title = society ? 'সংগঠনের সম্পূর্ণ হিসাব বিবরণী' : 'ব্যক্তিগত হিসাব বিবরণী';
      final type = society ? 'society_statement' : 'personal_statement';
      final note='সময়কাল: $periodLabel | প্রস্তুতের তারিখ: ${DateTime.now().toLocal()}';
      if(period['format']=='png'){
        await PdfDocumentService.exportLongPng(type:type,title:title,rows:rows,note:note,premiumStatement:true);
      } else {
        final doc=await PdfDocumentService.create(type:type,title:title,rows:rows,note:note,premiumStatement:true);
        await PdfDocumentService.preview(doc);
      }
    } catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('স্টেটমেন্ট তৈরি হয়নি: $e')));}
  }

  Future<void> _downloadPersonalStatement() => _exportStatement(society:false);
  Future<void> _downloadSocietyStatement() => _exportStatement(society:true);

  bool _isCompletedStatus(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return false;

    const completed = [
      'সম্পন্ন',
      'সমাপ্ত',
      'completed',
      'complete',
      'done',
      'finished',
      'closed',
    ];

    return completed.any(
      (c) => s == c.toLowerCase() || s.contains(c.toLowerCase()),
    );
  }

  bool _isActiveStatus(String raw) {
    final s = raw.trim().toLowerCase();
    if (s.isEmpty) return false;

    const active = [
      'সক্রিয়',
      'চলমান',
      'active',
      'running',
      'ongoing',
      'in progress',
      'pending',
    ];

    return active.any(
      (c) => s == c.toLowerCase() || s.contains(c.toLowerCase()),
    );
  }

  double _projectProfit(Map row) {
    for (final key in const [
      'Profit',
      'profit',
      'TotalProfit',
      'totalProfit',
      'NetProfit',
      'netProfit',
      'ProjectProfit',
      'projectProfit',
      'ProfitAmount',
      'profitAmount',
      'লাভ',
      'মোট লাভ',
      'নিট লাভ',
    ]) {
      if (row.containsKey(key) && '${row[key]}'.trim().isNotEmpty) {
        return _amount(row[key]);
      }
    }

    return 0;
  }

  String _projectKey(Map row) =>
      (row['ProjectName'] ??
              row['projectName'] ??
              row['ProjectId'] ??
              row['projectId'] ??
              row['Project'] ??
              '')
          .toString()
          .trim();

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        loading = true;
        error = null;
      });
    }

    try {
      final results = await Future.wait([
        ApiService.getTransactions(),
        ApiService.getInvestments(),
        ApiService.getInstallmentData().catchError((_) => null),
        ApiService.getAllMembers(),
      ]);

      final txRaw = results[0];
      final invRaw = results[1];
      final installmentRaw = results[2];
      final membersRaw = results[3];

      if (txRaw is Map && txRaw['error'] != null) {
        throw Exception(txRaw['error']);
      }

      final allTx = txRaw is List ? txRaw : <dynamic>[];
      allTransactions = allTx.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList();
      allInvestments = invRaw is List ? invRaw.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList() : <Map<String,dynamic>>[];
      allMembers = membersRaw is List ? membersRaw.whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList() : <Map<String,dynamic>>[];

      final cleanPhone = memberPhone
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^880'), '')
          .replaceFirst(RegExp(r'^0'), '');

      final filtered = allTx.where((e) {
        if (e is! Map) return false;

        final name =
            (e['MemberName'] ?? '').toString().trim().toLowerCase();

        final phone = (e['Phone'] ?? e['MemberPhone'] ?? '')
            .toString()
            .replaceAll(RegExp(r'\D'), '')
            .replaceFirst(RegExp(r'^880'), '')
            .replaceFirst(RegExp(r'^0'), '');

        return name == memberName.toLowerCase() ||
            (cleanPhone.isNotEmpty && phone == cleanPhone);
      }).map((e) => Map<String, dynamic>.from(e as Map)).toList();

      double d = 0, due = 0, inc = 0, exp = 0;

      for (final tx in filtered) {
        final amount = _amount(tx['Amount']);
        final type = (tx['Type'] ?? '').toString();
        final status =
            (tx['Status'] ?? 'Paid').toString().trim().toLowerCase();

        final isPaid = status == 'paid' || status == 'পরিশোধিত';

        if (isPaid) {
          if (type == 'জমা') d += amount;
          if (type == 'আয়' || type == 'লাভ' || type == 'মুনাফা') {
            inc += amount;
          }
          if (type == 'খরচ' || type == 'ব্যয়') exp += amount;
        }

        if (type == 'বকেয়া' && !isPaid) due += amount;
      }

      final inv = invRaw is List
          ? invRaw
              .where((e) => e is Map)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList()
          : <Map<String, dynamic>>[];

      String normalizePhone(String value) => value
          .replaceAll(RegExp(r'\D'), '')
          .replaceFirst(RegExp(r'^880'), '')
          .replaceFirst(RegExp(r'^0'), '');

      // ---- ১. Member ID যুক্ত করে চুক্তি খোঁজার লজিক ----
      final targetPhone = normalizePhone(memberPhone);
      final targetName = memberName.trim().toLowerCase();
      
      final targetMemberId = (
        widget.member['MemberID'] ??
        widget.member['memberId'] ??
        widget.member['MemberNo'] ??
        widget.member['memberNo'] ??
        ''
      ).toString().trim().toLowerCase();

      final contractRows =
          installmentRaw is Map && installmentRaw['contracts'] is List
              ? (installmentRaw['contracts'] as List)
                  .whereType<Map>()
                  .map((e) => Map<String, dynamic>.from(e))
                  .where((c) {
                  
                  final phone = normalizePhone(
                    '${c['MemberPhone'] ?? c['memberPhone'] ?? c['Phone'] ?? ''}',
                  );

                  final name = (
                    c['MemberName'] ?? 
                    c['memberName'] ?? 
                    ''
                  ).toString().trim().toLowerCase();

                  final memberId = (
                    c['MemberID'] ??
                    c['memberId'] ??
                    c['MemberNo'] ??
                    c['memberNo'] ??
                    ''
                  ).toString().trim().toLowerCase();

                  return (targetPhone.isNotEmpty && phone == targetPhone) ||
                      (targetMemberId.isNotEmpty && memberId == targetMemberId) ||
                      (targetName.isNotEmpty && name == targetName);
                }).toList()
              : <Map<String, dynamic>>[];

      final projectRows = inv.where((v) {
        final phone =
            normalizePhone('${v['MemberPhone'] ?? v['Phone'] ?? ''}');

        final name = '${v['MemberName'] ?? ''}'.trim().toLowerCase();
        
        final memberId = (
          v['MemberID'] ??
          v['memberId'] ??
          v['MemberNo'] ??
          v['memberNo'] ??
          ''
        ).toString().trim().toLowerCase();

        return (targetPhone.isNotEmpty && phone == targetPhone) ||
            (targetMemberId.isNotEmpty && memberId == targetMemberId) ||
            (targetName.isNotEmpty && name == targetName);
      }).toList();

      double invested = 0;

      for (final c in contractRows) {
        invested += _amount(c['CostPrice'] ?? c['costPrice']);
      }

      for (final v in projectRows) {
        invested += _amount(v['InvestAmount']);
      }

      final allContracts =
          installmentRaw is Map && installmentRaw['contracts'] is List
              ? (installmentRaw['contracts'] as List).whereType<Map>()
              : <Map>[];

      double totalInvested = 0;

      for (final c in allContracts) {
        totalInvested += _amount(c['CostPrice'] ?? c['costPrice']);
      }

      for (final v in inv) {
        totalInvested +=
            _amount(v['InvestAmount'] ?? v['investAmount']);
      }

      final memberRows =
          membersRaw is List ? membersRaw.whereType<Map>().toList() : <Map>[];

      final memberNames = memberRows
          .map((m) => '${m['Name'] ?? ''}'.trim())
          .where((n) => n.isNotEmpty)
          .toSet();

      final count = memberNames.length;

      final Map<String, Map<String, dynamic>> uniqueProjects = {};

      for (final v in inv) {
        final key = _projectKey(v);
        if (key.isEmpty) continue;
        uniqueProjects.putIfAbsent(key, () => v);
      }

      double totalSocietyProfit = 0;
      int activeCount = 0;

      for (final project in uniqueProjects.values) {
        final status =
            (project['Status'] ?? project['status'] ?? '').toString();

        if (_isCompletedStatus(status)) {
          totalSocietyProfit += _projectProfit(project);
        }

        if (_isActiveStatus(status)) {
          activeCount++;
        }
      }

      if (!mounted) return;

      setState(() {
        transactions = filtered.reversed.toList();
        investments = projectRows;
        memberContracts = contractRows;
        memberProjects = projectRows;

        deposits = d;
        dues = due;
        income = inc;
        expenses = exp;

        memberInvestment = invested;
        societyInvestment = totalInvested;
        societyProfit = totalSocietyProfit;
        societyMemberCount = count;
        activeProjectCount = activeCount;

        memberProfitShare =
            count > 0 ? totalSocietyProfit / count : 0;

        loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          error = e.toString().replaceFirst('Exception: ', '');
          loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = memberName.isEmpty ? 'নাম পাওয়া যায়নি' : memberName;

    final role = (widget.member['Designation'] ?? widget.member['designation'] ??
            ((widget.member['Role'] ?? widget.member['role']) == 'Admin'
                ? 'প্রতিষ্ঠাতা / অ্যাডমিন'
                : 'সদস্য'))
        .toString();

    return Scaffold(
      backgroundColor: kNavyBg,
      appBar: AppBar(
        title: const Text('Member 360°'),
        backgroundColor: kNavyAppBar,
        foregroundColor: kTextPrimary,
        elevation: 0,
        actions: [
          if (_isAdmin) IconButton(tooltip: 'সম্পূর্ণ প্রোফাইল সম্পাদনা', onPressed: _editFullProfile, icon: const Icon(Icons.edit_rounded, color: kGoldAccent)),
          if (_isAdmin && _viewerPhone != _socialKey) IconButton(tooltip: 'প্রোফাইল মুছুন', onPressed: _deleteMemberProfile, icon: const Icon(Icons.delete_outline, color: Colors.redAccent)),
          IconButton(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(color: kGoldAccent),
            )
          : error != null
              ? _errorView()
              : RefreshIndicator(
                  onRefresh: _load,
                  color: kGoldAccent,
                  backgroundColor: kNavyCard,
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF193B67), Color(0xFF102542), Color(0xFF0D1B31)]),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: kGoldAccent.withOpacity(.38)),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(.22), blurRadius: 22, offset: const Offset(0, 10))],
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Stack(
                                  children: [
                                    CircleAvatar(
                                      radius: 43,
                                      backgroundColor: kNavyCardAlt,
                                      child: _photoProvider == null
                                          ? Text(
                                              name.isEmpty ? '?' : name.substring(0, 1),
                                              style: const TextStyle(color: kTextPrimary, fontSize: 24),
                                            )
                                          : ClipOval(
                                              child: SizedBox(
                                                width: 86,
                                                height: 86,
                                                child: Image(
                                                  image: _photoProvider!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Center(
                                                    child: Text(
                                                      name.isEmpty ? '?' : name.substring(0, 1),
                                                      style: const TextStyle(color: kTextPrimary, fontSize: 24),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                    ),
                                    if (_canEditPhoto)
                                      Positioned(
                                        right: -2,
                                        bottom: -2,
                                        child: Material(
                                          color: kGoldAccent,
                                          shape: const CircleBorder(),
                                          child: InkWell(
                                            customBorder: const CircleBorder(),
                                            onTap: _uploadingPhoto
                                                ? null
                                                : _changeMemberPhoto,
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.all(5),
                                              child: _uploadingPhoto
                                                  ? const SizedBox(
                                                      width: 14,
                                                      height: 14,
                                                      child:
                                                          CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color: Colors.white,
                                                      ),
                                                    )
                                                  : const Icon(
                                                      Icons.edit_rounded,
                                                      color: Colors.white,
                                                      size: 15,
                                                    ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.bold,
                                          color: kTextPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        memberPhone,
                                        style: const TextStyle(
                                          color: kTextSecondary,
                                        ),
                                      ),
                                      Text(
                                        role,
                                        style: const TextStyle(
                                          color: kGoldAccent,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (_isAdmin) ...[
                              const SizedBox(height: 14),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: kGoldAccent,
                                    side: const BorderSide(
                                      color: kGoldAccent,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                  ),
                                  onPressed: _resettingPin
                                      ? null
                                      : _resetMemberPin,
                                  icon: _resettingPin
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: kGoldAccent,
                                          ),
                                        )
                                      : const Icon(Icons.lock_reset),
                                  label: Text(
                                    _resettingPin
                                        ? 'PIN Reset হচ্ছে...'
                                        : 'PIN Reset (1234)',
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(colors: [Color(0xFF152F51), Color(0xFF10233E)]),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: kNavyBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'সামাজিক যোগাযোগ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: kTextPrimary,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                if (_canEditSocial)
                                  IconButton(
                                    tooltip: 'লিংক সম্পাদনা',
                                    onPressed: _editSocialLinks,
                                    icon: const Icon(
                                      Icons.edit,
                                      color: kGoldAccent,
                                    ),
                                  ),
                              ],
                            ),
                            Wrap(
                              spacing: 9,
                              runSpacing: 8,
                              children: [
                                if (_facebookLink.isNotEmpty)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(side: const BorderSide(color: kNavyBorder), foregroundColor: kTextPrimary),
                                    onPressed: () => _openExternal(_facebookLink),
                                    icon: const Icon(Icons.facebook, color: Color(0xFF1877F2)), label: const Text('Facebook'),
                                  ),
                                if (_whatsappLink.isNotEmpty)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(
                                        color: kNavyBorder,
                                      ),
                                      foregroundColor: kTextPrimary,
                                    ),
                                    onPressed: () => _openSocial(
                                      _whatsappLink,
                                      whatsapp: true,
                                    ),
                                    icon: const Icon(
                                      Icons.chat,
                                      color: Color(0xFF25D366),
                                    ),
                                    label: const Text('WhatsApp'),
                                  ),
                                if (_googleLink.isNotEmpty)
                                  OutlinedButton.icon(
                                    style: OutlinedButton.styleFrom(side: const BorderSide(color: kNavyBorder), foregroundColor: kTextPrimary),
                                    onPressed: () => _openExternal(_googleLink),
                                    icon: const Icon(Icons.language, color: Color(0xFFEA4335)), label: const Text('Google'),
                                  ),
                                if (_whatsappLink.isEmpty && _facebookLink.isEmpty && _googleLink.isEmpty)
                                  const Text(
                                    'এখনো যোগাযোগের লিংক যোগ করা হয়নি',
                                    style: TextStyle(
                                      color: kTextMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                if (_canEditSocial && _whatsappLink.isEmpty && _facebookLink.isEmpty && _googleLink.isEmpty)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      foregroundColor: kGoldAccent,
                                    ),
                                    onPressed: _editSocialLinks,
                                    icon: const Icon(Icons.add),
                                    label: const Text('লিংক যোগ করুন'),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      GridView.count(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        crossAxisCount: 2,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.65,
                        children: [
                          _stat(
                            'মোট জমা',
                            deposits,
                            const Color(0xFF4CAF50),
                            Icons.south_west,
                          ),
                          _stat(
                            'আমার বিনিয়োগ',
                            memberInvestment,
                            const Color(0xFF8E7CF0),
                            Icons.account_balance_wallet_rounded,
                          ),
                          _stat(
                            'সমিতির মোট বিনিয়োগ',
                            societyInvestment,
                            const Color(0xFF5C7CFA),
                            Icons.account_balance,
                          ),
                          _stat(
                            'আমার লাভ / আয়',
                            income,
                            const Color(0xFF42A5F5),
                            Icons.trending_up,
                          ),
                          _stat(
                            'সমিতির মোট লাভ',
                            societyProfit,
                            kGoldAccent,
                            Icons.emoji_events,
                          ),
                          _stat(
                            'লাভের প্রাপ্য অংশ',
                            memberProfitShare,
                            const Color(0xFF26A69A),
                            Icons.pie_chart,
                          ),
                          _stat(
                            'বকেয়া',
                            dues,
                            const Color(0xFFEF5350),
                            Icons.pending_actions,
                          ),
                          _stat(
                            'মোট ব্যয়',
                            expenses,
                            const Color(0xFFFF7043),
                            Icons.trending_down,
                          ),
                          _statInt(
                            'সক্রিয় প্রকল্প',
                            activeProjectCount,
                            const Color(0xFF29B6F6),
                            Icons.work_history,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      _sectionTitle('স্টেটমেন্ট ডাউনলোড'),
                      Row(children: [
                        Expanded(child: OutlinedButton.icon(onPressed: _downloadPersonalStatement, icon: const Icon(Icons.picture_as_pdf), label: const Text('এই সদস্যের হিসাব'))),
                        const SizedBox(width: 8),
                        Expanded(child: OutlinedButton.icon(onPressed: _downloadSocietyStatement, icon: const Icon(Icons.account_balance), label: const Text('সংগঠনের হিসাব'))),
                      ]),
                      const SizedBox(height: 16),
                      _sectionTitle('সদস্যের তথ্য'),
                      _info('ফোন', memberPhone),
                      _info(
                        'ইমেইল',
                        (widget.member['Email'] ?? widget.member['email'] ?? '—').toString(),
                      ),
                      _info('পদবি', role),
                      _info(
                        'অ্যাকাউন্টের ধরন',
                        (widget.member['Role'] ?? 'Member').toString(),
                      ),
                      const SizedBox(height: 16),
                      _sectionTitle('সাম্প্রতিক লেনদেন (${transactions.length})'),
                      if (transactions.isEmpty)
                        const _Empty(
                          text: 'এই সদস্যের নামে কোনো লেনদেন পাওয়া যায়নি',
                        )
                      else
                        ...transactions.take(50).map(_transaction),
                      const SizedBox(height: 16),
                      _sectionTitle(
                        'সদস্যের বিনিয়োগ (${memberContracts.length + memberProjects.length})',
                      ),
                      if (memberContracts.isEmpty &&
                          memberProjects.isEmpty)
                        const _Empty(
                          text:
                              'এই সদস্যের নামে কোনো বিনিয়োগ / কিস্তির চুক্তি পাওয়া যায়নি',
                        )
                      else ...[
                        ...memberContracts.take(30).map(
                              (v) => Card(
                                color: kNavyCard,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: kNavyBorder),
                                ),
                                child: ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: Color(0xFF2A2152),
                                    child: Icon(
                                      Icons.shopping_bag_rounded,
                                      color: Color(0xFFB39DFF),
                                    ),
                                  ),
                                  title: Text(
                                    (v['ProductName'] ??
                                            v['productName'] ??
                                            'কিস্তির পণ্য')
                                        .toString(),
                                    style: const TextStyle(
                                      color: kTextPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'কিস্তি • অবস্থা: ${(v['Status'] ?? v['status'] ?? '—')}',
                                    style: const TextStyle(
                                      color: kTextSecondary,
                                    ),
                                  ),
                                  trailing: Text(
                                    '৳ ${_amount(v['CostPrice'] ?? v['costPrice']).toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: kTextPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ...memberProjects.take(30).map(
                              (v) => Card(
                                color: kNavyCard,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  side: const BorderSide(color: kNavyBorder),
                                ),
                                child: ListTile(
                                  leading: const Icon(
                                    Icons.business_center,
                                    color: kGoldAccent,
                                  ),
                                  title: Text(
                                    (v['ProjectName'] ??
                                            v['projectName'] ??
                                            'প্রকল্প')
                                        .toString(),
                                    style: const TextStyle(
                                      color: kTextPrimary,
                                    ),
                                  ),
                                  subtitle: Text(
                                    'অবস্থা: ${(v['Status'] ?? '—')}',
                                    style: const TextStyle(
                                      color: kTextSecondary,
                                    ),
                                  ),
                                  trailing: Text(
                                    '৳ ${_amount(v['InvestAmount']).toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      color: kTextPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        'সমিতির মোট লাভ: ৳ ${societyProfit.toStringAsFixed(0)} • সদস্য: $societyMemberCount জন। লাভের প্রাপ্য অংশ = সমিতির সম্পন্ন প্রকল্পের মোট লাভ ÷ মোট সদস্যসংখ্যা হিসেবে দেখানো হয়েছে।',
                        style: const TextStyle(
                          fontSize: 12,
                          color: kTextMuted,
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _errorView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off,
                size: 44,
                color: Color(0xFFEF5350),
              ),
              const SizedBox(height: 12),
              Text(
                error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: kTextPrimary),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGoldAccent,
                  foregroundColor: Colors.white,
                ),
                onPressed: _load,
                child: const Text('আবার চেষ্টা করুন'),
              ),
            ],
          ),
        ),
      );

  Widget _stat(
    String title,
    double value,
    Color color,
    IconData icon,
  ) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNavyCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(color: kTextSecondary),
            ),
            Text(
              '৳ ${value.toStringAsFixed(0)}',
              style: TextStyle(
                color: color,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  Widget _statInt(
    String title,
    int value,
    Color color,
    IconData icon,
  ) =>
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: kNavyCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color),
            const SizedBox(height: 5),
            Text(
              title,
              style: const TextStyle(color: kTextSecondary),
            ),
            Text(
              '$value টি',
              style: TextStyle(
                color: color,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );

  Widget _sectionTitle(String t) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          t,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.bold,
            color: kTextPrimary,
          ),
        ),
      );

  Widget _info(String k, String v) => Card(
        color: kNavyCard,
        margin: const EdgeInsets.only(bottom: 5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: kNavyBorder),
        ),
        child: ListTile(
          dense: true,
          title: Text(
            k,
            style: const TextStyle(color: kTextSecondary),
          ),
          trailing: Text(
            v,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: kTextPrimary,
            ),
          ),
        ),
      );

  Widget _transaction(Map<String, dynamic> tx) {
    final type = (tx['Type'] ?? 'লেনদেন').toString();
    final paid = (tx['Status'] ?? 'Paid') == 'Paid';
    final amount = _amount(tx['Amount']);
    final isCredit = type == 'জমা' || type == 'আয়';

    return Card(
      color: kNavyCard,
      margin: const EdgeInsets.only(bottom: 7),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: kNavyBorder),
      ),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: (isCredit
                  ? const Color(0xFF4CAF50)
                  : const Color(0xFFFF9800))
              .withOpacity(.18),
          child: Icon(
            isCredit ? Icons.call_received : Icons.receipt_long,
            color: isCredit
                ? const Color(0xFF66BB6A)
                : const Color(0xFFFFA726),
          ),
        ),
        title: Text(
          type,
          style: const TextStyle(color: kTextPrimary),
        ),
        subtitle: Text(
          '${tx['Date'] ?? 'তারিখ নেই'} • ${paid ? 'পরিশোধিত' : 'বকেয়া'}',
          style: const TextStyle(color: kTextSecondary),
        ),
        trailing: Text(
          '৳ ${amount.toStringAsFixed(0)}',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isCredit
                ? const Color(0xFF66BB6A)
                : const Color(0xFFEF5350),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;

  const _Empty({required this.text});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(18),
        child: Center(
          child: Text(
            text,
            style: const TextStyle(color: kTextMuted),
          ),
        ),
      );
}