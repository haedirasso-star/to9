part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  ★ v3.5 — الدفع بكارت الشحن (آسيا سيل وأي طريقة نوعها card)
//  المستخدم: رقم الكارت + صورة الكارت ⇐ دالة push في Supabase
//  (تتحقق من حساب Firebase، ترفع الصورة لمخزن خاص، وتكتب في card_payments)
//  ⇐ إشعار فوري بصوت الكاش لتطبيق الإدارة ⇐ قبول/رفض ⇐ إشعار للمستخدم.
//  لا مفاتيح سرية داخل التطبيق.
// ════════════════════════════════════════════════════════════════════
class CardPay {
  CardPay._();

  /// يعيد رقم الطلب (CARD-123)
  static Future<String> submit({
    required PayMethod method, required PayPlan plan, required String name, required String phone,
    required String card, required Uint8List photo, required String amount, String device = 'android',
  }) async {
    final r = await Engage.call('card_submit', {
      'device': device,
      'method_id': method.id,
      'method_name': method.liveLabel,
      'plan': plan.id,
      'plan_title': plan.title,
      if (plan.tier.isNotEmpty) 'tier': plan.tier,
      if (plan.days > 0) 'days': plan.days,
      'price': plan.price,
      'price_num': plan.priceNum,
      'amount': amount,
      'name': name,
      'phone': phone,
      'card': card,
      'country': UserCountry.code,
      'photo_b64': base64Encode(photo),
    });
    final id = '${r['order_id'] ?? r['id'] ?? ''}';
    if (id.isEmpty) throw EngageErr('لم يُستلم رقم الطلب — حاول مجدداً');
    return id.startsWith('CARD-') ? id : 'CARD-$id';
  }

  static Future<List<Map<String, dynamic>>> mine() async {
    final r = await Engage.call('card_mine');
    final l = r['rows'];
    if (l is! List) return const [];
    return [for (final e in l) if (e is Map) Map<String, dynamic>.from(e)];
  }
}

/// شريط طلبات الكروت في «تتبّع الطلبات» — يظهر فقط إن وُجدت طلبات
class CardOrdersStrip extends StatefulWidget {
  const CardOrdersStrip({super.key});
  @override State<CardOrdersStrip> createState() => _CardOrdersStripState();
}

class _CardOrdersStripState extends State<CardOrdersStrip> {
  List<Map<String, dynamic>> _rows = const [];

  @override
  void initState() {
    super.initState();
    if (AuthService.currentUser != null && kSupaReady) {
      CardPay.mine().then((v) { if (mounted) setState(() => _rows = v); }).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_rows.isEmpty) return const SizedBox.shrink();
    Color col(String s) => s == 'approved' ? C.green : s == 'rejected' ? Colors.redAccent : Colors.orange;
    String lab(String s) => s == 'approved' ? '✅ مفعّل' : s == 'rejected' ? '❌ مرفوض' : '⏳ قيد التحقق';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('طلبات الكروت', style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
          const SizedBox(height: 6),
          for (final r in _rows.take(5)) Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: const Color(0xFF141417), borderRadius: BorderRadius.circular(12),
                border: Border.all(color: col('${r['status']}').withOpacity(0.35))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.credit_card_rounded, color: C.gold, size: 18),
                const SizedBox(width: 8),
                Expanded(child: Text('${r['method_name'] ?? 'كارت'} · ${r['plan_title'] ?? ''}',
                    style: T.cairo(s: FS.sm, w: FontWeight.w800, c: Colors.white))),
                Text(lab('${r['status']}'), style: T.cairo(s: FS.sm, w: FontWeight.w800, c: col('${r['status']}'))),
              ]),
              const SizedBox(height: 4),
              Text('CARD-${r['id']}  ·  •••• ${r['card_last4'] ?? ''}', textDirection: TextDirection.ltr,
                  style: T.cairo(s: FS.xs, c: Colors.white54)),
              if ('${r['admin_note'] ?? ''}'.isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('ملاحظة الإدارة: ${r['admin_note']}', style: T.cairo(s: FS.sm, c: Colors.white70))),
            ]),
          ),
        ]),
      ),
    );
  }
}
