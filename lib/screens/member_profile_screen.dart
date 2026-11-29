from pathlib import Path

path = Path("lib/screens/member_profile_screen.dart")
if not path.exists():
    raise SystemExit("ERROR: lib/screens/member_profile_screen.dart পাওয়া যায়নি। প্রজেক্টের root folder থেকে চালান।")

source = path.read_text(encoding="utf-8")

def replace_once(old, new, label):
    global source
    count = source.count(old)
    if count != 1:
        raise SystemExit(f"STOP: '{label}' অংশটি ঠিক একবার পাওয়া যায়নি (পাওয়া গেছে {count} বার)। কোনো পরিবর্তন লেখা হয়নি।")
    source = source.replace(old, new, 1)

replace_once(
"  double deposits = 0, dues = 0, income = 0, expenses = 0, memberInvestment = 0;\n",
"  double deposits = 0, dues = 0, income = 0, expenses = 0, memberInvestment = 0;\n"
"  double totalCommunityInvestment = 0, memberProfitShare = 0;\n"
"  int totalMemberCount = 0;\n",
"summary state fields"
)

replace_once(
"        ApiService.getInstallmentData().catchError((_) => null),\n      ]);",
"        ApiService.getInstallmentData().catchError((_) => null),\n"
"        ApiService.getAllMembers(),\n"
"      ]);",
"load members API"
)

replace_once(
"      final installmentRaw = results[2];\n",
"      final installmentRaw = results[2];\n"
"      final membersRaw = results[3];\n",
"members response"
)

old_contract = """      final contractRows = installmentRaw is Map && installmentRaw['contracts'] is List
          ? (installmentRaw['contracts'] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).where((c) {
              final phone = normalizePhone('${c['MemberPhone'] ?? c['memberPhone'] ?? ''}');
              final name = '${c['MemberName'] ?? c['memberName'] ?? ''}'.trim().toLowerCase();
              return (normalizePhone(memberPhone).isNotEmpty && phone == normalizePhone(memberPhone)) || (name.isNotEmpty && name == memberName.toLowerCase());
            }).toList()
          : <Map<String,dynamic>>[];
"""
new_contract = """      final allContracts = installmentRaw is Map && installmentRaw['contracts'] is List
          ? (installmentRaw['contracts'] as List).whereType<Map>().map((e) => Map<String,dynamic>.from(e)).toList()
          : <Map<String,dynamic>>[];
      final contractRows = allContracts.where((c) {
        final phone = normalizePhone('${c['MemberPhone'] ?? c['memberPhone'] ?? ''}');
        final name = '${c['MemberName'] ?? c['memberName'] ?? ''}'.trim().toLowerCase();
        return (normalizePhone(memberPhone).isNotEmpty && phone == normalizePhone(memberPhone)) || (name.isNotEmpty && name == memberName.toLowerCase());
      }).toList();
"""
replace_once(old_contract, new_contract, "all installment contracts")

anchor = """      final projectRows = inv.where((v) {
        final phone = normalizePhone('${v['MemberPhone'] ?? v['Phone'] ?? ''}');
        final name = '${v['MemberName'] ?? ''}'.trim().toLowerCase();
        return (normalizePhone(memberPhone).isNotEmpty && phone == normalizePhone(memberPhone)) || (name.isNotEmpty && name == memberName.toLowerCase());
      }).toList();
"""
addition = anchor + """
      // Same total investment/profit calculation used by InvestmentScreen.
      final allProjectInvestment = inv.fold<double>(
        0, (sum, item) => sum + _amount(item['InvestAmount']));
      final allProjectProfit = inv.fold<double>(
        0, (sum, item) => sum + _amount(item['ProfitAmount']));
      final allInstallmentInvestment = allContracts.fold<double>(
        0, (sum, contract) =>
            sum + _amount(contract['CostPrice'] ?? contract['costPrice']));
      final allInstallmentProfit = allContracts.fold<double>(
        0, (sum, contract) {
          final sale = _amount(contract['SalePrice'] ?? contract['salePrice']);
          final cost = _amount(contract['CostPrice'] ?? contract['costPrice']);
          return sum + (sale - cost).clamp(0, double.infinity);
        });
      final memberCount =
          (membersRaw is List ? membersRaw : <dynamic>[])
              .where((member) => member is Map).length;
      final sharedInvestment =
          allProjectInvestment + allInstallmentInvestment;
      final sharedProfit = allProjectProfit + allInstallmentProfit;
      final perMemberProfit =
          memberCount > 0 ? sharedProfit / memberCount : 0.0;
"""
replace_once(anchor, addition, "shared investment calculation")

replace_once(
"        memberInvestment = invested;\n        loading = false;",
"        memberInvestment = invested;\n"
"        totalCommunityInvestment = sharedInvestment;\n"
"        memberProfitShare = perMemberProfit;\n"
"        totalMemberCount = memberCount;\n"
"        loading = false;",
"save shared summary"
)

replace_once(
"          _stat('মোট বিনিয়োগ', memberInvestment, const Color(0xFF6841C6), Icons.account_balance_wallet_rounded),",
"          _stat('মোট বিনিয়োগ', totalCommunityInvestment, const Color(0xFF6841C6), Icons.account_balance_wallet_rounded),\n"
"          _stat('সদস্যপ্রতি বিনিয়োগ-লাভ', memberProfitShare, Colors.teal, Icons.pie_chart_rounded),",
"investment summary card"
)

replace_once(
"        ]),\n        const SizedBox(height: 16), _sectionTitle('সদস্যের তথ্য'),",
"        ]),\n"
"        if (totalMemberCount > 0)\n"
"          Padding(\n"
"            padding: const EdgeInsets.only(top: 6),\n"
"            child: Text(\n"
"              'সমিতির মোট বিনিয়োগ-লাভ $totalMemberCount জন সদস্যের মধ্যে সমানভাবে ভাগ করা হয়েছে।',\n"
"              style: const TextStyle(fontSize: 11, color: Colors.black54),\n"
"            ),\n"
"          ),\n"
"        const SizedBox(height: 16), _sectionTitle('সদস্যের তথ্য'),",
"member count note"
)

replace_once(
"const Text('লাভ / আয়: সদস্যের নামে রেকর্ড করা পরিশোধিত “আয়” লেনদেনের যোগফল। বিনিয়োগে শুধু সদস্যের সাথে যুক্ত প্রকল্প ও কিস্তির চুক্তি দেখানো হয়।'",
"const Text('সদস্যের ব্যক্তিগত বিনিয়োগের তালিকা নিচে দেখানো হয়েছে। সমিতির মোট বিনিয়োগ ও সদস্যপ্রতি লাভ উপরের সারাংশে দেখানো হয়েছে.'",
"summary explanation"
)

path.write_text(source, encoding="utf-8")
print("সফল: শুধু lib/screens/member_profile_screen.dart আপডেট হয়েছে।")
