
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_service.dart';

class AddTransactionScreen extends StatefulWidget {
  final String type;

  const AddTransactionScreen({
    super.key,
    required this.type,
  });

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _dateController = TextEditingController();

  bool _isLoading = false;
  String _status = "Paid";

  String userName = "";
  String userRole = "";

  String? _selectedMember;
  String? _selectedPaymentMethod;
  String? _selectedSector;

  List<dynamic> members = [];
  bool _isFetchingMembers = true;

  bool get _isAdmin {
    final role = userRole.trim().toLowerCase();
    return role == 'admin' || role == 'administrator';
  }

  final List<String> paymentMethods = [
    "HAND CASH",
    "BANK ACCOUNT",
    "MFS ACCOUNT",
  ];

  final List<String> sectors = [
    "কৃষি",
    "রিয়েল এস্টেট",
    "প্রযুক্তি",
    "শিক্ষা",
    "স্বাস্থ্যসেবা",
    "ব্যবসা",
  ];

  @override
  void initState() {
    super.initState();

    _dateController.text =
        DateFormat('yyyy-MM-dd').format(DateTime.now());

    _loadUserData();
  }

  Future<void> _loadUserData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      userName = prefs.getString('userName') ?? "Unknown";
      userRole = prefs.getString('userRole') ?? "Member";

      if (_isAdmin && widget.type != "আয়") {
        final res = await ApiService.getAllMembers();

        if (!mounted) return;

        if (res is List) {
          final loadedMembers = res.where((member) {
            if (member is! Map) return false;

            final name = member['Name'] ??
                member['name'] ??
                member['MemberName'] ??
                member['memberName'];

            return name != null &&
                name.toString().trim().isNotEmpty;
          }).toList();

          setState(() {
            members = loadedMembers;
            _isFetchingMembers = false;
          });
        } else {
          setState(() {
            _isFetchingMembers = false;
          });

          _showMessage(
            res is Map
                ? res['message']?.toString() ?? "সদস্য তালিকা পাওয়া যায়নি।"
                : "সদস্য তালিকা পাওয়া যায়নি।",
            isError: true,
          );
        }
      } else {
        if (!mounted) return;

        setState(() {
          _selectedMember =
              widget.type == "আয়" ? null : userName;
          _isFetchingMembers = false;
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isFetchingMembers = false;
      });

      _showMessage(
        "সদস্যের তথ্য লোড করা যায়নি: $e",
        isError: true,
      );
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

  String _getMemberName(dynamic member) {
    if (member is! Map) return '';

    return (member['Name'] ??
            member['name'] ??
            member['MemberName'] ??
            member['memberName'] ??
            '')
        .toString()
        .trim();
  }

  Future<void> _pickDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.tryParse(_dateController.text) ??
          DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );

    if (pickedDate != null && mounted) {
      setState(() {
        _dateController.text =
            DateFormat('yyyy-MM-dd').format(pickedDate);
      });
    }
  }

  Future<void> _submit() async {
    if (_isLoading) return;

    final amount = _amountController.text.trim();

    if (amount.isEmpty || double.tryParse(amount) == null ||
        double.parse(amount) <= 0) {
      _showMessage(
        "সঠিক টাকার পরিমাণ লিখুন।",
        isError: true,
      );
      return;
    }

    if (_selectedMember == null ||
        _selectedMember!.trim().isEmpty) {
      _showMessage(
        widget.type == "আয়"
            ? "বিনিয়োগ খাত নির্বাচন করুন।"
            : "সদস্য নির্বাচন করুন।",
        isError: true,
      );
      return;
    }

    if (widget.type == "জমা") {
      setState(() => _isLoading = true);

      try {
        final txRes = await ApiService.getTransactions();

        if (!mounted) return;

        if (txRes is Map && txRes['status'] == 'error') {
          setState(() => _isLoading = false);
          _showMessage(
            txRes['message']?.toString() ??
                "লেনদেনের তথ্য যাচাই করা যায়নি।",
            isError: true,
          );
          return;
        }

        if (txRes is List) {
          final selectedDate = _dateController.text;
          final selectedMonth = selectedDate.substring(0, 7);

          final hasDeposited = txRes.any((tx) {
            if (tx is! Map) return false;

            final txMember = (tx['MemberName'] ??
                    tx['memberName'] ??
                    tx['member_name'] ??
                    '')
                .toString()
                .trim()
                .toLowerCase();

            final txType = (tx['Type'] ?? tx['type'] ?? '')
                .toString()
                .trim();

            final txDate = (tx['Date'] ?? tx['date'] ?? '')
                .toString()
                .trim();

            final txStatus = (tx['Status'] ??
                    tx['status'] ??
                    'Paid')
                .toString()
                .trim()
                .toLowerCase();

            final normalizedType = txType.toLowerCase();
            final normalizedDate = txDate.length >= 7
                ? txDate.substring(0, 7)
                : txDate;

            return txMember ==
                    _selectedMember!.trim().toLowerCase() &&
                normalizedType == 'জমা' &&
                (txStatus == 'paid' || txStatus == 'পরিশোধিত') &&
                normalizedDate == selectedMonth;
          });

          if (hasDeposited) {
            setState(() => _isLoading = false);

            _showMessage(
              "$_selectedMember এই মাসে ইতিমধ্যে জমা দিয়েছেন!",
              isError: true,
            );
            return;
          }
        }
      } catch (e) {
        if (!mounted) return;

        setState(() => _isLoading = false);

        _showMessage(
          "জমার তথ্য যাচাই করা যায়নি: $e",
          isError: true,
        );
        return;
      }
    }

    if (!mounted) return;

    setState(() => _isLoading = true);

    try {
      final response = await ApiService.addTransaction(
        type: widget.type,
        amount: amount,
        note: _noteController.text.trim(),
        memberName: _selectedMember!,
        status: _status,
        date: _dateController.text,
        paymentMethod: _selectedPaymentMethod ?? "HAND CASH",
      );

      if (!mounted) return;

      setState(() => _isLoading = false);

      final status = response['status']?.toString();
      final message = response['message']?.toString() ?? '';

      if (status == "success" ||
          message == "Success" ||
          message == "Saved" ||
          message.contains("302")) {
        Navigator.pop(context, true);

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("সফলভাবে সেভ হয়েছে!"),
            backgroundColor: Colors.green,
          ),
        );
      } else {
        _showMessage(
          message.isNotEmpty ? message : "লেনদেন সেভ করা যায়নি।",
          isError: true,
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      _showMessage(
        "লেনদেন সেভ করা যায়নি: $e",
        isError: true,
      );
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    _dateController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("${widget.type} করুন"),
        backgroundColor: const Color(0xFF00796B),
        foregroundColor: Colors.white,
      ),
      body: _isFetchingMembers
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  if (_isAdmin && widget.type != "আয়") ...[
                    DropdownButtonFormField<String>(
                      value: members.any(
                        (m) => _getMemberName(m) == _selectedMember,
                      )
                          ? _selectedMember
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: "সদস্য নির্বাচন করুন",
                        prefixIcon: const Icon(Icons.people),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      items: members.map((member) {
                        final name = _getMemberName(member);

                        return DropdownMenuItem<String>(
                          value: name,
                          child: Text(
                            name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedMember = value;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                  ],

                  if (widget.type == "আয়") ...[
                    DropdownButtonFormField<String>(
                      value: _selectedSector,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText:
                            "বিনিয়োগ খাত (সেক্টর) নির্বাচন করুন",
                        prefixIcon: const Icon(Icons.category),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      items: sectors.map((sector) {
                        return DropdownMenuItem<String>(
                          value: sector,
                          child: Text(sector),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedSector = value;
                          _selectedMember = value;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                  ],

                  TextField(
                    controller: _amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: "টাকার পরিমাণ (৳)",
                      prefixIcon: const Icon(Icons.money),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  if (widget.type == "জমা") ...[
                    DropdownButtonFormField<String>(
                      value: _selectedPaymentMethod,
                      decoration: InputDecoration(
                        labelText:
                            "পেমেন্ট মেথড (Payment Method)",
                        prefixIcon: const Icon(Icons.payment),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                      items: paymentMethods.map((method) {
                        return DropdownMenuItem<String>(
                          value: method,
                          child: Text(method),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedPaymentMethod = value;
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                  ],

                  TextField(
                    controller: _dateController,
                    readOnly: true,
                    onTap: _pickDate,
                    decoration: InputDecoration(
                      labelText: "তারিখ",
                      prefixIcon:
                          const Icon(Icons.calendar_today),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  TextField(
                    controller: _noteController,
                    maxLines: 2,
                    decoration: InputDecoration(
                      labelText: "বিবরণ / নোট (ঐচ্ছিক)",
                      prefixIcon: const Icon(Icons.note),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            const Color(0xFF00796B),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isLoading ? null : _submit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 24,
                              width: 24,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "সেভ করুন",
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
