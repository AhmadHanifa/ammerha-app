import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../data/providers.dart';
import '../data/showcase.dart';
import '../app/config.dart';

String normalize(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[ًٌٍَُِّْـ]'), '')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .trim();
bool matchesProvider(Provider p, String query) {
  final haystack = normalize([p.name, p.role, p.area ?? '', p.specialty ?? '', servicesLabel(p.services)].join(' '));
  return normalize(query).split(RegExp(r'\s+')).every(haystack.contains);
}

class DirectoryCache {
  static const base = 'https://ammerha-app.pages.dev';
  static Future<List> load(int offset, {bool refresh = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'public.directory.v2.${AppConfig.supabaseUrl}.$offset';
    final old = prefs.getString(key);
    final age = DateTime.now().millisecondsSinceEpoch - (prefs.getInt('$key.time') ?? 0);
    if (!refresh && old != null && age >= 0 && age < 1800000) {
      return jsonDecode(old) as List;
    }
    List rows;
    try {
      final response = await http.get(Uri.parse('$base/directory/$offset')).timeout(const Duration(seconds: 4));
      if (response.statusCode != 200) throw Exception();
      rows = jsonDecode(utf8.decode(response.bodyBytes)) as List;
    } catch (_) {
      try {
        rows =
            await Supabase.instance.client
                    .rpc('provider_directory_page', params: {'p_offset': offset})
                    .timeout(AppConfig.requestTimeout)
                as List;
      } catch (_) {
        if (old != null && age >= 0 && age < 86400000) {
          return jsonDecode(old) as List;
        }
        rethrow;
      }
    }
    if (offset < 500) {
      await prefs.setString(key, jsonEncode(rows));
      await prefs.setInt('$key.time', DateTime.now().millisecondsSinceEpoch);
    }
    return rows;
  }
}

class Favorites {
  static const key = 'favorites.public.v1';
  static Future<List<Provider>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final rows = jsonDecode(prefs.getString(key) ?? '[]') as List;
    return [
      for (final r in rows)
        Provider(
          id: r['id'],
          kind: r['kind'],
          name: r['name'],
          services: (r['services'] as List).cast<String>(),
          photos: [for (final p in r['photos']) ShowcasePhoto(url: p)],
          jobs: r['jobs'],
          reviews: r['reviews'],
          claims: r['claims'],
          claimsFixed: r['fixed'],
          specialty: r['specialty'],
          area: r['area'],
          bio: r['bio'],
          photoUrl: r['photo'],
          years: r['years'],
          verified: r['verified'],
          rating: r['rating'],
          available: r['available'] == true,
        ),
    ];
  }

  static Future<void> toggle(Provider p) async {
    final rows = await read();
    if (!rows.any((r) => r.id == p.id)) {
      rows.insert(0, p);
    } else {
      rows.removeWhere((r) => r.id == p.id);
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode([
        for (final r in rows)
          {
            'id': r.id,
            'kind': r.kind,
            'name': r.name,
            'services': r.services,
            'photos': [for (final f in r.photos) f.url],
            'jobs': r.jobs,
            'reviews': r.reviews,
            'claims': r.claims,
            'fixed': r.claimsFixed,
            'specialty': r.specialty,
            'area': r.area,
            'bio': r.bio,
            'photo': r.photoUrl,
            'years': r.years,
            'verified': r.verified,
            'rating': r.rating,
            'available': r.available,
          },
      ]),
    );
  }
}

class FavoriteButton extends StatefulWidget {
  const FavoriteButton(this.provider, {super.key});
  final Provider provider;
  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  bool? saved;
  @override
  void initState() {
    super.initState();
    Favorites.read().then((rows) {
      if (mounted) {
        setState(() => saved = rows.any((r) => r.id == widget.provider.id));
      }
    });
  }

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: saved == null
        ? null
        : () async {
            final previous = saved!;
            setState(() => saved = null);
            await Favorites.toggle(widget.provider);
            if (mounted) setState(() => saved = !previous);
          },
    icon: Icon(saved == true ? Icons.favorite : Icons.favorite_border),
    label: Text(saved == true ? 'محفوظ بمعلميني' : 'احفظ بمعلميني'),
  );
}
