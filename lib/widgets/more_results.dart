import 'package:flutter/material.dart';

class MoreResults<T> extends StatefulWidget {
  const MoreResults({super.key, required this.items, required this.load, required this.onLoaded});
  final List<T>? items;
  final Future<List<T>> Function(int) load;
  final ValueChanged<List<T>> onLoaded;
  @override
  State<MoreResults<T>> createState() => _MoreResultsState<T>();
}

class _MoreResultsState<T> extends State<MoreResults<T>> {
  bool busy = false, done = false;
  Future<void> more() async {
    final current = widget.items!;
    setState(() => busy = true);
    try {
      final page = await widget.load(current.length);
      if (!mounted || current != widget.items) return;
      if (page.isEmpty) {
        done = true;
      } else {
        widget.onLoaded([...current, ...page]);
      }
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر التحميل، جرّب مرة ثانية')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.items?.length ?? 0;
    if (n == 0 || n % 20 != 0 || done) return const SizedBox.shrink();
    return TextButton(
      onPressed: busy ? null : more,
      child: Text(busy ? 'جارٍ التحميل…' : 'عرض المزيد · الفلاتر ضمن النتائج المحمّلة'),
    );
  }
}
