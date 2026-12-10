part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🔎 بحث ذكي (v4.5): من أي جزء من الاسم — البداية أو المنتصف أو النهاية
//  • توحيد العربي: أ/إ/آ ⇐ ا · ة ⇐ ه · ى ⇐ ي · بلا تشكيل ولا تطويل
//  • يتجاهل البادئات مثل «AR |» و«[4K]» · يقبل الكلمات بأي ترتيب · يقبل بلا مسافات
//  • فهرس مُعدّ مسبقاً لكل قائمة (لا إعادة حساب مع كل حرف) ⇐ سريع حتى مع عشرات الآلاف
// ════════════════════════════════════════════════════════════════════
class SmartSearch {
  static final _tashkeel = RegExp('[ً-ْٰـ]');
  static final _prefix = RegExp(r'^\s*(\[[^\]]{1,12}\]|\|?[A-Za-z]{2,4}\s*[|:\-])\s*');
  static final _sep = RegExp(r'[^0-9a-zء-ي]+');

  static String norm(String s) {
    var x = s.toLowerCase();
    while (_prefix.hasMatch(x)) { x = x.replaceFirst(_prefix, ''); }
    x = x.replaceAll(_tashkeel, '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا').replaceAll('ة', 'ه').replaceAll('ى', 'ي')
        .replaceAll('ؤ', 'و').replaceAll('ئ', 'ي')
        .replaceAll(RegExp('[éèêë]'), 'e').replaceAll(RegExp('[áàâä]'), 'a').replaceAll(RegExp('[óòôö]'), 'o')
        .replaceAll(RegExp('[íìîï]'), 'i').replaceAll(RegExp('[úùûü]'), 'u').replaceAll('ñ', 'n').replaceAll('ç', 'c');
    return x.replaceAll(_sep, ' ').trim();
  }

  // فهرس لكل قائمة: الاسم الموحّد + نسخة بلا مسافات
  static final Map<int, (int, List<String>, List<String>)> _idx = {};
  static (List<String>, List<String>) _index(List<dynamic> list, String Function(dynamic) name) {
    final key = identityHashCode(list);
    final c = _idx[key];
    if (c != null && c.$1 == list.length) return (c.$2, c.$3);
    final n = [for (final e in list) norm(name(e))];
    final ns = [for (final s in n) s.replaceAll(' ', '')];
    if (_idx.length > 12) _idx.clear();
    _idx[key] = (list.length, n, ns);
    return (n, ns);
  }

  /// درجة التطابق (أعلى = أقرب) أو -1
  static int score(String n, String ns, String q, List<String> words, String qs) {
    if (n == q) return 1000;
    if (n.startsWith(q)) return 900 - n.length.clamp(0, 300);
    final i = n.indexOf(q);
    if (i > 0) return (n[i - 1] == ' ' ? 800 : 600) - i.clamp(0, 300);       // بداية كلمة ثم منتصفها
    if (words.length > 1 && words.every(n.contains)) return 500;              // كل الكلمات بأي ترتيب
    if (qs.length >= 3 && ns.contains(qs)) return 400;                         // بلا مسافات
    return -1;
  }

  // فهرس النص الإضافي (اسم القسم · السنة) — بحث بدرجة أقل من الاسم
  static final Map<int, (int, List<String>)> _alt = {};
  static List<String> _altIndex(List<dynamic> list, String Function(dynamic) alt) {
    final key = identityHashCode(list);
    final c = _alt[key];
    if (c != null && c.$1 == list.length) return c.$2;
    final a = [for (final e in list) norm(alt(e))];
    if (_alt.length > 12) _alt.clear();
    _alt[key] = (list.length, a);
    return a;
  }

  /// فرق حرف واحد (تبديل/حذف/زيادة) بين كلمتين — لتحمّل الخطأ الإملائي
  static bool _near(String a, String b) {
    final la = a.length, lb = b.length;
    if ((la - lb).abs() > 1) return false;
    var i = 0, j = 0, diff = 0;
    while (i < la && j < lb) {
      if (a.codeUnitAt(i) == b.codeUnitAt(j)) { i++; j++; continue; }
      if (++diff > 1) return false;
      if (la > lb) { i++; } else if (lb > la) { j++; } else { i++; j++; }
    }
    return diff + (la - i) + (lb - j) <= 1;
  }

  /// [alt] نص إضافي يُبحث فيه (القسم/السنة) · بلا نتائج ⇐ بحث يتحمّل خطأ حرف واحد
  static List<T> filter<T>(List<T> list, String query, String Function(dynamic) name,
      {int limit = 100000, String Function(dynamic)? alt, bool fuzzy = false}) {
    final q = norm(query);
    if (q.isEmpty) return list;
    final words = q.split(' ').where((w) => w.isNotEmpty).toList();
    final qs = q.replaceAll(' ', '');
    final (n, ns) = _index(list, name);
    final al = alt == null ? null : _altIndex(list, alt);
    final hits = <(int, int)>[];
    for (var i = 0; i < list.length; i++) {
      var sc = score(n[i], ns[i], q, words, qs);
      if (sc < 0 && al != null) {
        final both = '${n[i]} ${al[i]}';
        if (al[i].contains(q)) { sc = 300; } else if (words.length > 1 && words.every(both.contains)) { sc = 250; }
      }
      if (sc >= 0) hits.add((sc, i));
    }
    if (hits.isEmpty && fuzzy && qs.length >= 4) {
      for (var i = 0; i < list.length; i++) {
        final ws = n[i].split(' ');
        var ok = true;
        for (final w in words) {
          if (w.length < 3) { if (!ws.contains(w)) { ok = false; break; } continue; }
          var found = false;
          for (final x in ws) {
            if (_near(x, w) || (x.length > w.length && _near(x.substring(0, w.length), w))) { found = true; break; }
          }
          if (!found) { ok = false; break; }
        }
        if (ok) hits.add((100 - n[i].length.clamp(0, 99), i));
      }
    }
    hits.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final h in hits.take(limit)) list[h.$2]];
  }
}
