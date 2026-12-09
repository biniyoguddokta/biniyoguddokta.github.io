import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../services/pdf_document_service.dart';
import '../app_state.dart';
import 'login_screen.dart';
import 'app_settings_screen.dart';
import 'advanced_features_screen.dart';
import 'migration_preview_screen.dart';

class AppColors {
  static const Color darkGreen = Color(0xFF075B38);
  static const Color green = Color(0xFF0B8F50);
  static const Color greenLight = Color(0xFFD9FFE9);
  static const Color gold = Color(0xFFFFD36A);
  static const Color goldMid = Color(0xFFE5B93F);
  static const Color goldDark = Color(0xFFC99720);
  static const Color text = Color(0xFF26352D);
  static const Color muted = Color(0xFF7A8F84);
  static const Color divider = Color(0xFFE5EBE7);
  static const Color logout = Color(0xFFD84343);
}

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  String name = '';
  String role = '';
  String phone = '';
  String profilePicUrl = '';

  String memberNo = '';
  String joinDate = '';
  String address = '';

  String facebookUrl = '';
  String whatsappUrl = '';
  String messengerUrl = '';
  String googleUrl = '';

  bool isLoadingStats = true;
  bool isUploading = false;
  bool isSavingSocial = false;
  bool _showInvestment = false;

  double totalDeposit = 0;
  double myProfitShare = 0;
  double myIncome = 0;
  double totalInvestment = 0;

  double projectProfitShare = 0;
  double installmentProfitShare = 0;

  int activeProjects = 0;
  int totalMembers = 0;

  List<dynamic> myTransactions = [];
  List<dynamic> myInvestments = [];

  bool get _isAdmin {
    final value = role.trim().toLowerCase();
    return value == 'admin' || value == 'administrator';
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;

    setState(() {
      name = prefs.getString('userName') ?? 'User';
      role = prefs.getString('userRole') ?? 'Member';
      phone = prefs.getString('userPhone') ?? '';

      final savedPic = prefs.getString('userPic') ?? '';
      profilePicUrl = savedPic.isEmpty
          ? ''
          : savedPic.startsWith('data:image/')
              ? savedPic
              : '$savedPic${savedPic.contains('?') ? '&' : '?'}t=${DateTime.now().millisecondsSinceEpoch}';
    });

    await Future.wait([
      _loadProfileDetails(),
      _fetchStats(),
    ]);
  }

  String _cleanPhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.startsWith('0') ? digits.substring(1) : digits;
  }

  String _pickValue(Map data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  Future<void> _loadProfileDetails() async {
    try {
      final members = await ApiService.getAllMembers();
      if (members is! List) return;

      final current = members.cast<dynamic>().firstWhere(
        (m) {
          if (m is! Map) return false;
          return _cleanPhone(
                (m['Phone'] ?? m['phone'] ?? '').toString(),
              ) ==
              _cleanPhone(phone);
        },
        orElse: () => null,
      );

      if (current is! Map || !mounted) return;

      setState(() {
        memberNo = _pickValue(current, [
          'MemberID',
          'MemberId',
          'memberId',
          'MemberNo',
          'memberNo',
          'ID',
        ]);

        joinDate = _pickValue(current, [
          'JoinDate',
          'joinDate',
          'JoiningDate',
          'joiningDate',
          'Date',
        ]);

        address = _pickValue(current, [
          'Address',
          'address',
          'PresentAddress',
          'presentAddress',
        ]);

        facebookUrl = _pickValue(current, [
          'Facebook',
          'facebook',
          'FacebookUrl',
          'facebookUrl',
        ]);

        whatsappUrl = _pickValue(current, [
          'WhatsApp',
          'Whatsapp',
          'whatsapp',
          'WhatsAppUrl',
          'whatsappUrl',
        ]);

        messengerUrl = _pickValue(current, [
          'Messenger',
          'messenger',
          'MessengerUrl',
          'messengerUrl',
        ]);

        googleUrl = _pickValue(current, [
          'Google',
          'google',
          'GoogleUrl',
          'googleUrl',
        ]);
      });
    } catch (e) {
      debugPrint('Profile details load failed: $e');
    }
  }

  Future<void> _openSocial(String value, String kind) async {
    if (value.trim().isEmpty) {
      _showMessage('$kind লিংক যুক্ত করা হয়নি।');
      return;
    }

    String raw = value.trim();

    if (kind == 'WhatsApp' && !raw.startsWith('http')) {
      raw = 'https://wa.me/${raw.replaceAll(RegExp(r'\D'), '')}';
    } else if (kind == 'Messenger' && !raw.startsWith('http')) {
      raw = 'https://m.me/${raw.replaceAll('@', '')}';
    } else if (!raw.startsWith('http')) {
      raw = 'https://$raw';
    }

    final uri = Uri.tryParse(raw);

    if (uri == null ||
        !await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        )) {
      _showMessage('$kind লিংক খোলা যায়নি।', isError: true);
    }
  }

  Future<void> _editSocialLinks() async {
    final facebookController = TextEditingController(text: facebookUrl);
    final whatsappController = TextEditingController(text: whatsappUrl);
    final messengerController = TextEditingController(text: messengerUrl);
    final googleController = TextEditingController(text: googleUrl);

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text(
                'সামাজিক যোগাযোগের লিংক',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _socialInput(
                      facebookController,
                      'Facebook লিংক',
                      Icons.facebook,
                    ),
                    const SizedBox(height: 12),
                    _socialInput(
                      whatsappController,
                      'WhatsApp নম্বর বা লিংক',
                      Icons.chat_rounded,
                    ),
                    const SizedBox(height: 12),
                    _socialInput(
                      messengerController,
                      'Messenger লিংক',
                      Icons.messenger_outline_rounded,
                    ),
                    const SizedBox(height: 12),
                    _socialInput(
                      googleController,
                      'Google / Website লিংক',
                      Icons.language_rounded,
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSavingSocial
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('বাতিল'),
                ),
                ElevatedButton(
                  onPressed: isSavingSocial
                      ? null
                      : () async {
                          setDialogState(() => isSavingSocial = true);

                          try {
                            // ১. এখানে প্যারামিটারের নাম সংশোধন করা হয়েছে
                            final result =
                                await ApiService.updateMemberProfile(
                              phone: phone,
                              whatsappLink: whatsappController.text.trim(),
                              messengerLink: messengerController.text.trim(),
                              facebookLink: facebookController.text.trim(),
                              googleLink: googleController.text.trim(),
                            );

                            if (!mounted || !dialogContext.mounted) return;

                            if (result['status'] == 'success' ||
                                result['message'] == 'Updated') {
                              setState(() {
                                facebookUrl = facebookController.text.trim();
                                whatsappUrl = whatsappController.text.trim();
                                messengerUrl = messengerController.text.trim();
                                googleUrl = googleController.text.trim();
                              });

                              Navigator.pop(dialogContext);
                              _showMessage('সামাজিক যোগাযোগের লিংক আপডেট হয়েছে।');
                            } else {
                              setDialogState(() => isSavingSocial = false);
                              _showMessage(
                                result['message']?.toString() ??
                                    'লিংক আপডেট করা যায়নি।',
                                isError: true,
                              );
                            }
                          } catch (e) {
                            if (dialogContext.mounted) {
                              setDialogState(() => isSavingSocial = false);
                            }
                            _showMessage(
                              'লিংক আপডেট করা যায়নি: $e',
                              isError: true,
                            );
                          }
                        },
                  child: isSavingSocial
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('সেভ করুন'),
                ),
              ],
            );
          },
        );
      },
    );

    facebookController.dispose();
    whatsappController.dispose();
    messengerController.dispose();
    googleController.dispose();
  }

  Widget _socialInput(
    TextEditingController controller,
    String label,
    IconData icon,
  ) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.url,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: AppColors.green),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(13),
        ),
      ),
    );
  }

  Future<void> _pickAndUploadProfilePic() async {
    if (isUploading) return;

    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 900,
        maxHeight: 900,
      );

      if (image == null || !mounted) return;

      setState(() => isUploading = true);

      final bytes = await image.readAsBytes();
      final base64Data = 'data:image/jpeg;base64,${base64Encode(bytes)}';

      final result = await ApiService.updateProfilePic(
        phone: phone,
        base64: base64Data,
      );

      if (result['status'] == 'success' ||
          result['message'] == 'Updated' ||
          result['message'].toString().contains('302')) {
        final members = await ApiService.getAllMembers();

        if (members is List) {
          final myData = members.cast<dynamic>().firstWhere(
            (m) {
              if (m is! Map) return false;
              return _cleanPhone(
                    (m['Phone'] ?? m['phone'] ?? '').toString(),
                  ) ==
                  _cleanPhone(phone);
            },
            orElse: () => null,
          );

          if (myData is Map) {
            final pic = _pickValue(myData, [
              'ProfilePicUrl',
              'profilePicUrl',
              'ProfilePic',
              'profilePic',
            ]);

            if (pic.isNotEmpty) {
              final prefs = await SharedPreferences.getInstance();
              await prefs.setString('userPic', pic);

              if (mounted) {
                setState(() => profilePicUrl = pic);
              }
            }
          }
        }

        if (mounted) {
          _showMessage('প্রোফাইল ছবি আপডেট হয়েছে।');
        }
      } else {
        _showMessage(
          result['message']?.toString() ?? 'ছবি আপলোড করা যায়নি।',
          isError: true,
        );
      }
    } catch (e) {
      _showMessage('ছবি আপলোড করা যায়নি: $e', isError: true);
    } finally {
      if (mounted) setState(() => isUploading = false);
    }
  }

  double _amountOf(dynamic value) {
    return double.tryParse(
          (value ?? '0').toString().replaceAll(',', '').trim(),
        ) ??
        0;
  }

  String _valueOf(dynamic item, String key, [String alternate = '']) {
    if (item is! Map) return '';
    return (item[key] ?? (alternate.isEmpty ? null : item[alternate]) ?? '')
        .toString()
        .trim();
  }

  Future<void> _fetchStats() async {
    if (!mounted) return;
    setState(() => isLoadingStats = true);

    try {
      final results = await Future.wait([
        ApiService.getAllMembers(),
        ApiService.getTransactions(),
        ApiService.getInvestments(),
        ApiService.getInstallmentData(),
      ]);

      final members = results[0] is List
          ? results[0] as List
          : <dynamic>[];

      final transactions = results[1] is List
          ? results[1] as List
          : <dynamic>[];

      final investments = results[2] is List
          ? results[2] as List
          : <dynamic>[];

      final installmentData = results[3];

      final contracts = installmentData is Map &&
              installmentData['contracts'] is List
          ? installmentData['contracts'] as List
          : <dynamic>[];

      final myTx = transactions.where((tx) {
        if (tx is! Map) return false;

        final txPhone = _valueOf(tx, 'Phone', 'phone');
        final txName = _valueOf(tx, 'MemberName', 'memberName');

        return (txPhone.isNotEmpty &&
                _cleanPhone(txPhone) == _cleanPhone(phone)) ||
            (txName.isNotEmpty && txName == name.trim());
      }).toList();

      double deposit = 0;
      double income = 0;

      for (final tx in myTx) {
        if (tx is! Map) continue;

        final status = _valueOf(tx, 'Status', 'status').toLowerCase();
        if (status.isNotEmpty &&
            status != 'paid' &&
            status != 'পরিশোধিত' &&
            status != 'সম্পন্ন') {
          continue;
        }

        final amount = _amountOf(tx['Amount'] ?? tx['amount']);
        final type = _valueOf(tx, 'Type', 'type');

        if (type == 'জমা' || type == 'বিলম্ব ফী') {
          deposit += amount;
        }

        if (type == 'আয়' || type == 'আয়') {
          income += amount;
        }
      }

      double investment = 0;
      double projectProfit = 0;
      int projectCount = 0;
      final myInv = <dynamic>[];

      for (final inv in investments) {
        if (inv is! Map) continue;

        final invPhone = _valueOf(inv, 'Phone', 'phone');
        final invMember = _valueOf(inv, 'MemberName', 'memberName');

        final belongsToMe =
            (invPhone.isNotEmpty &&
                _cleanPhone(invPhone) == _cleanPhone(phone)) ||
            (invMember.isNotEmpty && invMember == name.trim());

        if (!belongsToMe) continue;

        investment += _amountOf(
          inv['InvestAmount'] ?? inv['investAmount'],
        );

        projectProfit += _amountOf(
          inv['ProfitAmount'] ?? inv['profitAmount'],
        );

        final status = _valueOf(inv, 'Status', 'status');
        if (status == 'সক্রিয়' || status == 'চলমান') {
          projectCount++;
        }

        myInv.add(inv);
      }

      double installmentProfit = 0;
      int activeInstallments = 0;

      for (final contract in contracts) {
        if (contract is! Map) continue;

        final contractPhone = _valueOf(contract, 'Phone', 'phone');
        final contractMember = _valueOf(
          contract,
          'MemberName',
          'memberName',
        );

        final belongsToMe =
            (contractPhone.isNotEmpty &&
                _cleanPhone(contractPhone) == _cleanPhone(phone)) ||
            (contractMember.isNotEmpty &&
                contractMember == name.trim());

        if (!belongsToMe) continue;

        final cost = _amountOf(
          contract['CostPrice'] ?? contract['costPrice'],
        );
        final sale = _amountOf(
          contract['SalePrice'] ?? contract['salePrice'],
        );

        installmentProfit +=
            (sale - cost).clamp(0.0, double.infinity).toDouble();

        final status = _valueOf(contract, 'Status', 'status').toLowerCase();
        if (![
          'সম্পন্ন',
          'বাতিল',
          'cancelled',
          'completed',
        ].contains(status)) {
          activeInstallments++;
        }
      }

      final memberCount = members.isEmpty ? 1 : members.length;

      final projectShare = projectProfit / memberCount;
      final installmentShare = installmentProfit / memberCount;

      if (!mounted) return;

      setState(() {
        totalMembers = members.length;
        myTransactions = myTx.reversed.toList();
        totalDeposit = deposit;
        myIncome = income;
        totalInvestment = investment;
        projectProfitShare = projectShare;
        installmentProfitShare = installmentShare;
        myProfitShare = projectShare + installmentShare;
        activeProjects = projectCount + activeInstallments;
        myInvestments = myInv;
        isLoadingStats = false;
      });
    } catch (e) {
      if (mounted) setState(() => isLoadingStats = false);
      debugPrint('MoreScreen stats load failed: $e');
    }
  }

  void _showIncomeBreakdown() {
    final entries = <Map<String, dynamic>>[
      {
        'title': 'বিনিয়োগ প্রকল্পের লাভ',
        'amount': projectProfitShare,
        'icon': Icons.trending_up_rounded,
      },
      {
        'title': 'কিস্তি পণ্যের লাভ',
        'amount': installmentProfitShare,
        'icon': Icons.shopping_bag_outlined,
      },
      {
        'title': 'অন্যান্য আয়',
        'amount': myIncome,
        'icon': Icons.account_balance_wallet_outlined,
      },
    ];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      builder: (context) {
        final total = myProfitShare + myIncome;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'আমার লাভ / আয়ের বিবরণ',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                ...entries.map((entry) {
                  final amount = entry['amount'] as double;

                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: AppColors.greenLight,
                      child: Icon(
                        entry['icon'] as IconData,
                        color: AppColors.darkGreen,
                      ),
                    ),
                    title: Text(entry['title'] as String),
                    trailing: Text(
                      '৳ ${amount.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.darkGreen,
                      ),
                    ),
                  );
                }),
                const Divider(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'মোট লাভ / আয়',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      '৳ ${total.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.green,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : AppColors.darkGreen,
      ),
    );
  }

  Future<void> _downloadStatement({required bool organization}) async {
    final all = organization
        ? await ApiService.getTransactions()
        : myTransactions;

    final rows = all is List
        ? all.whereType<Map>().toList()
        : <Map>[];

    if (!mounted) return;

    String period = 'সকল মাস';
    final monthOptions = <String>{'সকল মাস'};

    for (final tx in rows) {
      final date = (
        tx['Date'] ??
        tx['date'] ??
        tx['Timestamp'] ??
        tx['timestamp'] ??
        ''
      ).toString();

      final parsed = DateTime.tryParse(date);
      if (parsed != null) {
        monthOptions.add(
          '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}',
        );
      }
    }

    final sortedMonths = monthOptions.toList()
      ..sort((a, b) {
        if (a == 'সকল মাস') return -1;
        if (b == 'সকল মাস') return 1;
        return b.compareTo(a);
      });

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final scheme = Theme.of(context).colorScheme;

            return AlertDialog(
              title: Text(
                organization ? 'সম্পূর্ণ সংগঠনের হিসাব' : 'আমার হিসাব',
              ),
              content: DropdownButtonFormField<String>(
                value: period,
                isExpanded: true,
                dropdownColor: scheme.surface,
                style: TextStyle(
                  color: scheme.onSurface,
                  fontSize: 15,
                ),
                decoration: InputDecoration(
                  labelText: 'সময় নির্বাচন',
                  labelStyle: TextStyle(color: scheme.onSurfaceVariant),
                  filled: true,
                  fillColor: scheme.surfaceContainerHighest,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                items: sortedMonths.map((month) {
                  return DropdownMenuItem<String>(
                    value: month,
                    child: Text(
                      month,
                      style: TextStyle(color: scheme.onSurface),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => period = value);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('বাতিল'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext);

                    final selected = _filterStatementRows(rows, period);
                    final table = <List<String>>[
                      ['লেনদেনের তারিখ / সদস্য', 'বিবরণ / পরিমাণ'],
                    ];

                    for (final tx in selected) {
                      table.add([
                        '${tx['Date'] ?? tx['date'] ?? ''}\n'
                            '${tx['MemberName'] ?? tx['memberName'] ?? ''}',
                        '${tx['Type'] ?? tx['type'] ?? tx['Note'] ?? tx['note'] ?? ''}\n'
                            '৳ ${tx['Amount'] ?? tx['amount'] ?? 0}',
                      ]);
                    }

                    final title =
                        '${organization ? 'সংগঠনের' : name} স্টেটমেন্ট - $period';

                    try {
                      final doc = await PdfDocumentService.create(
                        type: 'statement',
                        title: title,
                        rows: table,
                      );

                      // Share sheet থেকে Save to device / Drive নির্বাচন করা যাবে।
                      await PdfDocumentService.share(doc);

                      if (mounted) {
                        _showMessage('PDF তৈরি হয়েছে। শেয়ার মেনু থেকে Save করুন।');
                      }
                    } catch (e) {
                      if (mounted) {
                        _showMessage(
                          'PDF তৈরি করা যায়নি: $e',
                          isError: true,
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('PDF সেভ / শেয়ার'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext);
                    final selected = _filterStatementRows(rows, period);

                    await _shareStatementPng(
                      selected,
                      '${organization ? 'সংগঠনের' : name} স্টেটমেন্ট - $period',
                    );
                  },
                  icon: const Icon(Icons.image_outlined),
                  label: const Text('PNG সেভ / শেয়ার'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  List<Map> _filterStatementRows(List<Map> rows, String period) {
    if (period == 'সকল মাস') return rows;

    return rows.where((tx) {
      final date = DateTime.tryParse(
        (
          tx['Date'] ??
          tx['date'] ??
          tx['Timestamp'] ??
          tx['timestamp'] ??
          ''
        ).toString(),
      );

      if (date == null) return false;

      final key =
          '${date.year}-${date.month.toString().padLeft(2, '0')}';

      return key == period;
    }).toList();
  }

  Future<void> _shareStatementPng(List<Map> rows, String title) async {
    final boundaryKey = GlobalKey();

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 620,
            height: 420,
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: boundaryKey,
                child: Material(
                  color: Colors.white,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'বিনিয়োগ উদ্যোক্তা',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkGreen,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                        const Divider(height: 24),
                        ...rows.map(
                          (tx) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    '${tx['Date'] ?? tx['date'] ?? ''}\n'
                                    '${tx['MemberName'] ?? tx['memberName'] ?? ''}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '${tx['Type'] ?? tx['type'] ?? tx['Note'] ?? tx['note'] ?? ''}\n'
                                    '৳ ${tx['Amount'] ?? tx['amount'] ?? 0}',
                                    textAlign: TextAlign.end,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.text,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Divider(height: 1),
                        const SizedBox(height: 12),
                        Text(
                          'তৈরির তারিখ: ${DateTime.now()}',
                          style: const TextStyle(
                            fontSize: 10,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('বন্ধ'),
            ),
            ElevatedButton.icon(
              onPressed: () async {
                try {
                  await WidgetsBinding.instance.endOfFrame;

                  final render =
                      boundaryKey.currentContext?.findRenderObject();

                  if (render is! RenderRepaintBoundary) {
                    throw Exception('PNG preview unavailable');
                  }

                  final image = await render.toImage(pixelRatio: 2.5);
                  final data = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );

                  if (data == null) {
                    throw Exception('PNG encode failed');
                  }

                  final bytes = data.buffer.asUint8List();

                  if (dialogContext.mounted) {
                    Navigator.pop(dialogContext);
                  }

                  await Share.shareXFiles(
                    [
                      XFile.fromData(
                        bytes,
                        mimeType: 'image/png',
                        name:
                            'statement_${DateTime.now().millisecondsSinceEpoch}.png',
                      ),
                    ],
                    text: title,
                  );
                } catch (e) {
                  if (mounted) {
                    _showMessage('PNG তৈরি করা যায়নি: $e', isError: true);
                  }
                }
              },
              icon: const Icon(Icons.save_alt_rounded),
              label: const Text('সেভ / শেয়ার'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        _showMessage('PNG তৈরি করা যায়নি: $e', isError: true);
      }
    }
  }

  void _showIncomeHistory() {
    final incomeRows = myTransactions.where((tx) {
      if (tx is! Map) return false;
      final type = (tx['Type'] ?? tx['type'] ?? '').toString();
      return type == 'আয়' || type == 'আয়';
    }).toList();

    _showHistoryDialog('অন্যান্য আয়ের হিস্ট্রি', incomeRows, false);
  }

  void _showHistoryDialog(
    String title,
    List<dynamic> data,
    bool isInvestment,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (_, scrollController) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(15),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Divider(),
            Expanded(
              child: data.isEmpty
                  ? const Center(child: Text('কোনো ডেটা নেই'))
                  : ListView.builder(
                      controller: scrollController,
                      itemCount: data.length,
                      itemBuilder: (context, index) {
                        final item = data[index];
                        if (item is! Map) {
                          return const SizedBox.shrink();
                        }

                        if (isInvestment) {
                          return ListTile(
                            leading: const Icon(
                              Icons.menu_book,
                              color: AppColors.darkGreen,
                            ),
                            title: Text(
                              (item['ProjectName'] ??
                                      item['projectName'] ??
                                      '')
                                  .toString(),
                            ),
                            subtitle: Text(
                              '৳ ${item['InvestAmount'] ?? item['investAmount'] ?? 0}'
                              ' | লাভ: ৳ ${item['ProfitAmount'] ?? item['profitAmount'] ?? 0}',
                            ),
                            trailing: Text(
                              (item['Status'] ?? item['status'] ?? '')
                                  .toString(),
                            ),
                          );
                        }

                        final type =
                            (item['Type'] ?? item['type'] ?? '').toString();

                        return ListTile(
                          leading: Icon(
                            type == 'জমা'
                                ? Icons.arrow_downward_rounded
                                : Icons.arrow_upward_rounded,
                            color: type == 'জমা' ? Colors.green : Colors.red,
                          ),
                          title: Text(type),
                          subtitle: Text(
                            (item['Note'] ?? item['note'] ?? '').toString(),
                          ),
                          trailing: Text(
                            '৳ ${item['Amount'] ?? item['amount'] ?? 0}',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  void _showFullImage() {
    if (profilePicUrl.isEmpty) return;

    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Container(
              width: double.infinity,
              height: double.infinity,
              color: Colors.black87,
              alignment: Alignment.center,
              child: _profileImage(
                url: profilePicUrl, // ২. এখানে url: যোগ করা হয়েছে
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _profileImage({
    required String url,
    required double width,
    required double height,
    BoxFit fit = BoxFit.cover,
  }) {
    if (url.startsWith('data:image/')) {
      try {
        return Image.memory(
          base64Decode(url.substring(url.indexOf(',') + 1)),
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, __, ___) => const Icon(
            Icons.person,
            size: 56,
            color: AppColors.greenLight,
          ),
        );
      } catch (_) {
        return const Icon(
          Icons.person,
          size: 56,
          color: AppColors.greenLight,
        );
      }
    }

    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => const Icon(
          Icons.person,
          size: 56,
          color: AppColors.greenLight,
        ),
      );
    }

    return const Icon(
      Icons.person,
      size: 56,
      color: AppColors.greenLight,
    );
  }

  Future<void> _logout() async {
    try {
      await ApiService.logout();
      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (route) => false,
      );
    } catch (e) {
      _showMessage('লগআউট করা যায়নি: $e', isError: true);
    }
  }

  void _showPinChangeDialog() {
    final oldPinController = TextEditingController();
    final newPinController = TextEditingController();
    final confirmPinController = TextEditingController();

    bool isSaving = false;
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> submitPin() async {
            if (isSaving) return;

            final oldPin = oldPinController.text.trim();
            final newPin = newPinController.text.trim();
            final confirmPin = confirmPinController.text.trim();

            if (!RegExp(r'^\d{4,10}$').hasMatch(oldPin)) {
              _showMessage('পুরোনো PIN ৪ থেকে ১০ ডিজিটের হতে হবে।',
                  isError: true);
              return;
            }

            if (!RegExp(r'^\d{4,10}$').hasMatch(newPin)) {
              _showMessage('নতুন PIN ৪ থেকে ১০ ডিজিটের হতে হবে।',
                  isError: true);
              return;
            }

            if (RegExp(r'^(\d)\1{3,9}$').hasMatch(newPin)) {
              _showMessage('একই সংখ্যা বারবার ব্যবহার করা যাবে না।',
                  isError: true);
              return;
            }

            if (newPin == oldPin) {
              _showMessage('নতুন PIN পুরোনো PIN থেকে আলাদা হতে হবে।',
                  isError: true);
              return;
            }

            if (newPin != confirmPin) {
              _showMessage('নতুন PIN এবং কনফার্ম PIN মিলছে না।',
                  isError: true);
              return;
            }

            setDialogState(() => isSaving = true);

            try {
              final result = await ApiService.updatePin(
                phone: phone,
                oldPin: oldPin,
                newPin: newPin,
              );

              if (!mounted || !dialogContext.mounted) return;

              if (result['status'] == 'success') {
                Navigator.pop(dialogContext);
                _showMessage('PIN সফলভাবে আপডেট হয়েছে।');
              } else {
                setDialogState(() => isSaving = false);
                _showMessage(
                  result['message']?.toString() ?? 'PIN পরিবর্তন করা যায়নি।',
                  isError: true,
                );
              }
            } catch (e) {
              if (!dialogContext.mounted) return;
              setDialogState(() => isSaving = false);
              _showMessage('PIN পরিবর্তন করা যায়নি: $e', isError: true);
            }
          }

          return AlertDialog(
            title: const Text('PIN পরিবর্তন করুন'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _pinField(
                    oldPinController,
                    'পুরোনো PIN',
                    obscureOld,
                    () => setDialogState(() => obscureOld = !obscureOld),
                  ),
                  const SizedBox(height: 12),
                  _pinField(
                    newPinController,
                    'নতুন PIN (৪-১০ ডিজিট)',
                    obscureNew,
                    () => setDialogState(() => obscureNew = !obscureNew),
                  ),
                  const SizedBox(height: 12),
                  _pinField(
                    confirmPinController,
                    'নতুন PIN কনফার্ম করুন',
                    obscureConfirm,
                    () => setDialogState(
                      () => obscureConfirm = !obscureConfirm,
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed:
                    isSaving ? null : () => Navigator.pop(dialogContext),
                child: const Text('বাতিল'),
              ),
              ElevatedButton(
                onPressed: isSaving ? null : submitPin,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('সেভ'),
              ),
            ],
          );
        },
      ),
    ).then((_) {
      oldPinController.dispose();
      newPinController.dispose();
      confirmPinController.dispose();
    });
  }

  Widget _pinField(
    TextEditingController controller,
    String label,
    bool obscure,
    VoidCallback toggle,
  ) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: TextInputType.number,
      maxLength: 10,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_off : Icons.visibility,
          ),
          onPressed: toggle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF101B17)
          : const Color(0xFFF3F6F4),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          child: Column(
            children: [
              _buildGreenHeader(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                child: Column(
                  children: [
                    _buildNameAndRole(),
                    const SizedBox(height: 16),
                    _buildProfileInfo(isDark),
                    const SizedBox(height: 16),
                    if (isLoadingStats)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: CircularProgressIndicator(),
                      )
                    else ...[
                      Row(
                        children: [
                          _greenSummary(
                            'মোট লাভ / আয়',
                            '৳ ${(myProfitShare + myIncome).toStringAsFixed(0)}',
                            Icons.trending_up_rounded,
                            _showIncomeBreakdown,
                          ),
                          const SizedBox(width: 9),
                          _greenSummary(
                            'আমার বিনিয়োগ',
                            _showInvestment
                                ? '৳ ${(totalInvestment + totalDeposit).toStringAsFixed(0)}'
                                : '৳ ******',
                            Icons.account_balance_wallet_rounded,
                            () => _showHistoryDialog(
                              'আমার বিনিয়োগের বিবরণ',
                              myInvestments,
                              true,
                            ),
                          ),
                          const SizedBox(width: 9),
                          _goldSummary(
                            'সক্রিয় প্রকল্প',
                            '$activeProjects টি',
                            Icons.layers_rounded,
                            () => _showHistoryDialog(
                              'আমার লেনদেনের হিস্ট্রি',
                              myTransactions,
                              false,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _whiteCard(
                        isDark,
                        child: Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'বিনিয়োগের পরিমাণ দেখান',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _showInvestment = !_showInvestment;
                                });
                              },
                              icon: Icon(
                                _showInvestment
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                                color: AppColors.green,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    _whiteCard(
                      isDark,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'স্টেটমেন্ট ডাউনলোড',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkGreen,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _statementTile(
                                  'আমার হিসাব',
                                  'শুধু নিজের প্রোফাইল',
                                  [
                                    AppColors.darkGreen,
                                    AppColors.green,
                                  ],
                                  Colors.white,
                                  () => _downloadStatement(
                                    organization: false,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _statementTile(
                                  'সম্পূর্ণ সংগঠনের হিসাব',
                                  'সকল সদস্যের',
                                  [
                                    AppColors.goldMid,
                                    AppColors.goldDark,
                                  ],
                                  const Color(0xFF2B1F00),
                                  () => _downloadStatement(
                                    organization: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _whiteCard(
                      isDark,
                      padding: EdgeInsets.zero,
                      child: Column(
                        children: [
                          if (_isAdmin)
                            _menuRow(
                              Icons.cloud_sync_outlined,
                              'Firebase Migration Preview',
                              () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      const MigrationPreviewScreen(),
                                ),
                              ),
                            ),
                          _menuRow(
                            Icons.auto_awesome,
                            'উন্নত ফিচারসমূহ',
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const AdvancedFeaturesScreen(),
                              ),
                            ),
                          ),
                          _menuRow(
                            Icons.notifications_none_rounded,
                            'নোটিফিকেশন সেটিংস',
                            () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    const AppSettingsScreen(),
                              ),
                            ),
                          ),
                          _menuRow(
                            Icons.security_rounded,
                            'সুরক্ষা ও গোপনীয়তা (PIN)',
                            _showPinChangeDialog,
                          ),
                          ValueListenableBuilder<ThemeMode>(
                            valueListenable: themeNotifier,
                            builder: (_, mode, __) {
                              return SwitchListTile(
                                secondary: const Icon(
                                  Icons.dark_mode,
                                  color: AppColors.green,
                                ),
                                title: const Text('ডার্ক মোড'),
                                value: mode == ThemeMode.dark,
                                activeColor: AppColors.green,
                                onChanged: (value) async {
                                  themeNotifier.value = value
                                      ? ThemeMode.dark
                                      : ThemeMode.light;

                                  final prefs =
                                      await SharedPreferences.getInstance();

                                  await prefs.setBool(
                                    'isDarkMode',
                                    value,
                                  );
                                },
                              );
                            },
                          ),
                          _menuRow(
                            Icons.info_outline_rounded,
                            'অ্যাপ সম্পর্কে',
                            () => showAboutDialog(
                              context: context,
                              applicationName: 'বিনিয়োগ উদ্যোক্তা',
                              applicationVersion: '1.0.0',
                              children: const [
                                Text('সমিতির সব হিসাব এক অ্যাপে।'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 56,
                      child: ElevatedButton.icon(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout),
                        label: const Text(
                          'লগআউট',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.logout,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGreenHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.darkGreen,
            Color(0xFF006B3F),
          ],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(36),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const SizedBox(width: 48),
                const Text(
                  'প্রোফাইল',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                IconButton(
                  tooltip: 'সামাজিক যোগাযোগের লিংক সম্পাদনা',
                  onPressed: _editSocialLinks,
                  icon: const Icon(
                    Icons.edit_outlined,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Stack(
              children: [
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.greenLight,
                  ),
                  child: GestureDetector(
                    onTap: profilePicUrl.isNotEmpty
                        ? _showFullImage
                        : _pickAndUploadProfilePic,
                    child: CircleAvatar(
                      radius: 52,
                      backgroundColor: const Color(0xFF0F8A52),
                      child: ClipOval(
                        child: SizedBox(
                          width: 104,
                          height: 104,
                          child: _profileImage(
                            url: profilePicUrl,
                            width: 104,
                            height: 104,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 2,
                  child: GestureDetector(
                    onTap: isUploading ? null : _pickAndUploadProfilePic,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.goldMid,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white,
                          width: 3,
                        ),
                      ),
                      child: isUploading
                          ? const Padding(
                              padding: EdgeInsets.all(8),
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(
                              Icons.photo_camera_outlined,
                              size: 18,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _socialCircle(
                  const Color(0xFF1877F2),
                  const Icon(
                    Icons.facebook,
                    color: Colors.white,
                    size: 27,
                  ),
                  () => _openSocial(facebookUrl, 'Facebook'),
                ),
                const SizedBox(width: 14),
                _socialCircle(
                  const Color(0xFF25D366),
                  const Icon(
                    Icons.chat_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                  () => _openSocial(whatsappUrl, 'WhatsApp'),
                ),
                const SizedBox(width: 14),
                _socialCircle(
                  const Color(0xFF0866FF),
                  const Icon(
                    Icons.messenger_outline_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                  () => _openSocial(messengerUrl, 'Messenger'),
                ),
                const SizedBox(width: 14),
                _socialCircle(
                  Colors.white,
                  const Text(
                    'G',
                    style: TextStyle(
                      color: Color(0xFF4285F4),
                      fontSize: 25,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  () => _openSocial(googleUrl, 'Google'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _socialCircle(
    Color color,
    Widget child,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(.12),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: child,
      ),
    );
  }

  Widget _buildNameAndRole() {
    return Column(
      children: [
        Text(
          name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            color: AppColors.darkGreen,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 18,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: AppColors.gold,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            _isAdmin ? 'অ্যাডমিন' : 'সাধারণ সদস্য',
            style: const TextStyle(
              color: Color(0xFF3A2A00),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileInfo(bool isDark) {
    return _whiteCard(
      isDark,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _infoRow(
            'সদস্য নং',
            memberNo.isEmpty ? '—' : memberNo,
            'মোবাইল',
            phone.isEmpty ? '—' : phone,
          ),
          const Divider(height: 1, color: AppColors.divider),
          _infoRow(
            'যোগদানের তারিখ',
            joinDate.isEmpty ? '—' : joinDate,
            'ঠিকানা',
            address.isEmpty ? '—' : address,
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String a, String av, String b, String bv) {
    return IntrinsicHeight(
      child: Row(
        children: [
          _infoCell(a, av),
          Container(width: 1, color: AppColors.divider),
          _infoCell(b, bv),
        ],
      ),
    );
  }

  Widget _infoCell(String label, String value) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _greenSummary(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 105,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF0B7A45),
                Color(0xFF06A25A),
              ],
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.darkGreen.withOpacity(.12),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: AppColors.greenLight, size: 19),
              Text(
                label,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.greenLight,
                ),
              ),
              FittedBox(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _goldSummary(
    String label,
    String value,
    IconData icon,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          height: 105,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                AppColors.goldMid,
                AppColors.goldDark,
              ],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(
                icon,
                color: const Color(0xFF3A2A00),
                size: 19,
              ),
              Text(
                label,
                maxLines: 2,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF3A2A00),
                ),
              ),
              FittedBox(
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2B1F00),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statementTile(
    String title,
    String subtitle,
    List<Color> colors,
    Color textColor,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        constraints: const BoxConstraints(minHeight: 86),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                color: textColor,
              ),
            ),
            const SizedBox(height: 7),
            Icon(
              Icons.picture_as_pdf_rounded,
              color: textColor,
              size: 19,
            ),
          ],
        ),
      ),
    );
  }

  Widget _whiteCard(
    bool isDark, {
    required Widget child,
    EdgeInsets padding = const EdgeInsets.all(15),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D2A24) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.darkGreen.withOpacity(.07),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _menuRow(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      leading: const Icon(Icons.circle, color: AppColors.green, size: 9),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.muted,
      ),
      onTap: onTap,
    );
  }
}