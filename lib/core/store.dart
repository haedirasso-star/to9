part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  التخزين المحلي — كل شيء على جهاز المستخدم فقط (لا حسابات ولا خوادم لنا)
// ════════════════════════════════════════════════════════════════════
class Store {
  static late SharedPreferences p;
  static Future<void> init() async {
    p = await SharedPreferences.getInstance();
    Accounts._load();
    Favs._load();
    History._load();
    Settings._load();
  }

  static dynamic readJson(String k) {
    final s = p.getString(k);
    if (s == null || s.isEmpty) return null;
    try { return jsonDecode(s); } catch (_) { return null; }
  }

  static Future<void> writeJson(String k, Object? v) => p.setString(k, jsonEncode(v));
}

// ── حساب سيرفر Xtream ─────────────────────────────────────────────
class XAccount {
  final String id, name, host, user, pass;
  const XAccount({required this.id, required this.name, required this.host, required this.user, required this.pass});

  factory XAccount.fromJson(Map m) => XAccount(
        id: '${m['id'] ?? ''}', name: '${m['name'] ?? ''}', host: '${m['host'] ?? ''}',
        user: '${m['user'] ?? ''}', pass: '${m['pass'] ?? ''}');

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'host': host, 'user': user, 'pass': pass};

  String get label => name.isNotEmpty ? name : Uri.tryParse(host)?.host ?? host;

  /// تنظيف رابط السيرفر: يضيف http:// إن غاب، يحذف الشرطات والمسارات الزائدة
  static String cleanHost(String h) {
    var s = h.trim().replaceAll(' ', '');
    if (s.isEmpty) return s;
    if (!s.startsWith('http://') && !s.startsWith('https://')) s = 'http://$s';
    final u = Uri.tryParse(s);
    if (u == null || u.host.isEmpty) return s.replaceAll(RegExp(r'/+$'), '');
    return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
  }
}

class Accounts {
  static const _k = 'accounts_v1', _cur = 'account_cur_v1';
  static List<XAccount> list = [];
  static final ValueNotifier<XAccount?> current = ValueNotifier(null);

  static void _load() {
    final j = Store.readJson(_k);
    list = [for (final e in (j is List ? j : const [])) if (e is Map) XAccount.fromJson(e)];
    final id = Store.p.getString(_cur) ?? '';
    current.value = list.where((a) => a.id == id).firstOrNull ?? list.firstOrNull;
  }

  static Future<void> _save() async {
    await Store.writeJson(_k, [for (final a in list) a.toJson()]);
    await Store.p.setString(_cur, current.value?.id ?? '');
  }

  static Future<void> add(XAccount a) async {
    list.removeWhere((x) => x.host == a.host && x.user == a.user);
    list.insert(0, a);
    Xt.reset();
    current.value = a;
    await _save();
  }

  static Future<void> use(XAccount a) async {
    if (current.value?.id == a.id) return;
    Xt.reset();
    current.value = a;
    await _save();
  }

  static Future<void> remove(XAccount a) async {
    list.removeWhere((x) => x.id == a.id);
    if (current.value?.id == a.id) {
      Xt.reset();
      current.value = list.firstOrNull;
    }
    await _save();
  }
}

// ── المفضلة (لكل حساب) ─────────────────────────────────────────────
class Favs {
  static const _k = 'favs_v1';
  static Map<String, Map<String, dynamic>> _all = {};
  static final ValueNotifier<int> rev = ValueNotifier(0);

  static void _load() {
    final j = Store.readJson(_k);
    if (j is Map) _all = {for (final e in j.entries) if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map)};
  }

  static String _key(String type, Map item) => '${Accounts.current.value?.id}|$type|${XItem.idOf(item, type)}';

  static bool has(String type, Map item) => _all.containsKey(_key(type, item));

  static Future<void> toggle(String type, Map item) async {
    final k = _key(type, item);
    if (_all.containsKey(k)) {
      _all.remove(k);
    } else {
      _all[k] = {'type': type, 'item': Map<String, dynamic>.from(item), 'at': DateTime.now().millisecondsSinceEpoch};
    }
    rev.value++;
    await Store.writeJson(_k, _all);
  }

  static List<(String, Map<String, dynamic>)> mine([String? type]) {
    final pre = '${Accounts.current.value?.id}|';
    final out = _all.entries.where((e) => e.key.startsWith(pre) && (type == null || e.value['type'] == type)).toList()
      ..sort((a, b) => ((b.value['at'] as num?) ?? 0).compareTo((a.value['at'] as num?) ?? 0));
    return [for (final e in out) ('${e.value['type']}', Map<String, dynamic>.from(e.value['item'] as Map))];
  }
}

// ── سجل المشاهدة واستكمالها ─────────────────────────────────────────
class History {
  static const _k = 'history_v1';
  static Map<String, Map<String, dynamic>> _all = {};
  static final ValueNotifier<int> rev = ValueNotifier(0);
  static Timer? _t;

  static void _load() {
    final j = Store.readJson(_k);
    if (j is Map) _all = {for (final e in j.entries) if (e.value is Map) '${e.key}': Map<String, dynamic>.from(e.value as Map)};
  }

  static String _key(String type, String id) => '${Accounts.current.value?.id}|$type|$id';

  /// يحفظ الموضع (للأفلام والحلقات) — الحفظ على القرص مؤجّل ثانيتين لتقليل الكتابة
  static void save({required String type, required String id, required Map item, required int pos, required int dur, Map? series}) {
    if (id.isEmpty || dur <= 0) return;
    final k = _key(type, id);
    final done = pos >= dur - 90 || pos / dur > .95;
    _all[k] = {'type': type, 'id': id, 'item': Map<String, dynamic>.from(item), 'pos': pos, 'dur': dur, 'done': done,
      if (series != null) 'series': Map<String, dynamic>.from(series), 'at': DateTime.now().millisecondsSinceEpoch};
    if (_all.length > 400) {
      final old = _all.entries.toList()..sort((a, b) => ((a.value['at'] as num?) ?? 0).compareTo((b.value['at'] as num?) ?? 0));
      for (final e in old.take(_all.length - 400)) { _all.remove(e.key); }
    }
    _t?.cancel();
    _t = Timer(const Duration(seconds: 2), () { Store.writeJson(_k, _all); rev.value++; });
  }

  static int posOf(String type, String id) {
    final h = _all[_key(type, id)];
    if (h == null || h['done'] == true) return 0;
    return (h['pos'] as num?)?.toInt() ?? 0;
  }

  static double progressOf(String type, String id) {
    final h = _all[_key(type, id)];
    if (h == null) return 0;
    final d = (h['dur'] as num?)?.toDouble() ?? 0;
    return d <= 0 ? 0 : (((h['pos'] as num?)?.toDouble() ?? 0) / d).clamp(0.0, 1.0);
  }

  /// «متابعة المشاهدة»: غير المكتمل، الأحدث أولاً، حلقة واحدة لكل مسلسل
  static List<Map<String, dynamic>> continueList() {
    final pre = '${Accounts.current.value?.id}|';
    final rows = _all.entries.where((e) => e.key.startsWith(pre) && e.value['done'] != true).map((e) => e.value).toList()
      ..sort((a, b) => ((b['at'] as num?) ?? 0).compareTo((a['at'] as num?) ?? 0));
    final seen = <String>{};
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      final s = r['series'] is Map ? '${(r['series'] as Map)['series_id']}' : '';
      if (s.isNotEmpty && !seen.add(s)) continue;
      out.add(r);
      if (out.length >= 15) break;
    }
    return out;
  }

  static Future<void> remove(Map<String, dynamic> row) async {
    _all.remove(_key('${row['type']}', '${row['id']}'));
    rev.value++;
    await Store.writeJson(_k, _all);
  }
}

// ── الإعدادات ─────────────────────────────────────────────────────────
class Settings {
  /// صيغة البث المباشر: auto (HLS أولاً على الآيفون ثم TS) · m3u8 · ts
  static String liveFormat = 'auto';
  /// المحرك: auto · native (مشغّل آبل) · mpv
  static String engine = 'auto';
  static bool reelsMuted = false;
  static Set<String> hiddenReels = {};

  static void _load() {
    liveFormat = Store.p.getString('set_live_fmt') ?? 'auto';
    engine = Store.p.getString('set_engine') ?? 'auto';
    reelsMuted = Store.p.getBool('set_reels_muted') ?? false;
    hiddenReels = (Store.p.getStringList('reels_hidden') ?? const []).toSet();
  }

  static Future<void> setLiveFormat(String v) async { liveFormat = v; await Store.p.setString('set_live_fmt', v); }
  static Future<void> setEngine(String v) async { engine = v; await Store.p.setString('set_engine', v); }
  static Future<void> setReelsMuted(bool v) async { reelsMuted = v; await Store.p.setBool('set_reels_muted', v); }
  static Future<void> hideReel(String id) async {
    hiddenReels.add(id);
    await Store.p.setStringList('reels_hidden', hiddenReels.toList());
  }
}
