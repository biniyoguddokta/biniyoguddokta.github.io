import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/api_service.dart';

class CommitteeScreen extends StatefulWidget {
  final String userRole;
  const CommitteeScreen({super.key, required this.userRole});

  @override
  State<CommitteeScreen> createState() => _CommitteeScreenState();
}

class _CommitteeScreenState extends State<CommitteeScreen> {
  static const _navy = Color(0xFF142F52);
  static const _gold = Color(0xFFD6B15E);

  /// সাধারণ সদস্য হিসেবে গণ্য — কমিটি পেজে দেখাবে না
  static const _ordinary = <String>{
    '',
    'সদস্য',
    'সাধারণ সদস্য',
    'সাধারণ',
    'member',
    'general member',
    'নাই',
    'নেই',
    '-',
    '—',
    'none',
    'null',
  };

  /// পদ অনুযায়ী ডিফল্ট ক্রম (যদি ম্যানুয়াল order না থাকে)
  static const Map<String, int> _designationPriority = {
    'সভাপতি': 1,
    'সহ-সভাপতি': 2,
    'সাধারণ সম্পাদক': 3,
    'সহ-সাধারণ সম্পাদক': 4,
    'সাংগঠনিক সম্পাদক': 5,
    'কোষাধ্যক্ষ': 6,
    'সহ-কোষাধ্যক্ষ': 7,
    'প্রচার সম্পাদক': 8,
    'দপ্তর সম্পাদক': 9,
    'অর্থ সম্পাদক': 10,
    'ক্রীড়া সম্পাদক': 11,
    'সাংস্কৃতিক সম্পাদক': 12,
    'উপদেষ্টা': 13,
    'পরিচালক': 14,
    'কার্যকরী সদস্য': 15,
  };

  static const List<String> _designationOptions = <String>[
    'সভাপতি',
    'সহ-সভাপতি',
    'সাধারণ সম্পাদক',
    'সহ-সাধারণ সম্পাদক',
    'সাংগঠনিক সম্পাদক',
    'কোষাধ্যক্ষ',
    'সহ-কোষাধ্যক্ষ',
    'প্রচার সম্পাদক',
    'দপ্তর সম্পাদক',
    'অর্থ সম্পাদক',
    'ক্রীড়া সম্পাদক',
    'সাংস্কৃতিক সম্পাদক',
    'উপদেষ্টা',
    'পরিচালক',
    'কার্যকরী সদস্য',
  ];
  static const String _otherOptionKey = 'অন্যান্য (নিজে লিখুন)';

  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _allMembers = [];

  bool get _isAdmin {
    final r = widget.userRole.trim().toLowerCase();
    return r == 'admin' || r == 'administrator';
  }

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final raw = await ApiService.getAllMembers();
      final list = <Map<String, dynamic>>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            list.add(Map<String, dynamic>.from(item));
          }
        }
      }

      // "মোঃ সোয়ান ইসলাম" নামটি বাদ দেওয়া হচ্ছে
      list.removeWhere((m) {
        final n = _name(m).trim();
        return n.contains('সোয়ান ইসলাম') || n.contains('মোঃ সোয়ান ইসলাম');
      });

      // নাম অনুযায়ী সাজানো (ক্রম থাকলে পরে _committee-তে আবার সাজানো হবে)
      list.sort((a, b) => _name(a).compareTo(_name(b)));
      if (!mounted) return;
      setState(() {
        _allMembers = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _text(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  String _designation(Map<String, dynamic> data) {
    const keys = [
      'designation',
      'Designation',
      'committeePosition',
      'CommitteePosition',
      'committeeDesignation',
      'CommitteeDesignation',
      'position',
      'Position',
      'পদবি',
      'কমিটির পদ',
      'দায়িত্ব',
    ];
    var ordinaryValue = '';
    for (final key in keys) {
      final value = data[key]?.toString().trim() ?? '';
      if (value.isEmpty) continue;
      if (!_ordinary.contains(value.toLowerCase())) return value;
      ordinaryValue = value;
    }
    return ordinaryValue;
  }

  bool _hasPosition(Map<String, dynamic> data) {
    final value = _designation(data).trim().toLowerCase();
    return value.isNotEmpty && !_ordinary.contains(value);
  }

  String _name(Map<String, dynamic> data) => _text(data, [
        'name',
        'Name',
        'memberName',
        'MemberName',
        'সদস্যের নাম',
      ]);

  String _phone(Map<String, dynamic> data) => _text(data, [
        'phone',
        'Phone',
        'mobile',
        'Mobile',
        'মোবাইল',
      ]);

  /// প্রোফাইলের ছবি — Firestore-এ base64 (`profilePic`) বা URL যেকোনোটি হতে পারে
  String _photo(Map<String, dynamic> data) => _text(data, [
        'profilePic',
        'ProfilePicUrl',
        'profilePicUrl',
        'ProfilePic',
        'photoUrl',
        'photoURL',
        'photo',
        'Photo',
        'image',
        'Image',
        'profileImage',
        'avatar',
        'ছবি',
        'প্রোফাইল ছবি',
      ]);

  int _order(Map<String, dynamic> data) {
    final raw = _text(data, [
      'order',
      'Order',
      'serial',
      'Serial',
      'ক্রম',
      'নং',
    ]);
    return int.tryParse(raw) ?? 0;
  }

  String _memberKey(Map<String, dynamic> data) {
    final phone = _phone(data);
    if (phone.isNotEmpty) return 'p_$phone';
    final id = (data['id'] ??
            data['ID'] ??
            data['MemberID'] ??
            data['memberId'] ??
            '')
        .toString();
    if (id.isNotEmpty) return 'i_$id';
    return 'n_${_name(data)}';
  }

  List<Map<String, dynamic>> get _committee {
    final list = _allMembers.where(_hasPosition).toList();
    list.sort((a, b) {
      final oa = _order(a);
      final ob = _order(b);
      if (oa > 0 && ob > 0 && oa != ob) return oa.compareTo(ob);
      if (oa > 0 && ob == 0) return -1;
      if (oa == 0 && ob > 0) return 1;
      final pa = _designationPriority[_designation(a)] ?? 99;
      final pb = _designationPriority[_designation(b)] ?? 99;
      if (pa != pb) return pa.compareTo(pb);
      return _name(a).compareTo(_name(b));
    });
    return list;
  }

  Future<String?> _pickRole() async {
    final controller = TextEditingController();

    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: const Text('পদবি লিখুন বা তালিকা থেকে বাছাই করুন'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      autofocus: true,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'পদবি / দায়িত্ব',
                        hintText: 'যেমন: সভাপতি, কোষাধ্যক্ষ, প্রচার সম্পাদক',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'দ্রুত বাছাইয়ের জন্য (ঐচ্ছিক):',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _designationOptions.map((option) {
                        final selected = controller.text.trim() == option;
                        return ChoiceChip(
                          label: Text(option),
                          selected: selected,
                          selectedColor: _navy.withValues(alpha: 0.15),
                          labelStyle: TextStyle(
                            color: selected ? _navy : Colors.black87,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w400,
                          ),
                          side: BorderSide(
                            color: selected ? _navy : Colors.grey.shade400,
                          ),
                          onSelected: (_) {
                            setDialogState(() {
                              controller.text = option;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: controller.text.trim().isEmpty
                    ? null
                    : () => Navigator.pop(
                          dialogContext,
                          controller.text.trim(),
                        ),
                child: const Text('পরবর্তী'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    return value;
  }

  /// অ্যাডমিন: পদ বাছাই → সব সদস্যের তালিকা থেকে মাল্টি-সিলেক্ট
  Future<void> _assignByRole() async {
    if (!_isAdmin) return;
    final role = await _pickRole();
    if (role == null || !mounted) return;

    if (_allMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('কোনো সদস্য পাওয়া যায়নি। রিফ্রেশ করে আবার চেষ্টা করুন।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final selected = <String>{};
    for (final m in _allMembers) {
      if (_designation(m) == role) {
        selected.add(_memberKey(m));
      }
    }

    String query = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final filtered = _allMembers.where((m) {
            if (query.isEmpty) return true;
            final q = query.toLowerCase();
            return _name(m).toLowerCase().contains(q) ||
                _phone(m).toLowerCase().contains(q) ||
                _designation(m).toLowerCase().contains(q);
          }).toList();

          return AlertDialog(
            title: Text('"$role" পদের জন্য সদস্য নির্বাচন করুন'),
            content: SizedBox(
              width: double.maxFinite,
              height: 420,
              child: Column(
                children: [
                  Text(
                    'মোট ${_allMembers.length} জন সদস্য — যতজনকে এই পদ দিতে চান সিলেক্ট করুন',
                    style: TextStyle(fontSize: 12.5, color: Colors.grey[700]),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'নাম বা ফোন দিয়ে খুঁজুন',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (v) => setDialogState(() => query = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'নির্বাচিত: ${selected.length} জন',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _navy,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('কোনো সদস্য মেলেনি'))
                        : ListView.builder(
                            itemCount: filtered.length,
                            itemBuilder: (_, index) {
                              final data = filtered[index];
                              final key = _memberKey(data);
                              final name = _name(data);
                              final phone = _phone(data);
                              final photo = _photo(data);
                              final currentRole = _designation(data);
                              return CheckboxListTile(
                                value: selected.contains(key),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                secondary: _buildAvatar(
                                  photo: photo,
                                  name: name,
                                  bgColor: _navy,
                                  radius: 18,
                                ),
                                title: Text(
                                  name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
                                ),
                                subtitle: Text(
                                  [
                                    if (phone.isNotEmpty) phone,
                                    if (currentRole.isNotEmpty &&
                                        currentRole != role)
                                      'বর্তমান: $currentRole',
                                  ].join(' · '),
                                  style: const TextStyle(fontSize: 12),
                                ),
                                onChanged: (checked) {
                                  setDialogState(() {
                                    if (checked == true) {
                                      selected.add(key);
                                    } else {
                                      selected.remove(key);
                                    }
                                  });
                                },
                              );
                            },
                          ),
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
                onPressed: selected.isEmpty
                    ? null
                    : () => Navigator.pop(dialogContext, true),
                child: const Text('নির্ধারণ করুন'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      var ok = 0;
      var fail = 0;
      for (final m in _allMembers) {
        final key = _memberKey(m);
        if (!selected.contains(key)) continue;
        final phone = _phone(m);
        if (phone.isEmpty) {
          fail++;
          continue;
        }
        try {
          final result = await ApiService.updateDesignation(
            phone: phone,
            designation: role,
          );
          final status = (result['status'] ?? '').toString().toLowerCase();
          if (status == 'success') {
            ok++;
            m['designation'] = role;
            m['Designation'] = role;
            m['position'] = role;
            m['Position'] = role;
          } else {
            fail++;
          }
        } catch (_) {
          fail++;
        }
      }
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            fail == 0
                ? '$ok জন সদস্যকে "$role" পদে নির্ধারণ করা হয়েছে।'
                : '$ok জন সফল, $fail জন ব্যর্থ।',
          ),
          backgroundColor: fail == 0 ? null : Colors.orange,
        ),
      );
      await _loadMembers();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('পদবি আপডেট হয়নি: $error'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// কমিটির ক্রম (১, ২, ৩...) সেভ করা
  Future<void> _saveOrder(List<Map<String, dynamic>> ordered) async {
    for (var i = 0; i < ordered.length; i++) {
      final m = ordered[i];
      final serial = i + 1;
      m['order'] = serial;
      m['Order'] = serial;
      m['serial'] = serial;
      m['Serial'] = serial;
      final phone = _phone(m);
      if (phone.isNotEmpty) {
        try {
          await ApiService.updateOrder(phone: phone, order: serial);
        } catch (_) {}
      }
    }
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _moveCommitteeMember(int index, int delta) async {
    final list = List<Map<String, dynamic>>.from(_committee);
    final target = index + delta;
    if (target < 0 || target >= list.length) return;
    final item = list.removeAt(index);
    list.insert(target, item);
    await _saveOrder(list);
  }

  Future<void> _manageOrderDialog() async {
    if (!_isAdmin) return;
    final temp = List<Map<String, dynamic>>.from(_committee);
    if (temp.isEmpty) return;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: const Text('সদস্যদের ক্রম নির্ধারণ করুন'),
            content: SizedBox(
              width: double.maxFinite,
              height: 380,
              child: Column(
                children: [
                  const Text(
                    'উপরে-নিচে সাজিয়ে ১ নম্বর, ২ নম্বর... নির্ধারণ করুন',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: temp.length,
                      onReorder: (oldIndex, newIndex) {
                        setDialogState(() {
                          if (newIndex > oldIndex) newIndex -= 1;
                          final item = temp.removeAt(oldIndex);
                          temp.insert(newIndex, item);
                        });
                      },
                      itemBuilder: (_, i) {
                        final m = temp[i];
                        return ListTile(
                          key: ValueKey(_memberKey(m)),
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: _navy,
                            child: Text(
                              '${i + 1}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(_name(m)),
                          subtitle: Text(_designation(m)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.keyboard_arrow_up,
                                  size: 20,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: i == 0
                                    ? null
                                    : () {
                                        setDialogState(() {
                                          final item = temp.removeAt(i);
                                          temp.insert(i - 1, item);
                                        });
                                      },
                              ),
                              IconButton(
                                icon: const Icon(
                                  Icons.keyboard_arrow_down,
                                  size: 20,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: i == temp.length - 1
                                    ? null
                                    : () {
                                        setDialogState(() {
                                          final item = temp.removeAt(i);
                                          temp.insert(i + 1, item);
                                        });
                                      },
                              ),
                              ReorderableDragStartListener(
                                index: i,
                                child: const Padding(
                                  padding: EdgeInsets.all(6),
                                  child: Icon(Icons.drag_handle),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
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
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('সেভ করুন'),
              ),
            ],
          );
        },
      ),
    );

    if (saved == true) {
      await _saveOrder(temp);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ক্রম সফলভাবে সেভ হয়েছে।')),
      );
    }
  }

  Future<void> _editDesignation(Map<String, dynamic> member) async {
    if (!_isAdmin) return;
    final current = _designation(member);
    final controller = TextEditingController(
      text: _designationOptions.contains(current) ? '' : current,
    );
    String selectedOption =
        _designationOptions.contains(current) ? current : _otherOptionKey;

    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          return AlertDialog(
            title: Text(
              _name(member).isEmpty
                  ? 'পদবি নির্ধারণ'
                  : '${_name(member)} — পদবি',
            ),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ..._designationOptions.map((option) {
                      return RadioListTile<String>(
                        dense: true,
                        title: Text(option),
                        value: option,
                        groupValue: selectedOption,
                        onChanged: (v) {
                          if (v == null) return;
                          setDialogState(() {
                            selectedOption = v;
                            controller.clear();
                          });
                        },
                      );
                    }),
                    RadioListTile<String>(
                      dense: true,
                      title: const Text('অন্যান্য (নিজে লিখুন)'),
                      value: _otherOptionKey,
                      groupValue: selectedOption,
                      onChanged: (v) {
                        if (v == null) return;
                        setDialogState(() => selectedOption = v);
                      },
                    ),
                    if (selectedOption == _otherOptionKey)
                      TextField(
                        controller: controller,
                        decoration: const InputDecoration(
                          labelText: 'পদবি লিখুন',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, ''),
                      child: const Text(
                        'পদবি মুছুন (সাধারণ সদস্য)',
                        style: TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('বাতিল'),
              ),
              FilledButton(
                onPressed: () {
                  final result = selectedOption == _otherOptionKey
                      ? controller.text.trim()
                      : selectedOption;
                  Navigator.pop(dialogContext, result);
                },
                child: const Text('সেভ'),
              ),
            ],
          );
        },
      ),
    );
    controller.dispose();
    if (value == null || !mounted) return;

    final phone = _phone(member);
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('সদস্যের ফোন নম্বর নেই — আপডেট করা যায়নি।'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      await ApiService.updateDesignation(
        phone: phone,
        designation: value.trim(),
      );
      if (!mounted) return;
      await _loadMembers();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value.trim().isEmpty
                ? 'পদবি মুছে সাধারণ সদস্য করা হয়েছে।'
                : 'পদবি আপডেট হয়েছে: ${value.trim()}',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('পদবি আপডেট হয়নি: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildAvatar({
    required String photo,
    required String name,
    required Color bgColor,
    double radius = 22,
  }) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: bgColor,
      child: ClipOval(
        child: _buildMemberPhoto(
          photo: photo,
          name: name,
          size: radius * 2,
          fallbackBg: bgColor,
        ),
      ),
    );
  }

  void _openProfile(Map<String, dynamic> member) {
    final committee = _committee;
    int? serial;
    for (var i = 0; i < committee.length; i++) {
      if (_memberKey(committee[i]) == _memberKey(member)) {
        serial = i + 1;
        break;
      }
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CommitteeMemberProfileScreen(
          member: Map<String, dynamic>.from(member),
          designation: _designation(member),
          serial: serial,
        ),
      ),
    );
  }

  Widget _memberTile(
    Map<String, dynamic> data, {
    required bool committeeMember,
    int? serial,
    int? committeeIndex,
  }) {
    final name = _name(data);
    final designation = _designation(data);
    final phone = _phone(data);
    final photo = _photo(data);
    final totalCommittee = _committee.length;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: committeeMember
              ? _gold.withValues(alpha: 0.45)
              : Colors.grey.shade200,
        ),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            _buildAvatar(
              photo: photo,
              name: name,
              bgColor: committeeMember ? _navy : Colors.grey.shade400,
            ),
            if (committeeMember && serial != null)
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  padding: const EdgeInsets.all(3.5),
                  decoration: BoxDecoration(
                    color: _gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    '$serial',
                    style: const TextStyle(
                      color: _navy,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
          ],
        ),
        title: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => _openProfile(data),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: _navy,
                decoration: TextDecoration.underline,
                decorationStyle: TextDecorationStyle.dotted,
              ),
            ),
          ),
        ),
        subtitle: Text(
          committeeMember
              ? designation
              : (phone.isNotEmpty ? phone : 'পদ নির্ধারণ হয়নি'),
          style: TextStyle(
            color: committeeMember
                ? const Color(0xFF9A741E)
                : Colors.grey[600],
            fontWeight: committeeMember ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
        trailing: _isAdmin
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (committeeMember && committeeIndex != null) ...[
                    IconButton(
                      tooltip: 'উপরে নিন',
                      visualDensity: VisualDensity.compact,
                      iconSize: 20,
                      onPressed: committeeIndex == 0
                          ? null
                          : () => _moveCommitteeMember(committeeIndex, -1),
                      icon: const Icon(Icons.keyboard_arrow_up),
                    ),
                    IconButton(
                      tooltip: 'নিচে নিন',
                      visualDensity: VisualDensity.compact,
                      iconSize: 20,
                      onPressed: committeeIndex == totalCommittee - 1
                          ? null
                          : () => _moveCommitteeMember(committeeIndex, 1),
                      icon: const Icon(Icons.keyboard_arrow_down),
                    ),
                  ],
                  IconButton(
                    tooltip: committeeMember ? 'পদবি পরিবর্তন' : 'কমিটির পদ দিন',
                    onPressed: () => _editDesignation(data),
                    icon: Icon(
                      committeeMember
                          ? Icons.edit_rounded
                          : Icons.add_circle_outline,
                      color: _navy,
                    ),
                  ),
                ],
              )
            : null,
      ),
    );
  }

  Widget _sectionLabel(String title, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(2, 18, 2, 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF0F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '$count জন',
                style: const TextStyle(
                  color: _navy,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final committee = _committee;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF101820) : const Color(0xFFF3F5F8),
      appBar: AppBar(
        title: const Text('কমিটি ও দায়িত্ব'),
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: 'রিফ্রেশ',
            onPressed: _loading ? null : _loadMembers,
            icon: const Icon(Icons.refresh),
          ),
          if (_isAdmin)
            IconButton(
              tooltip: 'পদবি দিয়ে সদস্য নির্বাচন',
              onPressed: _loading ? null : _assignByRole,
              icon: const Icon(Icons.assignment_ind_outlined),
            ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'সদস্যদের তথ্য লোড করা যায়নি।\n$_error',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _loadMembers,
                          child: const Text('আবার চেষ্টা'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMembers,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
                    children: [
                      if (_isAdmin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _assignByRole,
                              icon: const Icon(Icons.assignment_ind_outlined),
                              label: const Text(
                                'পদবি লিখে সদস্য নির্বাচন করুন',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _navy,
                                foregroundColor: Colors.white,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                                elevation: 2,
                              ),
                            ),
                          ),
                        ),
                      if (_isAdmin && committee.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: _manageOrderDialog,
                              icon: const Icon(Icons.format_list_numbered),
                              label: const Text(
                                'সদস্যদের ক্রম নির্ধারণ করুন (১, ২, ৩...)',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _navy,
                                side: const BorderSide(color: _navy),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 12),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                            ),
                          ),
                        ),
                      if (_allMembers.isEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 16),
                          padding: const EdgeInsets.all(17),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1B2936)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: const Text(
                            'কোনো সদস্য পাওয়া যায়নি। সদস্য তালিকা খালি বা লোড হয়নি।',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      if (committee.isEmpty && _allMembers.isNotEmpty)
                        Container(
                          margin: const EdgeInsets.only(top: 8),
                          padding: const EdgeInsets.all(17),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF1B2936)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(15),
                          ),
                          child: Text(
                            _isAdmin
                                ? 'এখনো কমিটির কোনো পদ নির্ধারণ করা হয়নি। উপরের বাটনে চাপ দিয়ে পদবি লিখুন এবং সদস্য সিলেক্ট করুন।'
                                : 'এখনো কোনো সদস্যকে কমিটির পদ দেওয়া হয়নি।',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.black54,
                              height: 1.5,
                            ),
                          ),
                        ),
                      if (committee.isNotEmpty) ...[
                        _sectionLabel(
                          'কমিটির দায়িত্বপ্রাপ্ত সদস্য',
                          committee.length,
                        ),
                        ...List.generate(committee.length, (index) {
                          final m = committee[index];
                          return _memberTile(
                            m,
                            committeeMember: true,
                            serial: index + 1,
                            committeeIndex: index,
                          );
                        }),
                      ],
                    ],
                  ),
                ),
    );
  }
}

/// প্রোফাইল ছবি রেন্ডারার — base64 ও URL দুটোই সাপোর্ট করে
Widget _buildMemberPhoto({
  required String photo,
  required String name,
  required double size,
  required Color fallbackBg,
}) {
  final trimmed = photo.trim();
  final initial = name.isEmpty ? '?' : name.characters.first;

  Widget fallback() => Container(
        width: size,
        height: size,
        color: fallbackBg,
        alignment: Alignment.center,
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.38,
          ),
        ),
      );

  if (trimmed.isEmpty) return fallback();

  final lower = trimmed.toLowerCase();

  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    return Image.network(
      trimmed,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(),
    );
  }

  var raw = trimmed;
  if (lower.startsWith('data:')) {
    final comma = raw.indexOf(',');
    if (comma != -1) raw = raw.substring(comma + 1);
  }

  try {
    final bytes = base64Decode(raw);
    if (bytes.isEmpty) return fallback();
    return Image.memory(
      bytes,
      width: size,
      height: size,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => fallback(),
    );
  } catch (_) {
    return fallback();
  }
}

/// সদস্যের প্রোফাইল পেজ
class CommitteeMemberProfileScreen extends StatelessWidget {
  final Map<String, dynamic> member;
  final String designation;
  final int? serial;

  const CommitteeMemberProfileScreen({
    super.key,
    required this.member,
    required this.designation,
    this.serial,
  });

  String _text(List<String> keys) {
    for (final key in keys) {
      final value = member[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final name = _text(['name', 'Name', 'memberName', 'সদস্যের নাম']);
    final phone = _text(['phone', 'Phone', 'mobile', 'Mobile', 'মোবাইল']);
    final photo = _text([
      'profilePic',
      'ProfilePicUrl',
      'profilePicUrl',
      'ProfilePic',
      'photoUrl',
      'photoURL',
      'photo',
      'Photo',
      'image',
      'Image',
      'profileImage',
      'avatar',
      'ছবি',
      'প্রোফাইল ছবি',
    ]);

    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F8),
      appBar: AppBar(
        title: const Text('সদস্যের প্রোফাইল'),
        backgroundColor: const Color(0xFF142F52),
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Column(
            children: [
              CircleAvatar(
                radius: 55,
                backgroundColor: const Color(0xFF142F52),
                child: ClipOval(
                  child: _buildMemberPhoto(
                    photo: photo,
                    name: name,
                    size: 110,
                    fallbackBg: const Color(0xFF142F52),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                name.isEmpty ? 'নাম পাওয়া যায়নি' : name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF142F52),
                ),
              ),
              if (designation.isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD6B15E).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    designation,
                    style: const TextStyle(
                      color: Color(0xFF9A741E),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.grey.shade200),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    children: [
                      if (phone.isNotEmpty)
                        ListTile(
                          leading: const Icon(
                            Icons.phone,
                            color: Color(0xFF142F52),
                          ),
                          title: const Text('মোবাইল নম্বর'),
                          subtitle: Text(phone),
                        ),
                      if (serial != null)
                        ListTile(
                          leading: const Icon(
                            Icons.format_list_numbered,
                            color: Color(0xFF142F52),
                          ),
                          title: const Text('কমিটিতে ক্রম'),
                          subtitle: Text('$serial নম্বর'),
                        ),
                      ListTile(
                        leading: const Icon(
                          Icons.badge_outlined,
                          color: Color(0xFF142F52),
                        ),
                        title: const Text('পদবি'),
                        subtitle: Text(
                          designation.isEmpty ? 'সাধারণ সদস্য' : designation,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}