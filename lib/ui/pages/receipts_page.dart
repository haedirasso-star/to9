part of '../../main.dart';

// ════════════════════════════════════════════════════════════════════
//  🧾 v3.9 — «وصولاتي»: وصل رسمي لكل اشتراك ولكل طلب إعلان
//  رقم متسلسل (TV-S-… للاشتراك · TV-A-… للإعلان) · التاريخ بتوقيت بغداد · المبلغ · طريقة الدفع · الحالة
//  يُحفظ كصورة في المعرض (Pictures/TOTV+) أو يُنسخ رقمه.
// ════════════════════════════════════════════════════════════════════
class ReceiptsPage extends StatefulWidget {
  const ReceiptsPage({super.key});
  @override State<ReceiptsPage> createState() => _ReceiptsPageState();
}

class _ReceiptsPageState extends State<ReceiptsPage> {
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  String _err = '';

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    try { _items = await AdsApi.receipts(); _err = ''; } catch (e) { _err = '$e'; }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: const Color(0xFF0B0B0D),
    appBar: AppBar(backgroundColor: const Color(0xFF0B0B0D), foregroundColor: Colors.white, elevation: 0,
        title: Text('وصولاتي', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white))),
    body: RefreshIndicator(color: C.gold, onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      if (_loading) const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: C.gold)))
      else if (_err.isNotEmpty) Padding(padding: const EdgeInsets.all(24), child: Text(_err, textAlign: TextAlign.center, style: T.cairo(s: 13, c: Colors.redAccent)))
      else if (_items.isEmpty) Padding(padding: const EdgeInsets.all(40), child: Column(children: [
        const Icon(Icons.receipt_long_outlined, color: Colors.white24, size: 64),
        Text('لا توجد وصولات بعد', style: T.cairo(s: 16, w: FontWeight.w800, c: Colors.white70)),
        Text('تظهر هنا وصولات اشتراكاتك وإعلاناتك', style: T.cairo(s: 12.5, c: Colors.white54)),
      ]))
      else for (final r in _items) _tile(r),
    ])),
  ));

  Widget _tile(Map<String, dynamic> r) {
    final (label, col) = OfficialReceipt.statusOf('${r['status']}');
    final at = DateTime.tryParse('${r['at'] ?? ''}')?.toUtc().add(const Duration(hours: 3));
    return GestureDetector(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ReceiptViewPage(r: r))),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFF26262B))),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: C.gold.withOpacity(0.12), borderRadius: BorderRadius.circular(12)),
              child: Icon(r['kind'] == 'ad' ? Icons.campaign_rounded : Icons.workspace_premium_rounded, color: C.gold)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${r['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)),
            Text('${r['no'] ?? ''}${at == null ? '' : ' · ${at.day}/${at.month}/${at.year}'}', style: T.cairo(s: 11.5, c: Colors.white54)),
          ])),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(fmtIqd((r['amount'] as num?) ?? 0), style: T.cairo(s: 13.5, w: FontWeight.w900, c: Colors.white)),
            Text(label, style: T.cairo(s: 11, w: FontWeight.w900, c: col)),
          ]),
        ]),
      ),
    );
  }
}

class ReceiptViewPage extends StatefulWidget {
  final Map<String, dynamic> r;
  const ReceiptViewPage({super.key, required this.r});
  @override State<ReceiptViewPage> createState() => _ReceiptViewPageState();
}

class _ReceiptViewPageState extends State<ReceiptViewPage> {
  final _key = GlobalKey();
  bool _busy = false;

  Future<void> _save() async {
    if (!Plat.isAndroid) { _adToast(context, 'التقط صورة للشاشة لحفظ الوصل'); return; }
    setState(() => _busy = true);
    try {
      final b = _key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      final img = await b!.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ImageByteFormat.png);
      final res = await const MethodChannel('totv_secure').invokeMethod<String>('saveImage',
          {'bytes': data!.buffer.asUint8List(), 'name': 'TOTV_${widget.r['no'] ?? 'receipt'}'});
      if (mounted) _adToast(context, res == 'ok' ? 'حُفظ الوصل في المعرض ✓ (Pictures/TOTV+)' : 'تعذّر الحفظ — التقط صورة للشاشة', err: res != 'ok');
    } catch (e) {
      if (mounted) _adToast(context, 'تعذّر الحفظ — التقط صورة للشاشة', err: true);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Directionality(textDirection: TextDirection.rtl, child: Scaffold(
    backgroundColor: const Color(0xFF0B0B0D),
    appBar: AppBar(backgroundColor: const Color(0xFF0B0B0D), foregroundColor: Colors.white, elevation: 0,
        title: Text('الوصل ${widget.r['no'] ?? ''}', style: T.cairo(s: 17, w: FontWeight.w900, c: Colors.white))),
    body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 30), children: [
      RepaintBoundary(key: _key, child: OfficialReceipt(r: widget.r)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black, minimumSize: const Size.fromHeight(48)),
          onPressed: _busy ? null : _save,
          icon: const Icon(Icons.download_rounded), label: Text('حفظ في المعرض', style: T.cairo(s: 14, w: FontWeight.w900, c: Colors.black)))),
        const SizedBox(width: 10),
        Expanded(child: OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white24), minimumSize: const Size.fromHeight(48)),
          onPressed: () { Clipboard.setData(ClipboardData(text: '${widget.r['no'] ?? ''}')); _adToast(context, 'نُسخ رقم الوصل'); },
          icon: const Icon(Icons.copy_rounded, size: 18), label: Text('نسخ الرقم', style: T.cairo(s: 14, w: FontWeight.w800, c: Colors.white)))),
      ]),
    ]),
  ));
}

/// الوصل نفسه — بطاقة بيضاء بتصميم رسمي (تُحفظ كصورة)
class OfficialReceipt extends StatelessWidget {
  final Map<String, dynamic> r;
  const OfficialReceipt({super.key, required this.r});

  static (String, Color) statusOf(String s) {
    switch (s) {
      case 'paid': return ('مدفوع', const Color(0xFF16A34A));
      case 'review': return ('قيد التحقق', const Color(0xFFD97706));
      case 'void': return ('ملغى', const Color(0xFFDC2626));
      case 'unpaid': return ('غير مدفوع', const Color(0xFF6B7280));
    }
    return ('قيد المعالجة', const Color(0xFFD97706));
  }

  @override
  Widget build(BuildContext context) {
    final (label, col) = statusOf('${r['status']}');
    final at = DateTime.tryParse('${r['at'] ?? ''}')?.toUtc().add(const Duration(hours: 3));
    final until = DateTime.tryParse('${r['until'] ?? ''}')?.toUtc().add(const Duration(hours: 3));
    String two(int v) => v.toString().padLeft(2, '0');
    final when = at == null ? '—' : '${at.year}/${two(at.month)}/${two(at.day)}  ${two(at.hour)}:${two(at.minute)}';
    const ink = Color(0xFF111827), dim = Color(0xFF6B7280), line = Color(0xFFE5E7EB);
    Widget row(String k, String v, {bool ltr = false, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 105, child: Text(k, style: T.cairo(s: 12.5, c: dim, w: FontWeight.w600))),
        Expanded(child: Text(v, textDirection: ltr ? TextDirection.ltr : null, textAlign: ltr ? TextAlign.right : TextAlign.start,
            style: T.cairo(s: 13, c: ink, w: bold ? FontWeight.w900 : FontWeight.w700))),
      ]),
    );
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          color: const Color(0xFF0B0B0D),
          child: Row(children: [
            Container(width: 42, height: 42, alignment: Alignment.center,
                decoration: BoxDecoration(shape: BoxShape.circle,
                    gradient: const LinearGradient(colors: [Color(0xFFFFD54F), Color(0xFFB8860B)])),
                child: Text('T+', style: T.cairo(s: 16, w: FontWeight.w900, c: Colors.black))),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('TOTV+', style: T.cairo(s: 18, w: FontWeight.w900, c: Colors.white)),
              Text('وصل رسمي', style: T.cairo(s: 12, c: Colors.white70)),
            ])),
            Text('${r['no'] ?? ''}', textDirection: TextDirection.ltr, style: T.cairo(s: 13, w: FontWeight.w900, c: C.gold)),
          ]),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(18, 14, 18, 6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('${r['title'] ?? ''}', style: T.cairo(s: 15.5, w: FontWeight.w900, c: ink))),
            Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(border: Border.all(color: col, width: 1.6), borderRadius: BorderRadius.circular(6)),
                child: Text(label, style: T.cairo(s: 12.5, w: FontWeight.w900, c: col))),
          ]),
          if ('${r['detail'] ?? ''}'.isNotEmpty) Text('${r['detail']}', style: T.cairo(s: 12, c: dim)),
          const SizedBox(height: 10),
          const Divider(color: line, height: 1),
          const SizedBox(height: 6),
          row('التاريخ', '$when (بغداد)', ltr: true),
          row('الاسم', '${r['name'] ?? ''}'.isEmpty ? '—' : '${r['name']}'),
          row('البريد', '${r['email'] ?? ''}', ltr: true),
          row('طريقة الدفع', '${r['method'] ?? ''}'.isEmpty ? '—' : '${r['method']}'),
          if ('${r['txn'] ?? ''}'.isNotEmpty) row('رقم العملية', '${r['txn']}', ltr: true),
          if (until != null) row('صالح حتى', '${until.year}/${two(until.month)}/${two(until.day)}', ltr: true),
          const SizedBox(height: 6),
          const Divider(color: line, height: 1),
          Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Row(children: [
            Text('المبلغ', style: T.cairo(s: 14, c: dim, w: FontWeight.w700)),
            const Spacer(),
            Text(fmtIqd((r['amount'] as num?) ?? 0), style: T.cairo(s: 22, w: FontWeight.w900, c: ink)),
          ])),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 18),
          color: const Color(0xFFF3F4F6),
          child: Text('هذا الوصل صادر إلكترونياً من تطبيق TOTV+ · totv.app\nللاستفسار تواصل معنا من داخل التطبيق مع ذكر رقم الوصل',
              textAlign: TextAlign.center, style: T.cairo(s: 10.5, c: dim, h: 1.6)),
        ),
      ]),
    );
  }
}
