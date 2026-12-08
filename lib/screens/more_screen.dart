
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';
import '../app_state.dart';
import 'login_screen.dart';
import 'app_settings_screen.dart';
import 'advanced_features_screen.dart';
import 'migration_preview_screen.dart';

class MoreScreen extends StatefulWidget {
  const MoreScreen({super.key});

  @override
  State<MoreScreen> createState() => _MoreScreenState();
}

class _MoreScreenState extends State<MoreScreen> {
  String name = "", role = "", phone = "", profilePicUrl = "";

  bool isLoadingStats = true;
  bool isUploading = false;
  bool _showInvestment = false;

  double totalDeposit = 0.0;
  double myProfitShare = 0.0;
  double myIncome = 0.0;
  double totalInvestment = 0.0;

  int activeProjects = 0;
  int totalMembers = 0;

  List<dynamic> myTransactions = [];
  List<dynamic> myInvestments = [];

  bool get _isAdmin {
    final normalizedRole = role.trim().toLowerCase();
    return normalizedRole == 'admin' ||
        normalizedRole == 'administrator';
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
      name = prefs.getString('userName') ?? "User";
      role = prefs.getString('userRole') ?? "Member";
      phone = prefs.getString('userPhone') ?? "";

      final savedPic = prefs.getString('userPic') ?? "";

      if (savedPic.isNotEmpty) {
        profilePicUrl =
            "$savedPic&t=${DateTime.now().millisecondsSinceEpoch}";
      } else {
        profilePicUrl = "";
      }
    });

    _fetchStats();
  }

  double _amountOf(dynamic value) {
    return double.tryParse(
          (value ?? '0').toString().replaceAll(',', '').trim(),
        ) ??
        0.0;
  }

  String _valueOf(dynamic item, String key, [String alternate = '']) {
    if (item is! Map) return '';

    return (item[key] ?? item[alternate] ?? '').toString().trim();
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

      final membersRes = results[0];
      final txRes = results[1];
      final invRes = results[2];
      final installmentRes = results[3];

      final members =
          membersRes is List ? membersRes : <dynamic>[];

      final transactions =
          txRes is List ? txRes : <dynamic>[];

      final investments =
          invRes is List ? invRes : <dynamic>[];

      final contracts = installmentRes is Map &&
              installmentRes['contracts'] is List
          ? installmentRes['contracts'] as List
          : <dynamic>[];

      bool isActiveInvestment(dynamic item) {
        final status = _valueOf(item, 'Status', 'status');
        return status == 'সক্রিয়' || status == 'চলমান';
      }

      bool isActiveContract(dynamic item) {
        final status =
            _valueOf(item, 'Status', 'status').toLowerCase();

        return ![
          'সম্পন্ন',
          'বাতিল',
          'cancelled',
          'completed',
        ].contains(status);
      }

      final myTx = transactions.where((tx) {
        if (tx is! Map) return false;

        return _valueOf(tx, 'MemberName', 'memberName') ==
            name.trim();
      }).toList();

      double tempDeposit = 0.0;
      double tempIncome = 0.0;

      for (final tx in myTx) {
        if (tx is! Map) continue;

        final status = _valueOf(tx, 'Status', 'status');

        if (status != 'Paid') continue;

        final amount = _amountOf(
          tx['Amount'] ?? tx['amount'],
        );

        final type = _valueOf(tx, 'Type', 'type');

        if (type == 'জমা' || type == 'বিলম্ব ফী') {
          tempDeposit += amount;
        }

        if (type == 'আয়') {
          tempIncome += amount;
        }
      }

      double tempInvestment = 0.0;
      double totalProjectProfit = 0.0;

      int tempActiveProjects = 0;

      final myInv = <dynamic>[];

      for (final inv in investments) {
        if (inv is! Map) continue;

        tempInvestment += _amountOf(
          inv['InvestAmount'] ?? inv['investAmount'],
        );

        totalProjectProfit += _amountOf(
          inv['ProfitAmount'] ?? inv['profitAmount'],
        );

        if (isActiveInvestment(inv)) {
          tempActiveProjects++;
        }

        myInv.add(inv);
      }

      double installmentProfit = 0.0;
      int activeInstallments = 0;

      for (final contract in contracts) {
        if (contract is! Map) continue;

        final cost = _amountOf(
          contract['CostPrice'] ?? contract['costPrice'],
        );

        final sale = _amountOf(
          contract['SalePrice'] ?? contract['salePrice'],
        );

        installmentProfit +=
            (sale - cost).clamp(0.0, double.infinity).toDouble();

        if (isActiveContract(contract)) {
          activeInstallments++;
        }
      }

      final memberCount = members.length;

      final totalExpectedProfit =
          totalProjectProfit + installmentProfit;

      final equalMemberProfit = memberCount > 0
          ? totalExpectedProfit / memberCount
          : 0.0;

      if (!mounted) return;

      setState(() {
        totalMembers = memberCount;
        myTransactions = myTx.reversed.toList();
        totalDeposit = tempDeposit;
        myIncome = tempIncome;
        totalInvestment = tempInvestment;
        activeProjects =
            tempActiveProjects + activeInstallments;
        myInvestments = myInv;
        myProfitShare = equalMemberProfit;
        isLoadingStats = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoadingStats = false);

      debugPrint('MoreScreen stats load failed: $e');
    }
  }

  void _showMessage(
    String message, {
    bool isError = false,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
      ),
    );
  }

  Future<void> _pickAndUploadProfilePic() async {
    if (isUploading) return;

    try {
      final ImagePicker picker = ImagePicker();

      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 10,
        maxWidth: 200,
        maxHeight: 200,
      );

      if (image == null || !mounted) return;

      setState(() => isUploading = true);

      final imageBytes = await image.readAsBytes();

      final base64String = base64Encode(imageBytes);
      final base64Data = "data:image/jpeg;base64,$base64String";

      final res = await ApiService.updateProfilePic(
        phone: phone,
        base64: base64Data,
      );

      if (res['status'] == "success" ||
          res['message'] == "Updated" ||
          res['message'].toString().contains("302")) {
        final members = await ApiService.getAllMembers();

        if (members is List) {
          String cleanPhone(String value) {
            final digits = value.replaceAll(RegExp(r'\D'), '');
            return digits.startsWith('0')
                ? digits.substring(1)
                : digits;
          }

          final myData = members.cast<dynamic>().firstWhere(
            (m) {
              if (m is! Map) return false;

              final memberPhone =
                  (m['Phone'] ?? m['phone'] ?? '').toString();

              return cleanPhone(memberPhone) == cleanPhone(phone);
            },
            orElse: () => null,
          );

          if (myData != null) {
            final pic = myData is Map
                ? (myData['ProfilePicUrl'] ??
                        myData['profilePicUrl'])
                    ?.toString()
                : null;

            if (pic != null && pic.isNotEmpty) {
              final prefs =
                  await SharedPreferences.getInstance();

              final newPicUrl = pic.startsWith('data:image/')
                  ? pic
                  : "$pic&t=${DateTime.now().millisecondsSinceEpoch}";

              await prefs.setString('userPic', newPicUrl);

              if (!mounted) return;

              setState(() => profilePicUrl = newPicUrl);
            }
          }
        }

        _showMessage("প্রোফাইল ছবি আপডেট হয়েছে!");
      } else {
        _showMessage(
          res['message']?.toString() ?? "ছবি আপলোডে সমস্যা হয়েছে!",
          isError: true,
        );
      }
    } catch (e) {
      _showMessage(
        "ছবি আপলোড করা যায়নি: $e",
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => isUploading = false);
      }
    }
  }

  Future<void> _logout() async {
    try {
      await ApiService.logout();

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      _showMessage(
        "লগআউট করা যায়নি: $e",
        isError: true,
      );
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

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          Future<void> submitPin() async {
            if (isSaving) return;

            final oldPin = oldPinController.text.trim();
            final newPin = newPinController.text.trim();
            final confirmPin =
                confirmPinController.text.trim();

            if (!RegExp(r'^\d{4,10}$').hasMatch(oldPin)) {
              _showMessage(
                "পুরোনো PIN ৪ থেকে ১০ ডিজিটের হতে হবে।",
                isError: true,
              );
              return;
            }

            if (!RegExp(r'^\d{4,10}$').hasMatch(newPin)) {
              _showMessage(
                "নতুন PIN ৪ থেকে ১০ ডিজিটের হতে হবে!",
                isError: true,
              );
              return;
            }

            if (RegExp(r'^(\d)\1{3,9}$').hasMatch(newPin)) {
              _showMessage(
                "একই সংখ্যা বারবার ব্যবহার করা যাবে না!",
                isError: true,
              );
              return;
            }

            if (newPin == oldPin) {
              _showMessage(
                "নতুন PIN পুরোনো PIN থেকে আলাদা হতে হবে।",
                isError: true,
              );
              return;
            }

            if (newPin != confirmPin) {
              _showMessage(
                "নতুন PIN এবং কনফার্ম PIN মিলছে না!",
                isError: true,
              );
              return;
            }

            setDialogState(() => isSaving = true);

            try {
              // পুরোনো PIN Worker-এ পাঠানো হবে।
              // Firestore-এর PIN field থেকে যাচাই করা হবে না।
              final res = await ApiService.updatePin(
                phone: phone,
                oldPin: oldPin,
                newPin: newPin,
              );

              if (!mounted || !dialogContext.mounted) return;

              if (res['status'] == 'success') {
                Navigator.pop(dialogContext);

                _showMessage("PIN সফলভাবে আপডেট হয়েছে!");
              } else {
                setDialogState(() => isSaving = false);

                _showMessage(
                  res['message']?.toString() ??
                      "PIN পরিবর্তন করা যায়নি।",
                  isError: true,
                );
              }
            } catch (e) {
              if (!dialogContext.mounted) return;

              setDialogState(() => isSaving = false);

              _showMessage(
                "PIN পরিবর্তন করা যায়নি: $e",
                isError: true,
              );
            }
          }

          return AlertDialog(
            title: const Text("PIN পরিবর্তন করুন"),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: oldPinController,
                    obscureText: obscureOld,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    decoration: InputDecoration(
                      labelText: "পুরোনো PIN",
                      counterText: "",
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureOld
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setDialogState(
                            () => obscureOld = !obscureOld,
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: newPinController,
                    obscureText: obscureNew,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    decoration: InputDecoration(
                      labelText: "নতুন PIN (৪-১০ ডিজিট)",
                      counterText: "",
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setDialogState(
                            () => obscureNew = !obscureNew,
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmPinController,
                    obscureText: obscureConfirm,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    decoration: InputDecoration(
                      labelText: "নতুন PIN কনফার্ম করুন",
                      counterText: "",
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscureConfirm
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                        onPressed: () {
                          setDialogState(
                            () => obscureConfirm = !obscureConfirm,
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSaving
                    ? null
                    : () => Navigator.pop(dialogContext),
                child: const Text("বাতিল"),
              ),
              ElevatedButton(
                onPressed: isSaving ? null : submitPin,
                child: isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Text("সেভ"),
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

  void _showHistoryDialog(
    String title,
    List<dynamic> data,
    bool isInvestment,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(25),
        ),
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
                  ? const Center(
                      child: Text("কোনো ডেটা নেই"),
                    )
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
                              color: Color(0xFF142F52),
                            ),
                            title: Text(
                              (item['ProjectName'] ??
                                      item['projectName'] ??
                                      '')
                                  .toString(),
                            ),
                            subtitle: Text(
                              "৳ ${item['InvestAmount'] ?? item['investAmount'] ?? 0} | লাভ: ৳ ${item['ProfitAmount'] ?? item['profitAmount'] ?? 0}",
                            ),
                            trailing: Text(
                              (item['Status'] ??
                                      item['status'] ??
                                      '')
                                  .toString(),
                            ),
                          );
                        }

                        final type =
                            (item['Type'] ?? item['type'] ?? '')
                                .toString();

                        return ListTile(
                          leading: Icon(
                            type == 'জমা'
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            color: type == 'জমা'
                                ? Colors.green
                                : Colors.red,
                          ),
                          title: Text(type),
                          subtitle: Text(
                            (item['Note'] ??
                                    item['note'] ??
                                    '')
                                .toString(),
                          ),
                          trailing: Text(
                            "৳ ${item['Amount'] ?? item['amount'] ?? 0}",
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

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: GestureDetector(
          onTap: () => Navigator.pop(context),
          child: InteractiveViewer(
            panEnabled: true,
            minScale: 1,
            maxScale: 5,
            child: Container(
              width: double.infinity,
              height: double.infinity,
              color: Colors.black87,
              child: profilePicUrl.startsWith('data:image/')
                  ? Image.memory(
                      base64Decode(profilePicUrl.substring(profilePicUrl.indexOf(',') + 1)),
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) => const Center(child: Icon(Icons.broken_image, color: Colors.white, size: 48)),
                    )
                  : Image.network(
                profilePicUrl,
                fit: BoxFit.contain,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;

                  return const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) =>
                    const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.broken_image,
                        color: Colors.white,
                        size: 60,
                      ),
                      SizedBox(height: 10),
                      Text(
                        "ছবিটি লোড করা যাচ্ছে না",
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    final displayTotalProfit = myProfitShare;

    return Scaffold(
      backgroundColor: isDark
          ? const Color(0xFF121212)
          : const Color(0xFFF5F7FA),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(22, 42, 22, 34),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF101D35),
                    Color(0xFF17365D),
                    Color(0xFF244B73),
                  ],
                ),
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(30),
                  bottomRight: Radius.circular(30),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.account_circle_outlined,
                          color: Color(0xFFD8C39A), size: 19),
                      const SizedBox(width: 8),
                      const Text(
                        'আমার প্রোফাইল',
                        style: TextStyle(
                          color: Color(0xFFD8C39A),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          letterSpacing: .4,
                        ),
                      ),
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(.10),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: Colors.white24),
                        ),
                        child: Text(
                          _isAdmin ? 'অ্যাডমিন' : 'সদস্য',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),
                  GestureDetector(
                    onTap: profilePicUrl.isNotEmpty
                        ? _showFullImage
                        : _pickAndUploadProfilePic,
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          width: 112,
                          height: 112,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFD8C39A),
                              width: 2.2,
                            ),
                            color: Colors.white.withOpacity(.12),
                          ),
                          child: ClipOval(
                            child: profilePicUrl.isEmpty
                                ? const ColoredBox(
                                    color: Color(0xFFE9EDF3),
                                    child: Icon(Icons.person_rounded,
                                        size: 62, color: Color(0xFF17365D)),
                                  )
                                : (profilePicUrl.startsWith('data:image/')
                                    ? Image.memory(
                                        base64Decode(profilePicUrl.substring(
                                            profilePicUrl.indexOf(',') + 1)),
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(Icons.person_rounded,
                                                size: 62,
                                                color: Color(0xFF17365D)),
                                      )
                                    : Image.network(
                                        profilePicUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const ColoredBox(
                                          color: Color(0xFFE9EDF3),
                                          child: Icon(Icons.person_rounded,
                                              size: 62,
                                              color: Color(0xFF17365D)),
                                        ),
                                      )),
                          ),
                        ),
                        Material(
                          color: const Color(0xFFD8C39A),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _pickAndUploadProfilePic,
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: isUploading
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Color(0xFF17365D)),
                                      )
                                    : const Icon(Icons.camera_alt_rounded,
                                        size: 17, color: Color(0xFF17365D)),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _isAdmin ? 'অ্যাডমিন' : 'সাধারণ সদস্য',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 14,
                      letterSpacing: .2,
                    ),
                  ),
                  if (phone.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 13, vertical: 7),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(.08),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        phone,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextButton.icon(
                    onPressed: _pickAndUploadProfilePic,
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('প্রোফাইল ছবি পরিবর্তন'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFD8C39A),
                      textStyle: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),

            Transform.translate(
              offset: const Offset(0, -15),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: isLoadingStats
                    ? const Center(
                        child: CircularProgressIndicator(),
                      )
                    : Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF0D1F3C),
                                  Color(0xFF142F52),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(18),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(0xFF142F52)
                                      .withOpacity(.25),
                                  blurRadius: 14,
                                  offset: const Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "মোট বিনিয়োগ",
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 14,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      _showInvestment
                                          ? "৳ ${totalDeposit.toStringAsFixed(0)}"
                                          : "৳ ******",
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                                IconButton(
                                  icon: Icon(
                                    _showInvestment
                                        ? Icons.visibility
                                        : Icons.visibility_off,
                                    color: Colors.white,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _showInvestment =
                                          !_showInvestment;
                                    });
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 15),
                          Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _showHistoryDialog(
                                    "আমার লাভের হিস্ট্রি",
                                    myTransactions
                                        .where(
                                          (tx) =>
                                              tx is Map &&
                                              (tx['Type'] ??
                                                      tx['type']) ==
                                                  'আয়',
                                        )
                                        .toList(),
                                    false,
                                  ),
                                  child: _buildStatCard(
                                    "মোট লাভ",
                                    "৳ ${displayTotalProfit.toStringAsFixed(0)}",
                                    Icons.trending_up,
                                    Colors.green,
                                    isDark,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _showHistoryDialog(
                                    "আমার জমার হিস্ট্রি",
                                    myTransactions
                                        .where((tx) {
                                          if (tx is! Map) return false;

                                          final type =
                                              tx['Type'] ?? tx['type'];

                                          return type == 'জমা' ||
                                              type == 'বিলম্ব ফী';
                                        }).toList(),
                                    false,
                                  ),
                                  child: _buildStatCard(
                                    "মোট জমা",
                                    "৳ ${totalDeposit.toStringAsFixed(0)}",
                                    Icons.account_balance_wallet,
                                    Colors.teal,
                                    isDark,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () => _showHistoryDialog(
                                    "আমার বিনিয়োগ",
                                    myInvestments,
                                    true,
                                  ),
                                  child: _buildStatCard(
                                    "সক্রিয় প্রকল্প",
                                    "$activeProjects টি",
                                    Icons.layers,
                                    Colors.orange,
                                    isDark,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
              ),
            ),

            if (_isAdmin)
              _buildMenuTile(
                Icons.cloud_sync_outlined,
                "Firebase Migration Preview",
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          const MigrationPreviewScreen(),
                    ),
                  );
                },
              ),

            _buildMenuTile(
              Icons.auto_awesome,
              "উন্নত ফিচারসমূহ",
              () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        const AdvancedFeaturesScreen(),
                  ),
                );
              },
            ),

            _buildMenuTile(
              Icons.notifications_none,
              "নোটিফিকেশন সেটিংস",
              () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (c) =>
                        const AppSettingsScreen(),
                  ),
                );
              },
            ),

            _buildMenuTile(
              Icons.security,
              "সুরক্ষা ও গোপনীয়তা (পিন)",
              _showPinChangeDialog,
            ),

            SwitchListTile(
              secondary: const Icon(
                Icons.dark_mode,
                color: Colors.blueGrey,
              ),
              title: const Text(
                "ডার্ক মোড",
                style: TextStyle(
                  fontWeight: FontWeight.w500,
                ),
              ),
              value: themeNotifier.value == ThemeMode.dark,
              activeColor: const Color(0xFF00796B),
              onChanged: (val) async {
                themeNotifier.value =
                    val ? ThemeMode.dark : ThemeMode.light;

                final prefs =
                    await SharedPreferences.getInstance();

                await prefs.setBool('isDarkMode', val);
              },
            ),

            _buildMenuTile(
              Icons.info_outline,
              "অ্যাপ সম্পর্কে",
              () {
                showAboutDialog(
                  context: context,
                  applicationName: "বিনিয়োগ উদ্যোক্তা",
                  applicationVersion: "1.0.0",
                  children: [
                    const Text("সমিতির সব হিসাব এক অ্যাপে।"),
                  ],
                );
              },
            ),

            const SizedBox(height: 20),

            ListTile(
              leading: const Icon(
                Icons.logout,
                color: Colors.red,
              ),
              title: const Text(
                "লগআউট",
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
              onTap: _logout,
            ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[800] : Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 5,
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            title,
            style: const TextStyle(
              color: Colors.grey,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            child: Text(
              value,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMenuTile(
    IconData icon,
    String title,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(
        icon,
        color: Colors.blueGrey,
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 16,
        color: Colors.grey,
      ),
      onTap: onTap,
    );
  }
}
