import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/api_service.dart';
import '../services/pdf_document_service.dart';
import 'package:printing/printing.dart';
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
  String telegramUrl = '';

  bool isLoadingStats = true;
  bool isUploading = false;
  bool isSavingSocial = false;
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
      facebookUrl = prefs.getString('social_facebook') ?? '';
      whatsappUrl = prefs.getString('social_whatsapp') ?? '';
      messengerUrl = prefs.getString('social_messenger') ?? '';
      telegramUrl = prefs.getString('social_telegram') ??
          prefs.getString('social_google') ??
          '';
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

        telegramUrl = _pickValue(current, [
          'Telegram',
          'telegram',
          'TelegramUrl',
          'telegramUrl',
          'telegramLink',
          'Google',
          'google',
          'GoogleUrl',
          'googleUrl',
          'googleLink',
        ]);
      });
      await _persistSocialLinks();
    } catch (e) {
      debugPrint('Profile details load failed: $e');
    }
  }

  Future<void> _persistSocialLinks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('social_facebook', facebookUrl);
    await prefs.setString('social_whatsapp', whatsappUrl);
    await prefs.setString('social_messenger', messengerUrl);
    await prefs.setString('social_telegram', telegramUrl);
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
    } else if (kind == 'Telegram' && !raw.startsWith('http')) {
      final user = raw.replaceAll('@', '').replaceAll(' ', '');
      raw = 'https://t.me/$user';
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
    final telegramController = TextEditingController(text: telegramUrl);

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
                      telegramController,
                      'Telegram ইউজারনেম বা লিংক',
                      Icons.telegram,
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
                            final currentPhone = phone.trim();
                            if (currentPhone.isEmpty) {
                              setDialogState(() => isSavingSocial = false);
                              _showMessage(
                                'ফোন নম্বর পাওয়া যায়নি। আবার লগইন করে চেষ্টা করুন।',
                                isError: true,
                              );
                              return;
                            }

                            final result =
                                await ApiService.updateMemberProfile(
                              phone: currentPhone,
                              whatsappLink: whatsappController.text.trim(),
                              messengerLink: messengerController.text.trim(),
                              facebookLink: facebookController.text.trim(),
                              telegramLink: telegramController.text.trim(),
                              googleLink: telegramController.text.trim(),
                            );

                            if (!mounted || !dialogContext.mounted) return;

                            final status =
                                (result['status'] ?? '').toString().toLowerCase();
                            final message =
                                (result['message'] ?? '').toString();
                            final ok = status == 'success' ||
                                message.toLowerCase().contains('updated') ||
                                message.contains('আপডেট');

                            if (ok) {
                              setState(() {
                                facebookUrl = facebookController.text.trim();
                                whatsappUrl = whatsappController.text.trim();
                                messengerUrl = messengerController.text.trim();
                                telegramUrl = telegramController.text.trim();
                              });
                              await _persistSocialLinks();

                              Navigator.pop(dialogContext);
                              _showMessage(
                                'সামাজিক যোগাযোগের লিংক ক্লাউডে সেভ হয়েছে।',
                              );
                            } else {
                              setDialogState(() => isSavingSocial = false);
                              _showMessage(
                                message.isNotEmpty
                                    ? message
                                    : 'লিংক আপডেট করা যায়নি।',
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
    telegramController.dispose();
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

        // সমবায় প্রজেক্ট — সকল সদস্য সক্রিয় প্রকল্প দেখতে পাবে
        final status = _valueOf(inv, 'Status', 'status');
        final isActive = status == 'সক্রিয়' ||
            status == 'সক্রিয়' ||
            status == 'চলমান' ||
            status.isEmpty;

        investment += _amountOf(
          inv['InvestAmount'] ?? inv['investAmount'],
        );

        projectProfit += _amountOf(
          inv['ProfitAmount'] ?? inv['profitAmount'],
        );

        if (isActive) {
          projectCount++;
          myInv.add(inv);
        }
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
    // সদস্য ও অ্যাডমিন — উভয়েই সম্পূর্ণ সংগঠনের হিসাব ডাউনলোড করতে পারবে
    // লেনদেন + বিনিয়োগ + কিস্তি আদায় একসাথে — হোমের cashInHand মিলিয়ে
    final fetched = await Future.wait([
      organization
          ? ApiService.getTransactions()
          : Future.value(myTransactions),
      ApiService.getInvestments().catchError((_) => <dynamic>[]),
      ApiService.getInstallmentData().catchError((_) => null),
    ]);

    final all = fetched[0];
    final investmentsRaw = fetched[1] is List ? fetched[1] as List : <dynamic>[];
    final installmentRes = fetched[2];

    final rows = all is List
        ? all.whereType<Map>().toList()
        : <Map>[];

    // চলমান বিনিয়োগ (হোমের মতো — সম্পন্ন/বাতিল বাদ)
    double liveInvestment = 0;
    for (final inv in investmentsRaw) {
      if (inv is! Map) continue;
      final status = _valueOf(inv, 'Status', 'status').trim().toLowerCase();
      final isActive = status == 'সক্রিয়' ||
          status == 'সক্রিয়' ||
          status == 'চলমান' ||
          status.isEmpty;
      if (!isActive) continue;
      liveInvestment += _amountOf(
        inv['InvestAmount'] ?? inv['investAmount'],
      );
    }
    // more_screen-এ আগে লোড থাকা মান fallback
    if (liveInvestment <= 0 && totalInvestment > 0) {
      liveInvestment = totalInvestment;
    }

    // কিস্তি/মুরাবাহা আদায় (চলমান চুক্তি)
    double installmentCollected = 0;
    if (installmentRes is Map) {
      final contracts = installmentRes['contracts'] is List
          ? installmentRes['contracts'] as List
          : const <dynamic>[];
      final payments = installmentRes['payments'] is List
          ? installmentRes['payments'] as List
          : const <dynamic>[];

      final activeIds = <String>{};
      for (final c in contracts) {
        if (c is! Map) continue;
        final status = _valueOf(c, 'Status', 'status').trim().toLowerCase();
        final cancelled = status == 'বাতিল' ||
            status == 'cancelled' ||
            status == 'সম্পন্ন' ||
            status == 'completed';
        if (cancelled) continue;
        final id = (c['ContractID'] ?? c['contractId'] ?? c['id'] ?? '')
            .toString();
        if (id.isNotEmpty) activeIds.add(id);
        installmentCollected += _amountOf(
          c['downPayment'] ?? c['DownPayment'],
        );
      }
      for (final p in payments) {
        if (p is! Map) continue;
        final cid =
            (p['ContractID'] ?? p['contractId'] ?? '').toString();
        if (cid.isEmpty || !activeIds.contains(cid)) continue;
        installmentCollected += _amountOf(p['Amount'] ?? p['amount']);
      }
    }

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
                    final selected = _filterStatementRows(rows, period);
                    final title =
                        '${organization ? 'সংগঠনের' : name} স্টেটমেন্ট - $period';
                    final table = _buildStatementTable(
                      selected: selected,
                      organization: organization,
                      period: period,
                      investments:
                          investmentsRaw.whereType<Map>().toList(),
                      installmentData:
                          installmentRes is Map ? installmentRes : null,
                    );

                    try {
                      final bytes = await PdfDocumentService.buildBytes(
                        title: title,
                        rows: table,
                        premiumStatement: true,
                      );
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                      // Printing.sharePdf ওয়েব/মোবাইল দুটোতেই ভালো কাজ করে
                      await Printing.sharePdf(
                        bytes: bytes,
                        filename:
                            'statement_${DateTime.now().millisecondsSinceEpoch}.pdf',
                      );
                      if (mounted) {
                        _showMessage('PDF শেয়ার/সেভ মেনু খোলা হয়েছে।');
                      }
                    } catch (e1) {
                      try {
                        final doc = await PdfDocumentService.create(
                          type: 'statement',
                          title: title,
                          rows: table,
                          premiumStatement: true,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                        await PdfDocumentService.share(doc);
                        if (mounted) {
                          _showMessage('PDF তৈরি হয়েছে।');
                        }
                      } catch (e2) {
                        if (mounted) {
                          _showMessage(
                            'PDF তৈরি করা যায়নি: $e2',
                            isError: true,
                          );
                        }
                      }
                    }
                  },
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('PDF সেভ / শেয়ার'),
                ),
                ElevatedButton.icon(
                  onPressed: () async {
                    final selected = _filterStatementRows(rows, period);
                    final title =
                        '${organization ? 'সংগঠনের' : name} স্টেটমেন্ট - $period';
                    if (dialogContext.mounted) {
                      Navigator.pop(dialogContext);
                    }
                    await _shareStatementPng(
                      selected,
                      title,
                      organization: organization,
                      period: period,
                      investments:
                          investmentsRaw.whereType<Map>().toList(),
                      installmentData:
                          installmentRes is Map ? installmentRes : null,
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

  /// YYYY-MM কী বের করা — ভুল তারিখ/খালি বাদ
  String? _txMonthKey(dynamic raw) {
    final s = (raw ?? '').toString().trim();
    if (s.isEmpty) return null;
    final parsed = DateTime.tryParse(s);
    if (parsed != null) {
      return '${parsed.year}-${parsed.month.toString().padLeft(2, '0')}';
    }
    // 2026-05-01 or 01/05/2026 style partial
    final iso = RegExp(r'(\d{4})[-/](\d{1,2})').firstMatch(s);
    if (iso != null) {
      return '${iso.group(1)}-${iso.group(2)!.padLeft(2, '0')}';
    }
    return null;
  }

  bool _inPeriod(String? monthKey, String period) {
    if (period == 'সকল মাস') return true;
    return monthKey != null && monthKey == period;
  }

  /// অ্যাপের রিয়েল লেনদেন + বিনিয়োগ API থেকে মেটা/লেজার।
  /// সিঙ্গেল মাস = শুধু সেই মাসের টোটাল ও বিস্তারিত।
  List<List<String>> _buildStatementTable({
    required List<Map> selected,
    required bool organization,
    required String period,
    List<Map> investments = const [],
    Map? installmentData,
  }) {
    double joma = 0;
    double khoroch = 0;
    double ay = 0;
    double bilombo = 0;

    String money(double v) => v.toStringAsFixed(0);

    bool isPaid(Map tx) {
      final status = (tx['Status'] ?? tx['status'] ?? 'Paid')
          .toString()
          .trim()
          .toLowerCase();
      // unpaid / pending / বকেয়া বাদ — ভুয়া জমা আসবে না
      if (status.contains('unpaid') ||
          status.contains('pending') ||
          status.contains('বকেয়া') ||
          status.contains('বকেয়া')) {
        return false;
      }
      return status.isEmpty ||
          status == 'paid' ||
          status == 'পরিশোধিত' ||
          status == 'সম্পন্ন';
    }

    // ---- লেনদেন টোটাল (শুধু পরিশোধিত + সঠিক টাইপ) ----
    for (final tx in selected) {
      if (!isPaid(tx)) continue;
      final amount = _amountOf(tx['Amount'] ?? tx['amount']);
      if (amount <= 0) continue;
      final type = _valueOf(tx, 'Type', 'type').trim();

      if (type == 'জমা') {
        joma += amount;
      } else if (type == 'বিলম্ব ফী' || type == 'বিলম্ব ফি') {
        bilombo += amount;
        joma += amount;
      } else if (type == 'খরচ' || type == 'ব্যয়' || type == 'উত্তোলন') {
        khoroch += amount;
      } else if (type == 'আয়' || type == 'আয়') {
        ay += amount;
      }
      // অন্য টাইপ জমায় যোগ হবে না
    }

    // ---- বিনিয়োগ: পিরিয়ড অনুযায়ী ফিল্টার + বিস্তারিত সারি ----
    double biniyog = 0;
    final investRows = <List<String>>[];
    for (final inv in investments) {
      final status = _valueOf(inv, 'Status', 'status').trim().toLowerCase();
      final isActive = status == 'সক্রিয়' ||
          status == 'সক্রিয়' ||
          status == 'চলমান' ||
          status.isEmpty;
      // সব মাস: শুধু চলমান; সিঙ্গেল মাস: সেই মাসের এন্ট্রি (স্ট্যাটাস নমনীয়)
      final dateRaw =
          inv['Date'] ?? inv['date'] ?? inv['StartDate'] ?? inv['startDate'];
      final mk = _txMonthKey(dateRaw);
      final inPeriod = _inPeriod(mk, period);

      if (period == 'সকল মাস') {
        if (!isActive) continue;
      } else {
        if (!inPeriod) continue;
      }

      final amount = _amountOf(inv['InvestAmount'] ?? inv['investAmount']);
      if (amount <= 0) continue;
      biniyog += amount;

      final project = _valueOf(inv, 'ProjectName', 'projectName');
      final sector = _valueOf(inv, 'Sector', 'sector');
      final desc = [
        'বিনিয়োগ',
        if (project.isNotEmpty) project,
        if (sector.isNotEmpty) sector,
      ].join(' • ');
      final dateStr = (dateRaw ?? '').toString();
      investRows.add([
        dateStr,
        desc,
        '-',
        '-',
        '',
        '-',
        money(amount),
      ]);
    }

    // ---- কিস্তি আদায়: পিরিয়ড অনুযায়ী ----
    double aday = ay; // আয়কে আদায়ের অংশ ধরা হয়
    if (installmentData != null) {
      final contracts = installmentData['contracts'] is List
          ? installmentData['contracts'] as List
          : const <dynamic>[];
      final payments = installmentData['payments'] is List
          ? installmentData['payments'] as List
          : const <dynamic>[];

      final activeIds = <String>{};
      for (final c in contracts) {
        if (c is! Map) continue;
        final status = _valueOf(c, 'Status', 'status').trim().toLowerCase();
        final cancelled = status == 'বাতিল' ||
            status == 'cancelled' ||
            status == 'সম্পন্ন' ||
            status == 'completed';
        if (cancelled) continue;
        final id =
            (c['ContractID'] ?? c['contractId'] ?? c['id'] ?? '').toString();
        if (id.isNotEmpty) activeIds.add(id);

        final downDate = c['StartDate'] ?? c['startDate'] ?? c['Date'] ?? c['date'];
        if (_inPeriod(_txMonthKey(downDate), period)) {
          final down = _amountOf(c['downPayment'] ?? c['DownPayment']);
          if (down > 0) aday += down;
        }
      }
      for (final p in payments) {
        if (p is! Map) continue;
        final cid = (p['ContractID'] ?? p['contractId'] ?? '').toString();
        if (cid.isEmpty || !activeIds.contains(cid)) continue;
        final pDate = p['Date'] ?? p['date'] ?? p['Timestamp'] ?? p['timestamp'];
        if (!_inPeriod(_txMonthKey(pDate), period)) continue;
        final amt = _amountOf(p['Amount'] ?? p['amount']);
        if (amt > 0) aday += amt;
      }
    }

    final savings = joma;
    // হোম: cashInHand = সঞ্চয় - বিনিয়োগ + আদায় - খরচ
    final cashInHand = savings - biniyog + aday - khoroch;

    final table = <List<String>>[
      if (organization) ...[
        ['সংগঠনের নাম', name.isNotEmpty ? name : 'বিনিয়োগ উদ্যোক্তা'],
        ['সদস্য সংখ্যা', totalMembers > 0 ? '$totalMembers' : '—'],
      ] else ...[
        ['সদস্যের নাম', name],
        ['মোবাইল', phone],
        ['সদস্য আইডি', phone.isNotEmpty ? phone : name],
      ],
      ['হিসাবের ধরন', organization ? 'সংগঠন হিসাব' : 'সদস্য হিসাব'],
      ['সময়কাল', period],
      ['প্রতিবেদন তারিখ', DateTime.now().toIso8601String().split('T').first],
      ['মোট জমা', money(joma)],
      ['মোট সঞ্চয়', money(savings)],
      ['মোট খরচ', money(khoroch)],
      ['মোট আয়', money(ay)],
      ['মোট বিনিয়োগ', money(biniyog)],
      ['মোট আদায়', money(aday)],
      ['মোট অবশিষ্ট', money(cashInHand)],
      ['অবশিষ্ট', money(cashInHand)],
      if (bilombo > 0) ['বিলম্ব ফী', money(bilombo)],
    ];

    // ---- লেজার: শুধু সঠিক কলামে ----
    final limited = selected.length > 400 ? selected.sublist(0, 400) : selected;
    for (final tx in limited) {
      if (!isPaid(tx)) continue;
      final amount = _amountOf(tx['Amount'] ?? tx['amount']);
      if (amount <= 0) continue;

      final date = (tx['Date'] ??
              tx['date'] ??
              tx['Timestamp'] ??
              tx['timestamp'] ??
              '')
          .toString()
          .trim();
      // খালি তারিখের সারি মাস-গ্রুপে ভুয়া মাস তৈরি করে — বাদ
      if (date.isEmpty) continue;

      final type = _valueOf(tx, 'Type', 'type').trim();
      final note = _valueOf(tx, 'Note', 'note');
      final member = _valueOf(tx, 'MemberName', 'memberName');
      final amountStr = money(amount);

      final isJoma = type == 'জমা' || type == 'বিলম্ব ফী' || type == 'বিলম্ব ফি';
      final isOut = type == 'খরচ' || type == 'ব্যয়' || type == 'উত্তোলন';
      final isIncome = type == 'আয়' || type == 'আয়';
      final isInvest = type.contains('বিনিয়োগ') ||
          type.contains('বিনিয়োগ') ||
          type.toLowerCase().contains('invest');
      final isAday = type.contains('আদায়') ||
          type.contains('আদায়') ||
          note.contains('আদায়');

      // অজানা টাইপ — লেজারে আনব না (ভুয়া জমা বন্ধ)
      if (!isJoma && !isOut && !isIncome && !isInvest && !isAday) continue;

      final desc = [
        if (type.isNotEmpty) type,
        if (note.isNotEmpty) note,
        if (organization && member.isNotEmpty) member,
      ].join(' • ');

      table.add([
        date,
        desc.isEmpty ? type : desc,
        isOut ? amountStr : '-',
        isJoma ? amountStr : '-',
        '',
        (isIncome || isAday) ? amountStr : '-',
        isInvest ? amountStr : '-',
      ]);
    }

    // বিনিয়োগের নাম + এমাউন্ট সারি
    table.addAll(investRows);

    return table;
  }

  Future<void> _shareStatementPng(
    List<Map> rows,
    String title, {
    required bool organization,
    required String period,
    List<Map> investments = const [],
    Map? installmentData,
  }) async {
    try {
      final table = _buildStatementTable(
        selected: rows,
        organization: organization,
        period: period,
        investments: investments,
        installmentData: installmentData,
      );

      final pdfBytes = await PdfDocumentService.buildBytes(
        title: title,
        rows: table,
        premiumStatement: true,
      );

      // PDF → PNG raster (প্রতি পৃষ্ঠা আলাদা ফাইল)
      final pages = await Printing.raster(pdfBytes, dpi: 120).toList();
      if (pages.isEmpty) {
        throw Exception('স্টেটমেন্ট পৃষ্ঠা তৈরি হয়নি');
      }

      final files = <XFile>[];
      for (var i = 0; i < pages.length; i++) {
        final img = await pages[i].toPng();
        files.add(
          XFile.fromData(
            img,
            mimeType: 'image/png',
            name:
                'statement_${DateTime.now().millisecondsSinceEpoch}_$i.png',
          ),
        );
      }

      await Share.shareXFiles(files, text: title);
      if (mounted) {
        _showMessage('PNG তৈরি হয়েছে। শেয়ার মেনু থেকে Save করুন।');
      }
    } catch (e) {
      if (mounted) {
        _showMessage('PNG তৈরি করা যায়নি: $e', isError: true);
      }
    }
  }


  void _showActiveProjects() {
    final active = <Map<String, dynamic>>[];

    for (final inv in myInvestments) {
      if (inv is! Map) continue;
      final status = (inv['Status'] ?? inv['status'] ?? '')
          .toString()
          .trim()
          .toLowerCase();
      final isActive = status == 'সক্রিয়' ||
          status == 'সক্রিয়' ||
          status == 'চলমান' ||
          status.isEmpty;
      if (!isActive) continue;
      active.add({
        'ProjectName': inv['ProjectName'] ?? inv['projectName'] ?? 'প্রকল্প',
        'InvestAmount': inv['InvestAmount'] ?? inv['investAmount'] ?? 0,
        'ProfitAmount': inv['ProfitAmount'] ?? inv['profitAmount'] ?? 0,
        'Status': inv['Status'] ?? inv['status'] ?? 'চলমান',
      });
    }

    // যদি সদস্য-ভিত্তিক ফিল্টারে প্রজেক্ট না থাকে, সব চলমান প্রজেক্ট দেখানো (সমবায়)
    if (active.isEmpty) {
      // myInvestments already member-filtered; keep empty message
    }

    _showHistoryDialog('সক্রিয় প্রকল্প', active, true);
  }


  bool _isProfitWithdrawalRow(dynamic tx) {
    if (tx is! Map) return false;
    final type = (tx['Type'] ?? tx['type'] ?? '').toString().trim();
    final lower = type.toLowerCase();
    return type == 'লাভ উত্তোলন' ||
        lower.contains('উত্তোলন') ||
        lower.contains('withdraw');
  }

  Future<List<Map<String, dynamic>>> _loadProfitWithdrawalRows() async {
    List<dynamic> source = myTransactions;
    if (_isAdmin) {
      try {
        final all = await ApiService.getTransactions();
        if (all is List) source = all;
      } catch (_) {}
    }

    final rows = source
        .where(_isProfitWithdrawalRow)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    rows.sort((a, b) {
      final da = DateTime.tryParse(
            (a['Date'] ?? a['date'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse(
            (b['Date'] ?? b['date'] ?? '').toString(),
          ) ??
          DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });

    if (!_isAdmin) {
      final my = name.trim().toLowerCase();
      return rows.where((row) {
        final m = (row['MemberName'] ?? row['memberName'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        return my.isEmpty || m == my;
      }).toList();
    }

    return rows;
  }

  Future<void> _showProfitWithdrawals() async {
    if (!mounted) return;

    List<Map<String, dynamic>> rows = await _loadProfitWithdrawalRows();
    // প্রত্যেকের প্রোফাইলে শুধু নিজের নাম — অন্য সদস্যের নাম দেখাবে না
    final ownName = name.trim();
    final List<String> memberNames =
        ownName.isNotEmpty ? <String>[ownName] : <String>[];

    if (!mounted) return;

    const sectors = <String>[
      'বিনিয়োগ প্রকল্প',
      'কিস্তি / মুরাবাহা',
      'স্টক ব্যবসা',
      'ডিলারশিপ',
      'অনলাইন ব্যবসা',
      'অন্যান্য',
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> refreshList() async {
              final fresh = await _loadProfitWithdrawalRows();
              setSheetState(() => rows = fresh);
            }

            Future<void> openCreateForm() async {
              if (memberNames.isEmpty) {
                _showMessage(
                  'প্রোফাইলের নাম পাওয়া যায়নি। আবার লগইন করুন।',
                  isError: true,
                );
                return;
              }

              // শুধু নিজের নাম — পরিবর্তনযোগ্য নয়
              String? selectedMember = memberNames.first;
              String selectedSector = sectors.first;
              final amountCtrl = TextEditingController();
              final noteCtrl = TextEditingController();
              DateTime selectedDate = DateTime.now();
              bool saving = false;

              await showDialog<void>(
                context: context,
                builder: (dialogContext) {
                  return StatefulBuilder(
                    builder: (context, setDialogState) {
                      return AlertDialog(
                        title: const Text('নতুন লাভ উত্তোলন'),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InputDecorator(
                                decoration: const InputDecoration(
                                  labelText: 'সদস্যের নাম',
                                  border: OutlineInputBorder(),
                                ),
                                child: Text(
                                  selectedMember ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 15,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: amountCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'পরিমাণ (৳)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              const SizedBox(height: 12),
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('তারিখ'),
                                subtitle: Text(
                                  '${selectedDate.year}-'
                                  '${selectedDate.month.toString().padLeft(2, '0')}-'
                                  '${selectedDate.day.toString().padLeft(2, '0')}',
                                ),
                                trailing: const Icon(Icons.calendar_month),
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: context,
                                    initialDate: selectedDate,
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2100),
                                  );
                                  if (picked != null) {
                                    setDialogState(
                                      () => selectedDate = picked,
                                    );
                                  }
                                },
                              ),
                              const SizedBox(height: 8),
                              DropdownButtonFormField<String>(
                                value: selectedSector,
                                isExpanded: true,
                                decoration: const InputDecoration(
                                  labelText: 'লাভের খাত',
                                  border: OutlineInputBorder(),
                                ),
                                items: sectors
                                    .map(
                                      (s) => DropdownMenuItem(
                                        value: s,
                                        child: Text(s),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setDialogState(
                                      () => selectedSector = v,
                                    );
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                controller: noteCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText: 'নোট (ঐচ্ছিক)',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: saving
                                ? null
                                : () => Navigator.pop(dialogContext),
                            child: const Text('বাতিল'),
                          ),
                          ElevatedButton(
                            onPressed: saving
                                ? null
                                : () async {
                                    final member =
                                        (selectedMember ?? '').trim();
                                    final amount =
                                        amountCtrl.text.trim();
                                    if (member.isEmpty) {
                                      _showMessage(
                                        'সদস্য নির্বাচন করুন।',
                                        isError: true,
                                      );
                                      return;
                                    }
                                    final parsed = double.tryParse(
                                      amount.replaceAll(',', ''),
                                    );
                                    if (parsed == null || parsed <= 0) {
                                      _showMessage(
                                        'সঠিক পরিমাণ লিখুন।',
                                        isError: true,
                                      );
                                      return;
                                    }

                                    final extra = noteCtrl.text.trim();
                                    final note = extra.isEmpty
                                        ? 'খাত: $selectedSector'
                                        : 'খাত: $selectedSector | $extra';
                                    final dateStr =
                                        '${selectedDate.year}-'
                                        '${selectedDate.month.toString().padLeft(2, '0')}-'
                                        '${selectedDate.day.toString().padLeft(2, '0')}';

                                    setDialogState(() => saving = true);
                                    try {
                                      final res =
                                          await ApiService.addTransaction(
                                        type: 'লাভ উত্তোলন',
                                        amount: amount,
                                        note: note,
                                        memberName: member,
                                        status: 'Paid',
                                        date: dateStr,
                                        paymentMethod: 'Cash',
                                      );

                                      final ok = res['status'] == 'success' ||
                                          (res['message'] ?? '')
                                              .toString()
                                              .toLowerCase()
                                              .contains('success') ||
                                          (res['message'] ?? '')
                                              .toString()
                                              .contains('সংরক্ষণ');

                                      if (!ok) {
                                        _showMessage(
                                          (res['message'] ??
                                                  'উত্তোলন সংরক্ষণ ব্যর্থ')
                                              .toString(),
                                          isError: true,
                                        );
                                        setDialogState(() => saving = false);
                                        return;
                                      }

                                      if (dialogContext.mounted) {
                                        Navigator.pop(dialogContext);
                                      }
                                      _showMessage('লাভ উত্তোলন সংরক্ষণ হয়েছে।');
                                      await refreshList();
                                      // হোম/মোর স্ট্যাটস রিফ্রেশ
                                      if (mounted) {
                                        // ignore: unawaited_futures
                                        _fetchStats();
                                      }
                                    } catch (e) {
                                      _showMessage(
                                        'সংরক্ষণ ব্যর্থ: $e',
                                        isError: true,
                                      );
                                      setDialogState(() => saving = false);
                                    }
                                  },
                            child: saving
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('সংরক্ষণ'),
                          ),
                        ],
                      );
                    },
                  );
                },
              );

              amountCtrl.dispose();
              noteCtrl.dispose();
            }

            return DraggableScrollableSheet(
              initialChildSize: 0.75,
              maxChildSize: 0.95,
              minChildSize: 0.5,
              expand: false,
              builder: (_, scrollController) {
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
                      child: Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'লাভ উত্তোলন তালিকা',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: openCreateForm,
                            icon: const Icon(Icons.add_circle_outline),
                            label: const Text('নতুন'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: rows.isEmpty
                          ? const Center(
                              child: Text(
                                'এখনো কোনো লাভ উত্তোলন নেই',
                                style: TextStyle(color: Colors.black54),
                              ),
                            )
                          : ListView.separated(
                              controller: scrollController,
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                8,
                                12,
                                20,
                              ),
                              itemCount: rows.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (_, index) {
                                final item = rows[index];
                                final member = (item['MemberName'] ??
                                        item['memberName'] ??
                                        '')
                                    .toString();
                                final amount = (item['Amount'] ??
                                        item['amount'] ??
                                        0)
                                    .toString();
                                final date = (item['Date'] ??
                                        item['date'] ??
                                        '')
                                    .toString();
                                final note = (item['Note'] ??
                                        item['note'] ??
                                        '')
                                    .toString();

                                return Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.greenLight
                                        .withOpacity(.35),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppColors.green.withOpacity(.25),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              member.isEmpty
                                                  ? 'নাম উল্লেখ নেই'
                                                  : member,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w700,
                                                fontSize: 15,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            '৳ $amount',
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.darkGreen,
                                              fontSize: 15,
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        date,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.black54,
                                        ),
                                      ),
                                      if (note.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          note,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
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
                      // ৪টি সামারি বাটন (eye toggle সরানো — বিনিয়োগ সবসময় দৃশ্যমান)
                      Column(
                        children: [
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
                                '৳ ${(totalInvestment + totalDeposit).toStringAsFixed(0)}',
                                Icons.account_balance_wallet_rounded,
                                () => _showHistoryDialog(
                                  'আমার বিনিয়োগের বিবরণ',
                                  myInvestments,
                                  true,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 9),
                          Row(
                            children: [
                              _goldSummary(
                                'সক্রিয় প্রকল্প',
                                '$activeProjects টি',
                                Icons.layers_rounded,
                                _showActiveProjects,
                              ),
                              const SizedBox(width: 9),
                              _greenSummary(
                                'লাভ উত্তোলন',
                                'তালিকা',
                                Icons.payments_outlined,
                                _showProfitWithdrawals,
                              ),
                            ],
                          ),
                        ],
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
                  const Color(0xFF229ED9),
                  const Icon(
                    Icons.telegram,
                    color: Colors.white,
                    size: 26,
                  ),
                  () => _openSocial(telegramUrl, 'Telegram'),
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