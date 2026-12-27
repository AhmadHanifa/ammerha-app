import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ammerha/data/providers.dart';
import 'package:ammerha/services/directory.dart';
import 'package:ammerha/features/work/export.dart';
import 'package:ammerha/features/work/work.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Arabic money, area and saved cards work offline', () async {
    SharedPreferences.setMockInitialValues({});
    const p = Provider(
      id: 'one',
      kind: 'technician',
      name: 'أحمد',
      area: 'الحمدانية',
      specialty: 'صحي',
      services: [],
      photos: [],
      jobs: 1,
      reviews: 1,
      claims: 0,
      claimsFixed: 0,
    );
    expect(digits('٣٤٥٫٢٥'), '345.25');
    expect(matchesProvider(p, 'احمد الحمدانيه صحي'), isTrue);
    expect(matchesProvider(p, 'دهان'), isFalse);
    await Favorites.toggle(p);
    expect((await Favorites.read()).single.name, p.name);
    await Favorites.toggle(p);
    expect(await Favorites.read(), isEmpty);
  });
  test('agreement PDF and private-by-default achievement PNG', () async {
    final book = <String, dynamic>{
      'number': 120,
      'customer_name': 'أحمد',
      'provider_name': 'محمد',
      'terms': {'title': 'صحية', 'scope': 'تبديل', 'amount': 300},
      'version': 4,
      'total': 300,
      'paid': 25,
      'completed': '2026-12-27',
      'receipt': 'e25a6420-553c-483d-95ba-3fa1955aff8f',
      'provider_id': 'e25a6420-553c-483d-95ba-3fa1955aff8e',
      'history': [
        {'type': 'finish', 'decision': 'approve', 'by': 'pro', 'at': '2026-12-27', 'decided': '2026-12-27'},
      ],
    };
    expect((await agreementPdf(book)).take(4), [37, 80, 68, 70]);
    final png = await achievement(book, []);
    expect(png.take(4), [137, 80, 78, 71]);
    expect(png, [
      ...await achievement({...book, 'customer_name': 'خاص', 'total': 999}, []),
    ]);
  });
}
