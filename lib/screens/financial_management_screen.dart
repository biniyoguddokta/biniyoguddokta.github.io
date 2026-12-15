import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_service.dart';

class FinancialManagementScreen extends StatefulWidget {
  const FinancialManagementScreen({super.key});
  @override
  State<FinancialManagementScreen> createState() => _FinancialManagementScreenState();
}
class _FinancialManagementScreenState extends State<FinancialManagementScreen> {
  bool loading = true; bool isAdmin = false; String? error; List<Map<String,dynamic>> tx = [], investments = [];
  double deposits = 0, dues = 0, income = 0, expense = 0, invested = 0, expectedProfit = 0;
  double _n(dynamic v) => double.tryParse((v ?? '0').toString().replaceAll(',', '')) ?? 0;
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { setState(() {loading=true; error=null;}); try { final prefs=await SharedPreferences.getInstance(); final r=await Future.wait([ApiService.getTransactions(),ApiService.getInvestments()]); if(r[0] is Map && r[0]['error']!=null) throw Exception(r[0]['error']); final a=r[0] is List ? r[0] as List : []; final b=r[1] is List ? r[1] as List : []; double d=0,u=0,i=0,e=0,iv=0,p=0; for(final x in a){if(x is! Map) continue; final amount=_n(x['Amount']); final type=(x['Type']??'').toString(); final status=(x['Status']??'Paid').toString(); if(status=='Paid'){if(type=='জমা')d+=amount; if(type=='আয়'||type=='আয়')i+=amount; if(type=='খরচ'||type=='ব্যয়'||type=='ব্যয়')e+=amount;} if((type=='বকেয়া'||type=='বকেয়া')&&status!='Paid')u+=amount;} for(final x in b){if(x is! Map)continue; final st=(x['Status']??'').toString().trim(); if(st=='সক্রিয়'||st=='চলমান')iv+=_n(x['InvestAmount']); p+=_n(x['ProfitAmount']);} if(!mounted)return; setState((){isAdmin=(prefs.getString('userRole')??'').trim().toLowerCase()=='admin';tx=a.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList().reversed.toList(); investments=b.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList(); deposits=d;dues=u;income=i;expense=e;invested=iv;expectedProfit=p;loading=false;}); }catch(e){if(mounted)setState((){error=e.toString().replaceFirst('Exception: ','');loading=false;});}}
  String _id(Map<String,dynamic> x)=>(x['rowIndex']??x['RowIndex']??x['id']??x['ID']??x['_docId']??'').toString();
  bool _isExpense(Map<String,dynamic> x){final t=(x['Type']??x['type']??'').toString().trim();return t=='খরচ'||t=='ব্যয়'||t=='ব্যয়';}
  bool _isEditableFinancialRecord(Map<String,dynamic> x) {
    final type=(x['Type']??x['type']??'').toString().trim();
    return type=='জমা' || _isExpense(x);
  }
  String _recordType(Map<String,dynamic> x) => (x['Type']??x['type']??'লেনদেন').toString().trim();
  String _recordGenitive(Map<String,dynamic> x) => _recordType(x)=='জমা' ? 'জমার' : 'খরচের';
  Future<void> _editFinancialRecord(Map<String,dynamic> x) async {
    final id=_id(x); if(!isAdmin||!_isEditableFinancialRecord(x)||id.isEmpty)return;
    final amount=TextEditingController(text:(x['Amount']??x['amount']??'').toString());
    final note=TextEditingController(text:(x['Note']??x['note']??'').toString());
    final person=TextEditingController(text:(x['MemberName']??x['memberName']??'সমিতি').toString());
    DateTime date=DateTime.tryParse((x['Date']??x['date']??'').toString().split(' ').first)??DateTime.now();
    final dateText=TextEditingController(text:DateFormat('yyyy-MM-dd').format(date)); final key=GlobalKey<FormState>();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('${_recordType(x)} এর তথ্য এডিট'),content:Form(key:key,child:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[TextFormField(controller:amount,keyboardType:const TextInputType.numberWithOptions(decimal:true),decoration:const InputDecoration(labelText:'${_recordGenitive(x)} পরিমাণ (৳)'),validator:(v)=>_n(v)<=0?'সঠিক পরিমাণ লিখুন':null),TextFormField(controller:person,decoration:const InputDecoration(labelText:'নাম / খাত')),TextFormField(controller:dateText,readOnly:true,decoration:const InputDecoration(labelText:'তারিখ',suffixIcon:Icon(Icons.calendar_month)),onTap:()async{final d=await showDatePicker(context:ctx,initialDate:date,firstDate:DateTime(2020),lastDate:DateTime(2100));if(d!=null){date=d;dateText.text=DateFormat('yyyy-MM-dd').format(d);}}),TextFormField(controller:note,decoration:const InputDecoration(labelText:'বিবরণ'))]))),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('বাতিল')),FilledButton(onPressed:(){if(key.currentState!.validate())Navigator.pop(ctx,true);},child:const Text('সংরক্ষণ'))]));
    if(ok==true){try{final r=await ApiService.updateTransaction(rowIndex:id,type:_recordType(x),amount:amount.text.trim(),note:note.text.trim(),memberName:person.text.trim(),date:dateText.text.trim());if(r['status']!='success')throw Exception(r['message']??'আপডেট হয়নি');ApiService.clearCache();await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('${_recordGenitive(x)} তথ্য আপডেট হয়েছে')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}}
    amount.dispose();note.dispose();person.dispose();dateText.dispose();
  }
  Future<void> _deleteFinancialRecord(Map<String,dynamic> x) async {
    final id=_id(x);if(!isAdmin||!_isEditableFinancialRecord(x)||id.isEmpty)return;
    final yes=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('${_recordGenitive(x)} রেকর্ড মুছবেন?'),content:Text('৳ ${_n(x['Amount']??x['amount']).toStringAsFixed(0)}-এর এই ${_recordGenitive(x)} তথ্য স্থায়ীভাবে মুছে যাবে।'),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('বাতিল')),FilledButton(style:FilledButton.styleFrom(backgroundColor:Colors.red),onPressed:()=>Navigator.pop(ctx,true),child:const Text('মুছে ফেলুন'))]));
    if(yes!=true)return;try{final r=await ApiService.deleteTransaction(rowIndex:id);if(r['status']!='success')throw Exception(r['message']??'মুছে ফেলা যায়নি');ApiService.clearCache();await _load();if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text('${_recordGenitive(x)} রেকর্ড মুছে ফেলা হয়েছে')));}catch(e){if(mounted)ScaffoldMessenger.of(context).showSnackBar(SnackBar(content:Text(e.toString().replaceFirst('Exception: ',''))));}
  }
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF5F3EE),
    appBar: AppBar(
      title: const Text('আর্থিক ব্যবস্থাপনা'),
      backgroundColor: const Color(0xFF142F52),
      foregroundColor: Colors.white,
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
            ? Center(child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(error!, textAlign: TextAlign.center),
                  ElevatedButton(onPressed: _load, child: const Text('আবার চেষ্টা করুন')),
                ]),
              ))
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(color: const Color(0xFF142F52), borderRadius: BorderRadius.circular(18)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('সমিতির আর্থিক সারসংক্ষেপ', style: TextStyle(color: Colors.white70)),
                      const SizedBox(height: 8),
                      Text('৳ ${(deposits + income - expense).toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                      const Text('জমা + আয় − ব্যয় (প্রাপ্ত API তথ্য অনুযায়ী)', style: TextStyle(color: Colors.white70, fontSize: 12)),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  GridView.count(
                    shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                    crossAxisCount: 2, childAspectRatio: 1.8, crossAxisSpacing: 10, mainAxisSpacing: 10,
                    children: [
                      _tile('মোট জমা', deposits, Colors.green), _tile('মোট বকেয়া', dues, Colors.red),
                      _tile('মোট আয়', income, Colors.blue), _tile('মোট ব্যয়', expense, Colors.deepOrange),
                      _tile('সক্রিয় বিনিয়োগ', invested, const Color(0xFF142F52)), _tile('প্রকল্পের ঘোষিত লাভ', expectedProfit, Colors.purple),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text('আর্থিক লেনদেন', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (tx.isEmpty) const ListTile(title: Text('লেনদেন পাওয়া যায়নি'))
                  else ...tx.map((x) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.receipt_long, color: Color(0xFF142F52)),
                      title: Text('${x['Type'] ?? 'লেনদেন'} • ${x['MemberName'] ?? 'নাম নেই'}'),
                      subtitle: Text('${x['Date'] ?? 'তারিখ নেই'} • ${x['Status'] ?? 'Paid'}'),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('৳ ${_n(x['Amount']).toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        if (isAdmin && _isEditableFinancialRecord(x)) PopupMenuButton<String>(
                          tooltip: 'অ্যাডমিন অপশন',
                          onSelected: (v) { if (v == 'edit') _editFinancialRecord(x); if (v == 'delete') _deleteFinancialRecord(x); },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('এডিট')),
                            PopupMenuItem(value: 'delete', child: Text('ডিলিট')),
                          ],
                        ),
                      ]),
                    ),
                  )),
                  const SizedBox(height: 14),
                  const Text('হিসাবের সীমাবদ্ধতা: এই স্ক্রিনটি বর্তমান Google Sheets API থেকে পাওয়া লেনদেন ও বিনিয়োগের সারাংশ। ব্যাংক ব্যালেন্স, দ্বৈত-এন্ট্রি লেজার, নিরীক্ষিত হিসাব, সময়ভিত্তিক ফিল্টার ও অনুমোদন workflow-এর জন্য Backend/API সম্প্রসারণ প্রয়োজন।', style: TextStyle(fontSize: 12, color: Colors.grey)),
                ]),
              ),
  );
  Widget _tile(String label,double value,Color color)=>Container(padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:Colors.white,borderRadius:BorderRadius.circular(14),border:Border.all(color:color.withOpacity(.2))),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.center,children:[Text(label,style:const TextStyle(color:Colors.black54)),const SizedBox(height:5),Text('৳ ${value.toStringAsFixed(0)}',style:TextStyle(color:color,fontWeight:FontWeight.bold,fontSize:18))]));
}
