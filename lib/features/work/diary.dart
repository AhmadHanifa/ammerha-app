import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/analytics.dart';
import '../../services/requests_store.dart';
import 'work.dart';

class Diary extends StatefulWidget {
  const Diary({super.key, this.provider});
  final String? provider;
  @override
  State<Diary> createState() => _DiaryState();
}

class _DiaryState extends State<Diary> {
  List<Bag> rows = [];
  bool busy = false, more = true, failed = false;
  String? house;
  bool get profile => widget.provider != null;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load({bool reset = false, Bag? note}) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final params = {'p_offset': reset ? 0 : rows.length, if (profile) 'p_id': widget.provider, 'p_note': ?note};
      final result = await api(profile ? 'work_profile' : 'home_diary', params);
      final page = ((profile ? (result?['items'] ?? []) : result) as List).cast<Bag>();
      rows = [if (!reset) ...rows, ...page];
      more = page.length == 20;
      failed = false;
      if (reset) house = null;
    } catch (e) {
      failed = true;
      if (mounted) problem(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> transfer(bool restore) async {
    final values = await edit(
      context,
      restore ? 'restore' : 'إنشاء رمز خاص',
      warning: restore
          ? 'رح تنتقل طلباتك وصيانة بيوتك لهالجهاز وينلغى وصول الحساب القديم. الرمز لمرة واحدة. المفضلة وحساب الفني ما بينتقلوا.'
          : 'أي شخص معه الرمز بيقدر ينقل كل ملفات بيوتك وصورك. خزّنه بمكان آمن خارج الموبايل. إنشاء رمز بيلغي السابق.',
    );
    if (values == null || !mounted) return;
    setState(() => busy = true);
    try {
      final code = await api(
        'home_transfer',
        restore ? {'p_code': values['code'], 'p_device': await Analytics.instance.ensureDeviceId()} : null,
      );
      if (!mounted) return;
      if (restore) {
        setState(() => busy = false);
        await load(reset: true);
        if (mounted) await restoreList();
      } else {
        await showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('رمز استعادة خاص • لا تشاركه'),
            content: SelectableText(code, textDirection: TextDirection.ltr),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('حفظته بمكان آمن'))],
          ),
        );
      }
    } catch (e) {
      if (mounted) problem(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restoreList() async {
    setState(() => busy = true);
    try {
      final list = <SavedRequest>[];
      for (int i = 0; ; i += 20) {
        final data = await api('home_list', {'p_offset': i}) as List;
        for (final item in data) {
          list.add(
            SavedRequest(
              number: item['number'],
              title: 'طلب ${item['number']}',
              kind: item['kind'],
              size: '',
              level: '',
              range: '',
              rangeWords: '',
              createdAt: DateTime.parse(item['created_at']),
            ),
          );
        }
        if (data.length < 20) break;
      }
      await RequestsStore.instance.mergeRecovered(list);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحديث قائمة طلباتك • ${list.length}')));
      }
    } catch (e) {
      if (mounted) problem(context, e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(profile ? 'سجل الإنجازات' : 'دفتر صيانة البيت'),
      actions: [IconButton(onPressed: busy ? null : () => load(reset: true), icon: const Icon(Icons.refresh))],
    ),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (!profile) ...[
          FilledButton.icon(
            onPressed: busy
                ? null
                : () async {
                    final data = await edit(context, 'manual', initial: {'home': house ?? 'بيتي'});
                    if (data != null && mounted) {
                      await load(reset: true, note: data);
                    }
                  },
            icon: const Icon(Icons.add),
            label: const Text('سجّل صيانة حتى لو من خارج التطبيق'),
          ),
          ExpansionTile(
            title: const Text('حماية ملفاتي ونقلها لموبايل تاني'),
            children: [
              ListTile(enabled: !busy, title: const Text('إنشاء رمز استعادة جديد'), onTap: () => transfer(false)),
              ListTile(enabled: !busy, title: const Text('عندي رمز • استعادة ملفاتي'), onTap: () => transfer(true)),
              ListTile(enabled: !busy, title: const Text('تحديث قائمة طلباتي من الحساب'), onTap: restoreList),
            ],
          ),
          Wrap(
            spacing: 6,
            children: [
              for (final h in rows.map((r) => r['home'] as String).toSet())
                FilterChip(
                  label: Text(h),
                  selected: h == house,
                  onSelected: (on) => setState(() => house = on ? h : null),
                ),
            ],
          ),
        ],
        if (rows.isEmpty && !busy)
          Text(
            failed
                ? 'تعذر التحميل، جرّب التحديث'
                : profile
                ? 'ما في تسليمات مؤكدة بعد'
                : 'لما تأكّد الاستلام، بتنضاف الشغلة هون تلقائياً.',
          ),
        for (final r in rows)
          if (house == null || house == r['home'])
            Card(
              child: ListTile(
                leading: Icon(profile ? Icons.verified_outlined : Icons.home_repair_service_outlined),
                title: Text(
                  profile
                      ? 'AM • ${r['receipt'].toString().substring(0, 8).toUpperCase()}'
                      : '${r['home']} • ${r['title']}',
                ),
                subtitle: Text(
                  profile
                      ? '${r['day']}  •  استلام مؤكد  ${r['rating'] == null ? '' : '★ ${r['rating']}'}'
                      : '${r['day']} • ${r['number'] == null ? 'إضافة شخصية' : 'تسليم مؤكد'}\n${r['details']}',
                ),
                onTap: r['number'] == null ? null : () => context.push('/request/${r['number']}'),
              ),
            ),
        if (busy)
          const LinearProgressIndicator()
        else if (more)
          TextButton(onPressed: () => load(), child: const Text('عرض المزيد')),
      ],
    ),
  );
}
