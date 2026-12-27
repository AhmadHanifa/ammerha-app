import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../app/config.dart';
import '../../data/home_file.dart';
import '../../services/customer.dart';
import 'export.dart';

typedef Bag = Map<String, dynamic>;
const labels = {
  'terms': 'اتفاق الشغل',
  'extra': 'مصروف إضافي',
  'payment': 'تسجيل دفعة',
  'finish': 'تأكيد التسليم',
  'approve': 'موافقة',
  'reject': 'رفض',
  'changes': 'طلب تعديل',
  'withdraw': 'سحب الطلب',
  'home': 'تسمية البيت',
  'manual': 'إضافة صيانة',
  'restore': 'نقل ملفاتي',
};
const fields = {
  'title': 'عنوان الشغل',
  'scope': 'الأعمال المشمولة',
  'excluded': 'غير مشمول • اختياري',
  'materials': 'المواد ومين بيأمّنها',
  'duration': 'موعد البداية والمدة',
  'amount': 'المبلغ بالدولار',
  'advance': 'السلفة المتفق عليها بالدولار',
  'note': 'التفاصيل',
  'reason': 'شو بدك يتعدّل؟',
  'home': 'اسم البيت',
  'details': 'الفني ورقمه والمواد والكلفة والملاحظات',
  'code': 'رمز الاستعادة الخاص فيك',
};
const limits = {
  'title': 70,
  'scope': 500,
  'excluded': 300,
  'materials': 160,
  'duration': 80,
  'amount': 12,
  'advance': 12,
  'note': 400,
  'reason': 300,
  'home': 50,
  'details': 500,
  'code': 32,
};
String money(num n) => n.toStringAsFixed(2);
String date(dynamic t) => t.toString().split('T').first;
String digits(String s) =>
    s.replaceAllMapped(RegExp('[٠-٩]'), (m) => '٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!).toString()).replaceAll('٫', '.');
String describe(Bag x) => [
  for (final k in fields.keys)
    if ((x[k] ?? '').toString().isNotEmpty) '${fields[k]} • ${x[k]}',
].join('\n');
Future<dynamic> api(String fn, [Bag? params]) async {
  if (!await Customer.instance.ensureSignedIn()) throw Exception('offline');
  return Supabase.instance.client.rpc(fn, params: params).timeout(AppConfig.requestTimeout);
}

void problem(BuildContext c, Object e) {
  final msg = switch (e is PostgrestException ? e.message : '') {
    'stale' => 'صار تعديل من الطرف التاني، حدّث الصفحة قبل المتابعة',
    'amount' => 'تأكد من المبلغ والسلفة والرصيد المتبقي',
    'legacy' => 'الطلب مرتبط بحساب سابق. ما فينا نسجّل نفس المبالغ مرتين',
    'unavailable' => 'لازم يكون الطرفان مرتبطين بحسابين مختلفين ومفعّلين',
    'invalid' => 'تأكد من البيانات أو صلاحية الرمز',
    'limit' => 'وصلت للحد المسموح',
    'conflict' => 'ما فيك تنقل طلب لحساب الفني المسؤول عنه',
    _ => 'تعذّرت العملية. حدّث الصفحة وتأكد من الاتصال وتفعيل الخدمة',
  };
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(msg)));
}

Future<Bag?> edit(
  BuildContext context,
  String action, {
  Bag initial = const {},
  List<MediaItem> media = const [],
  String? warning,
}) async {
  final keys = switch (action) {
    'terms' => ['title', 'scope', 'excluded', 'materials', 'duration', 'amount', 'advance', 'note'],
    'payment' || 'extra' => ['amount', 'note'],
    'home' => ['home'],
    'manual' => ['home', 'title', 'details'],
    'restore' => ['code'],
    'changes' => ['reason'],
    _ => <String>[],
  };
  final form = GlobalKey<FormState>();
  final values = <String, dynamic>{if (action == 'manual') 'date': date(DateTime.now().toIso8601String())};
  return showDialog<Bag>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, update) => AlertDialog(
        title: Text(labels[action] ?? action),
        content: SingleChildScrollView(
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (warning != null) Text(warning),
                if (action == 'terms')
                  const Text(
                    'المبلغ الأساسي فقط. الإضافات المقبولة بتضل محسوبة. السلفة ما بتنحسب مدفوعة حتى يأكدها الطرفان.',
                  ),
                if (action == 'payment') const Text('سجّل المبلغ المدفوع فعلاً. هاد توثيق فقط وما بيحوّل مصاري.'),
                for (final k in keys)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: TextFormField(
                      initialValue:
                          (initial[k] ??
                                  (k == 'advance'
                                      ? '0'
                                      : k == 'home'
                                      ? 'بيتي'
                                      : ''))
                              .toString(),
                      maxLength: limits[k],
                      maxLines: ['amount', 'advance', 'code'].contains(k) ? 1 : 3,
                      minLines: 1,
                      keyboardType: ['amount', 'advance'].contains(k)
                          ? const TextInputType.numberWithOptions(decimal: true)
                          : TextInputType.text,
                      decoration: InputDecoration(
                        labelText: k == 'note' && action == 'extra' ? 'سبب الزيادة' : fields[k],
                        counterText: '',
                      ),
                      validator: (value) {
                        final s = (value ?? '').trim();
                        if (k == 'excluded' || k == 'details' || (k == 'note' && action != 'extra')) {
                          return null;
                        }
                        if (s.isEmpty) return 'مطلوب';
                        if (['amount', 'advance'].contains(k) &&
                            (!RegExp(r'^[0-9]{1,9}([.][0-9]{1,2})?$').hasMatch(digits(s)) ||
                                k == 'amount' && double.parse(digits(s)) <= 0)) {
                          return 'تأكد من المبلغ';
                        }
                        return null;
                      },
                      onSaved: (s) => values[k] = ['amount', 'advance'].contains(k) ? digits(s!.trim()) : s!.trim(),
                    ),
                  ),
                if (action == 'manual')
                  TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(context: c, firstDate: DateTime(1900), lastDate: DateTime.now());
                      if (d != null && c.mounted) {
                        update(() => values['date'] = date(d.toIso8601String()));
                      }
                    },
                    child: Text('التاريخ • ${values['date']}'),
                  ),
                if (media.isNotEmpty)
                  for (final key in action == 'extra' ? ['photo'] : ['before', 'after']) ...[
                    Text(
                      key == 'photo'
                          ? 'صورة من ملف الطلب • اختياري'
                          : key == 'before'
                          ? 'أسمح بمشاركة صورة قبل التنفيذ'
                          : 'أسمح بمشاركة صورة بعد التنفيذ',
                    ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final m in media.where((m) => m.url != null))
                            GestureDetector(
                              onTap: () => update(() {
                                if (values[key] == m.id) {
                                  values.remove(key);
                                } else {
                                  values[key] = m.id;
                                }
                              }),
                              child: Container(
                                margin: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    width: 4,
                                    color: values[key] == m.id ? Colors.teal : Colors.transparent,
                                  ),
                                ),
                                child: Image.network(
                                  m.url!,
                                  width: 92,
                                  height: 92,
                                  cacheWidth: 240,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('رجوع')),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) {
                form.currentState!.save();
                Navigator.pop(c, values);
              }
            },
            child: Text(keys.isEmpty ? 'تأكيد' : 'متابعة'),
          ),
        ],
      ),
    ),
  );
}

class WorkLink extends StatelessWidget {
  const WorkLink(this.no, this.media, this.reload, {super.key});
  final int no;
  final List<MediaItem> media;
  final VoidCallback reload;
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      leading: const Icon(Icons.handshake_outlined),
      title: const Text('اتفاق الشغل'),
      subtitle: const Text('الإضافات والدفعات والتسليم وبطاقة الإنجاز'),
      trailing: const Icon(Icons.chevron_left),
      onTap: () async {
        final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => WorkPage(no, media)));
        if (changed == true && context.mounted) reload();
      },
    ),
  );
}

class WorkPage extends StatefulWidget {
  const WorkPage(this.no, this.media, {super.key});
  final int no;
  final List<MediaItem> media;
  @override
  State<WorkPage> createState() => _WorkState();
}

class _WorkState extends State<WorkPage> {
  Bag? book;
  bool busy = false, changed = false;
  @override
  void initState() {
    super.initState();
    call('read');
  }

  Future<void> call(String a) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final b = book;
      final handover = a == 'approve' && b?['pending']?['type'] == 'finish';
      final data = a == 'read'
          ? <String, dynamic>{}
          : await edit(
              context,
              a,
              initial: a == 'terms'
                  ? (b?['terms'] ?? <String, dynamic>{})
                  : a == 'home'
                  ? b!
                  : <String, dynamic>{},
              media: handover || a == 'extra' ? widget.media : [],
              warning: handover
                  ? 'تأكدت من الشغل وبوافق على الاستلام. الرصيد المتبقي بيضل مسجّل. اختيار أي صورة بيسمح للطرفين بنشرها ضمن البطاقة. اترك الصور دون اختيار لبطاقة خاصة بلا صور.'
                  : a == 'finish'
                  ? 'إرسال طلب استلام لصاحب البيت؟ بعد موافقته بينغلق الاتفاق وبتضل الدفعات متاحة.'
                  : a == 'approve'
                  ? 'بتأكد موافقتك على الطلب المعروض؟'
                  : null,
            );
      if (data == null) return;
      final result = await api('work_action', {
        'p_no': widget.no,
        'p_version': b?['version'] ?? -1,
        'p_action': a,
        'p_data': data,
      });
      book = result as Bag;
      if (a != 'read') changed = true;
    } catch (e) {
      if (mounted) problem(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget button(String a) => OutlinedButton(onPressed: busy ? null : () => call(a), child: Text(labels[a]!));
  Widget entry(Bag x) => Card(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${labels[x['type']]} • ${x['by'] == 'pro' ? 'الفني' : 'صاحب البيت'} • ${date(x['at'])}',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          Text(describe(x)),
          for (final m in widget.media)
            if (m.id == x['photo'] && m.url != null)
              Image.network(
                m.url!,
                height: 180,
                cacheWidth: 700,
                errorBuilder: (_, _, _) => const Text('الصورة غير متاحة'),
              ),
          if (x['decision'] != null) Text('${labels[x['decision']]} • ${date(x['decided'])}'),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final b = book;
    final pro = b?['role'] == 'pro';
    final Bag? pending = b?['pending'];
    final done = b?['completed'] != null;
    return PopScope(
      canPop: !busy && !changed,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !busy) Navigator.pop(context, changed);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('اتفاق #${widget.no}'),
          actions: [IconButton(onPressed: busy ? null : () => call('read'), icon: const Icon(Icons.refresh))],
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (b == null && !busy) FilledButton(onPressed: () => call('read'), child: const Text('إعادة المحاولة')),
            if (b != null) ...[
              Text('${b['customer_name']}  ×  ${b['provider_name']}', style: Theme.of(context).textTheme.titleLarge),
              const Text('توثيق اتفاق الطرفين داخل عمّرها، دون ضمان أو فحص هندسي.'),
              if (b['linked'] != true) const Text('بانتظار ربط حساب الفني'),
              if (b['terms'] != null) ...[
                entry(b['terms']),
                Text(
                  'الإجمالي ${money(b['total'])} USD • المدفوع ${money(b['paid'])} USD\nالمتبقي ${money(b['total'] - b['paid'])} USD',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.picture_as_pdf),
                  onPressed: () => share(false),
                  label: const Text('مشاركة الاتفاق وسجل القرارات PDF'),
                ),
                if (!pro)
                  ListTile(
                    title: Text('دفتر الصيانة • ${b['home']}'),
                    trailing: const Icon(Icons.edit),
                    onTap: () => call('home'),
                  ),
              ],
              if (done) ...[
                Text('تم الاستلام • ${date(b['completed'])}'),
                FilledButton.icon(
                  icon: const Icon(Icons.workspace_premium),
                  onPressed: () => share(true),
                  label: const Text('مشاركة بطاقة الإنجاز'),
                ),
              ],
              if (pending != null) ...[
                const Divider(),
                Text(pending['by'] == b['role'] ? 'بانتظار الطرف الثاني' : 'بانتظار قرارك'),
                entry(pending),
                Wrap(
                  spacing: 6,
                  children: pending['by'] == b['role']
                      ? [button('withdraw')]
                      : [button('approve'), button('changes'), button('reject')],
                ),
              ] else ...[
                if (pro && !done) button('terms'),
                if (!pro && b['terms'] == null) const Text('الفني بيبعتلك الاتفاق من ملف الشغل عنده.'),
                if (b['terms'] != null) ...[
                  if (pro && !done) button('extra'),
                  if (b['paid'] < b['total']) button('payment'),
                  if (pro && !done) button('finish'),
                ],
              ],
              if ((b['history'] as List).isNotEmpty)
                ExpansionTile(
                  title: const Text('كل النسخ والقرارات'),
                  children: [for (final x in (b['history'] as List).reversed) entry(x)],
                ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> share(bool card) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await shareWork(book!, widget.media, card);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذّر التصدير. جرّب فتح الطلب مجدداً')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}
