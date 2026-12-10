part of '../../main.dart';

// ════════════════════════════════════════════════════════════════
//  PROFILE PAGE — Netflix-style redesign
// ════════════════════════════════════════════════════════════════
class ProfilePage extends StatefulWidget {
  const ProfilePage();
  @override State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  // ════════════════════════════════════════════════════════════
  //  ★ v3 — صفحة «المزيد» بأسلوب TOD
  // ════════════════════════════════════════════════════════════
  bool _matchNotif = true;

  @override
  void initState() {
    super.initState();
    TvMode.load().then((_) { if (mounted) setState(() {}); });
    MatchNotifPref.get().then((v) { if (mounted) setState(() => _matchNotif = v); });
    Downloads.ensureLoaded();
    ChatInbox.load();
  }

  @override
  Widget build(BuildContext context) {
    if (kPlayer) return _playerMore(context);
    final user   = AuthService.currentUser;
    final isLog  = user != null;
    final isPaid = SubCompat.isPremium;
    final name   = (user?.displayName ?? '').trim().isNotEmpty
        ? user!.displayName!.trim() : (user?.email?.split('@').first ?? 'ضيف');
    final photo  = user?.photoURL ?? '';

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ListView(padding: EdgeInsets.zero, children: [
          // ── الملف الشخصي ────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 26, 22, 8),
            child: Row(children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(width: 78, height: 78, child: photo.isNotEmpty
                    ? CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _initialTile(name))
                    : _initialTile(name)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: T.cairo(s: 20, w: FontWeight.w800, c: Colors.white)),
                const SizedBox(height: 2),
                GestureDetector(
                  onTap: isLog ? () => _push(const _ProfileEditPage()) : null,
                  child: Text(isLog ? 'تعديل الملف الشخصي' : 'غير مسجّل',
                      style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w600)),
                ),
              ])),
            ]),
          ),

          // ── الاشتراك ────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 6),
            child: isPaid
                ? _paidCard(context)
                : Column(children: [
                    Text(isLog ? 'ليس لديك أي اشتراكات بعد' : 'سجّل الدخول للاشتراك والمشاهدة',
                        style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white)),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 54, width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: Colors.black,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                        onPressed: () => isLog
                            ? PayPlansSheet.show(context)
                            : Navigator.push(context, _fade(const FirebaseLoginPage())),
                        child: Text(isLog ? 'اشترك' : 'تسجيل الدخول',
                            style: T.cairo(s: 21, w: FontWeight.w900, c: Colors.black)),
                      ),
                    ),
                  ]),
          ),

          const SizedBox(height: 16),
          // ── القائمة ─────────────────────────────────────────
          Container(
            color: const Color(0xFF121214),
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
            child: Column(children: [
              // ★ v3.6: القائمة مقسّمة أقساماً واضحة
              // ★ v3.9.2: قائمة مرتبة — المحادثة أولاً ثم الحساب ثم المحتوى ثم الأرباح ثم الإعدادات
              _hdr('المحادثة والدعم'),
              ValueListenableBuilder<int>(
                valueListenable: ChatInbox.unread,
                builder: (_, n, __) => _row(Icons.forum_rounded, 'محادثة إدارة TOTV+',
                    badge: n > 0 ? '$n' : '', onTap: () => _push(const ChatPage())),
              ),
              _row(Icons.report_gmailerrorred_rounded, 'تقديم شكوى', onTap: () => ComplaintSheet.show(context)),
              _hdr('الاشتراك'),
              _row(Icons.workspace_premium_outlined, 'الباقات والاشتراك', onTap: () => PayPlansSheet.show(context)),
              _row(Icons.vpn_key_outlined, 'تفعيل بكود', onTap: () => RedeemCodeSheet.show(context)),
              if (isLog) ...[
                _row(Icons.devices_other_rounded, 'اشتراكي وأجهزتي', onTap: () => _push(const MySubPage())),
                _row(Icons.qr_code_scanner_rounded, 'ربط شاشة بالباركود', onTap: () => _push(const PairScanPage())),
                _row(Icons.track_changes_rounded, 'تتبّع طلب الاشتراك', onTap: () => _push(const OrderTrackingPage())),
                _row(Icons.receipt_long_rounded, 'وصولاتي', onTap: () => _push(const ReceiptsPage())),
              ],
              _hdr('المحتوى'),
              _row(Icons.download_rounded, 'قائمة التنزيلات',
                  badge: Downloads.all.isEmpty ? '' : '${Downloads.all.length}',
                  onTap: () => _push(const DownloadsPage())),
              _row(Icons.bookmark_border_rounded, 'قائمتي', onTap: () => _push(const MyListPage())),
              _hdr('اربح وأعلن'),
              _row(Icons.card_giftcard_rounded, 'ادعُ صديقك واربح ${Referral.days} يوماً', onTap: () => _push(const InvitePage())),
              _row(Icons.campaign_outlined, 'أعلن معنا', onTap: () => _push(const AdvertisePage())),
              if (isLog) StaffGate(child: _row(Icons.video_call_outlined, 'نشر ريلز', onTap: () => _push(const UploadReelsPage()))),
              _hdr('الحساب والإعدادات'),
              if (isLog) ...[
                _row(Icons.person_outline_rounded, 'حسابي', onTap: () => _push(const _ProfileEditPage())),
                _row(Icons.devices_rounded, 'الأجهزة المتصلة', onTap: () => _push(const _DevicesPage())),
              ],
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Icon(Icons.sports_soccer_rounded, color: Colors.white70, size: 24),
                  const SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('إشعارات المباريات', style: T.cairo(s: FS.lg, w: FontWeight.w700, c: Colors.white)),
                    Text('صافرة البداية عند انطلاق كل مباراة', style: T.cairo(s: FS.sm, c: Colors.white54)),
                  ])),
                  Switch(
                    value: _matchNotif,
                    activeColor: Colors.white, activeTrackColor: C.gold,
                    inactiveThumbColor: Colors.white, inactiveTrackColor: Colors.white24,
                    onChanged: (v) { Sound.hapticL(); setState(() => _matchNotif = v); MatchNotifPref.set(v); },
                  ),
                ]),
              ),
              // ★ v4.0: «وضع الشاشة» — عند تسجيل الخروج تفتح شاشة الباركود (للتلفاز والأجهزة بلا لوحة مفاتيح)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  const Icon(Icons.tv_rounded, color: Colors.white70, size: 24),
                  const SizedBox(width: 16),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('وضع الشاشة', style: T.cairo(s: FS.lg, w: FontWeight.w700, c: Colors.white)),
                    Text('تفعيل هذا الجهاز بمسح باركود من الهاتف', style: T.cairo(s: FS.sm, c: Colors.white54)),
                  ])),
                  Switch(
                    value: TvMode.on,
                    activeColor: Colors.white, activeTrackColor: C.gold,
                    inactiveThumbColor: Colors.white, inactiveTrackColor: Colors.white24,
                    onChanged: (v) { Sound.hapticL(); setState(() {}); TvMode.set(v).then((_) { if (mounted) setState(() {}); }); },
                  ),
                ]),
              ),
              _row(Icons.settings_outlined, 'الإعدادات', onTap: () => _push(const _SettingsPage())),
              _row(Icons.privacy_tip_outlined, 'سياسة الخصوصية', onTap: () => _push(const _PrivacyPolicyPage())),
              AdminAwareBuilder(builder: (isAdmin) => !isAdmin ? const SizedBox.shrink()
                  : _row(Icons.shield_outlined, 'مركز العمليات',
                      onTap: () => Navigator.of(context).pushNamed('/ops'))),
              if (isLog)
                _row(Icons.logout_rounded, 'تسجيل الخروج', onTap: _confirmLogout, last: true)
              else
                _row(Icons.login_rounded, 'تسجيل الدخول', last: true,
                    onTap: () => Navigator.push(context, _fade(const FirebaseLoginPage()))),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 18, 0, 120),
                child: Row(children: [
                  Expanded(child: Text('جميع الحقوق محفوظة © TOTV+ ${DateTime.now().year}',
                      style: T.cairo(s: FS.sm, c: Colors.white54))),
                  Text(AppVersion.version, textDirection: TextDirection.ltr,
                      style: T.cairo(s: FS.sm, c: Colors.white54)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  // ════════════════════════════════════════════════════════════
  //  ★ وضع المشغّل — نفس صفحة «المزيد» بلا حساب ولا اشتراك ولا دفع
  // ════════════════════════════════════════════════════════════
  Widget _playerMore(BuildContext context) {
    final host = Uri.tryParse(Sub.host)?.host ?? Sub.host;
    final counts = '${AppState.allLive.length} قناة · ${AppState.allMovies.length} فيلم · ${AppState.allSeries.length} مسلسل';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ListView(padding: EdgeInsets.zero, children: [
          Padding(
            padding: EdgeInsets.fromLTRB(22, MediaQuery.of(context).padding.top + 26, 22, 8),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(12),
                  child: SizedBox(width: 78, height: 78, child: _initialTile(host.isEmpty ? 'T' : host))),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(Sub.username, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr,
                    style: T.cairo(s: 20, w: FontWeight.w800, c: Colors.white)),
                const SizedBox(height: 2),
                Text(host, maxLines: 1, overflow: TextOverflow.ellipsis, textDirection: TextDirection.ltr,
                    style: T.cairo(s: FS.md, c: Colors.white60, w: FontWeight.w600)),
              ])),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: C.gold.withOpacity(0.06),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: C.gold.withOpacity(0.25))),
              child: Row(children: [
                const Icon(Icons.dns_rounded, color: C.gold, size: 18),
                const SizedBox(width: 10),
                Expanded(child: Text(counts, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: Colors.white70))),
                Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: C.green.withOpacity(0.16), borderRadius: BorderRadius.circular(R.sm)),
                    child: Text('متصل', style: T.cairo(s: FS.xs, w: FontWeight.w800, c: C.green))),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            color: const Color(0xFF121214),
            padding: const EdgeInsets.fromLTRB(22, 6, 22, 0),
            child: Column(children: [
              _hdr('المحتوى'),
              _row(Icons.download_rounded, 'قائمة التنزيلات',
                  badge: Downloads.all.isEmpty ? '' : '${Downloads.all.length}',
                  onTap: () => _push(const DownloadsPage())),
              _row(Icons.bookmark_border_rounded, 'قائمتي', onTap: () => _push(const MyListPage())),
              _row(Icons.refresh_rounded, 'تحديث المحتوى من السيرفر', onTap: () {
                ListCache.invalidate();
                unawaited(AppState.loadAll(force: true).then((_) => AppState.notifyContent()));
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                    content: Text('جارٍ التحديث…', style: T.cairo(s: FS.sm, c: Colors.black)),
                    backgroundColor: C.gold, behavior: SnackBarBehavior.floating));
              }),
              _hdr('الحساب والإعدادات'),
              _row(Icons.settings_outlined, 'الإعدادات', onTap: () => _push(const _SettingsPage())),
              _row(Icons.swap_horiz_rounded, 'تغيير الحساب', onTap: () => _confirmPlayerOut(context)),
              _hdr('حول'),
              _row(Icons.info_outline_rounded, 'ما هو TOTV Player؟', onTap: () => PlayerAbout.show(context)),
              _row(Icons.description_outlined, 'شروط الاستخدام', onTap: () => PlayerLegalPage.open(context, privacy: false)),
              _row(Icons.privacy_tip_outlined, 'سياسة الخصوصية', onTap: () => PlayerLegalPage.open(context, privacy: true)),
              _row(Icons.mail_outline_rounded, 'تواصل معنا', trailing: kPlayerSupportEmail,
                  onTap: () => launchUrl(Uri.parse('mailto:$kPlayerSupportEmail?subject=TOTV%20Player'))),
              _row(Icons.logout_rounded, 'تسجيل الخروج', onTap: () => _confirmPlayerOut(context), last: true),
              Padding(
                padding: const EdgeInsets.fromLTRB(0, 18, 0, 120),
                child: Row(children: [
                  Expanded(child: Text('TOTV Player © ${DateTime.now().year}',
                      style: T.cairo(s: FS.sm, c: Colors.white54))),
                  Text(AppVersion.version, textDirection: TextDirection.ltr,
                      style: T.cairo(s: FS.sm, c: Colors.white54)),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Future<void> _confirmPlayerOut(BuildContext context) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: const Color(0xFF121214),
        title: Text('تسجيل الخروج', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.white)),
        content: Text('سيُحذف هذا الحساب من الجهاز وتعود لشاشة إضافة الحساب.', style: T.cairo(s: FS.md, c: Colors.white70)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text('إلغاء', style: T.cairo(c: Colors.white60))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('خروج', style: T.cairo(c: C.red, w: FontWeight.w800))),
        ],
      ),
    ));
    if (ok == true && context.mounted) await PlayerAccount.signOut(context);
  }

  Widget _initialTile(String name) => Container(
    color: C.gold,
    alignment: Alignment.center,
    child: Text(name.isNotEmpty ? name.characters.first.toUpperCase() : '؟',
        style: T.cairo(s: 34, w: FontWeight.w900, c: Colors.black)),
  );

  Widget _hdr(String t) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 4),
    child: Align(alignment: AlignmentDirectional.centerStart,
        child: Text(t, style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold))),
  );

  Widget _row(IconData icon, String title,
      {String trailing = '', String badge = '', VoidCallback? onTap, bool last = false}) => InkWell(
    onTap: onTap == null ? null : () { Sound.hapticL(); onTap(); },
    child: Container(
      height: 58,
      decoration: BoxDecoration(border: last ? null
          : const Border(bottom: BorderSide(color: Color(0xFF2A2A2E), width: 1))),
      child: Row(children: [
        Icon(icon, color: Colors.white, size: 23),
        const SizedBox(width: 16),
        Expanded(child: Text(title, style: T.cairo(s: FS.lg, w: FontWeight.w600, c: Colors.white))),
        if (badge.isNotEmpty) Container(
          margin: const EdgeInsetsDirectional.only(end: 8),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
          decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(10)),
          child: Text(badge, style: T.cairo(s: FS.xs, w: FontWeight.w900, c: Colors.black)),
        ),
        if (trailing.isNotEmpty)
          Padding(padding: const EdgeInsetsDirectional.only(end: 8),
            child: Text(trailing, style: T.cairo(s: FS.md, c: Colors.white54))),
        const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white70, size: 16),
      ]),
    ),
  );

  void _supportSheet() {
    showModalBottomSheet(
      context: context, backgroundColor: const Color(0xFF141417),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('الدعم', style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.white)),
            const SizedBox(height: 8),
            // ★ v3.9.1: الدعم كله في محادثة التطبيق (المساعد الذكي يرد فوراً والفريق عند الحاجة)
            ListTile(
              leading: const Icon(Icons.forum_rounded, color: C.gold),
              title: Text('محادثة الدعم', style: T.cairo(s: FS.md, c: Colors.white, w: FontWeight.w700)),
              subtitle: Text('رد فوري من المساعد الذكي والفريق', style: T.cairo(s: FS.sm, c: Colors.white54)),
              onTap: () { Navigator.pop(ctx); _push(const ChatPage()); }),
            ListTile(
              leading: const TelegramLogo(size: 24),
              title: Text('تلجرام', style: T.cairo(s: FS.md, c: Colors.white, w: FontWeight.w700)),
              onTap: () { Navigator.pop(ctx); openTelegram(); }),
          ]),
        )),
      ),
    );
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: const Color(0xFF16161A),
      title: Text('تسجيل الخروج', style: T.cairo(s: FS.lg, w: FontWeight.w800)),
      content: Text('هل تريد تسجيل الخروج؟', style: T.cairo(s: FS.md, c: Colors.white70)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false),
            child: Text('إلغاء', style: T.cairo(s: FS.md, c: Colors.white60))),
        TextButton(onPressed: () => Navigator.pop(c, true),
            child: Text('خروج', style: T.cairo(s: FS.md, c: Colors.redAccent, w: FontWeight.w800))),
      ]));
    if (ok != true) return;
    await Sub.endSession();
    GuestSession.reset();
    await AuthService.signOut();
    unawaited(NotifService.bindUser());   // إلغاء قناة رسائل الحساب السابق
    unawaited(ChatInbox.clear());
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const FirebaseLoginPage()), (route) => false);
  }

  // ── Netflix-style Hero Header ──────────────────────────────
  Widget _buildHeroHeader(user, bool isPaid) {
    final name   = user?.displayName ?? user?.email?.split('@').first ?? 'ضيف';
    final photo  = user?.photoURL ?? '';
    final pColor = isPaid ? C.gold : C.textDim;
    final posters = <String>[];
    for (final m in AppState.allMovies.take(4)) {
      final u = m['stream_icon']?.toString() ?? m['cover']?.toString() ?? '';
      if (u.isNotEmpty) posters.add(u);
    }

    return Stack(children: [
      // خلفية بوسترات شفافة
      if (posters.isNotEmpty)
        SizedBox(height: 200,
          child: Row(children: posters.map((u) =>
            Expanded(child: CachedNetworkImage(imageUrl: u, fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(color: C.surface),
              placeholder: (_, __) => Container(color: C.surface)))).toList())),
      Container(height: 200, decoration: BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
          colors: [Colors.black.withOpacity(0.3), C.bg]))),
      // المحتوى
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 52, 20, 24),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          // صورة المستخدم
          Stack(clipBehavior: Clip.none, children: [
            Container(width: 72, height: 72,
              decoration: BoxDecoration(shape: BoxShape.circle,
                border: Border.all(color: pColor, width: 2.5),
                boxShadow: [BoxShadow(color: pColor.withOpacity(0.3), blurRadius: FS.lg)]),
              child: ClipOval(child: photo.isNotEmpty
                ? CachedNetworkImage(imageUrl: photo, fit: BoxFit.cover)
                : Container(color: C.surface,
                    child: Center(child: Text(name.isNotEmpty ? name[0].toUpperCase() : 'U',
                      style: TExtra.mont(s: FS.x2l, w: FontWeight.w900, c: pColor)))))),
            if (isPaid)
              Positioned(bottom: -2, right: -2,
                child: Container(width: 22, height: 22,
                  decoration: BoxDecoration(color: C.gold, shape: BoxShape.circle,
                    border: Border.all(color: C.bg, width: 2)),
                  child: const Icon(Icons.workspace_premium_rounded, size: 12, color: Colors.black))),
          ]),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(name, style: T.cairo(s: FS.lg, w: FontWeight.w900),
                maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
            _planBadge(isPaid),
          ])),
          if (user != null)
            IconButton(icon: Icon(Icons.notifications_outlined,
                color: Colors.white.withOpacity(0.4)), onPressed: () {}),
        ]),
      ),
    ]);
  }

  Widget _planBadge(bool isPaid) {
    if (isPaid) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [C.gold.withOpacity(0.25), C.gold.withOpacity(0.1)]),
          borderRadius: BorderRadius.circular(R.xl),
          border: Border.all(color: C.gold.withOpacity(0.5))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.workspace_premium_rounded, size: 12, color: C.gold),
          const SizedBox(width: 5),
          Text('TOTV+ Premium', style: TExtra.mont(s: FS.sm, c: C.gold, w: FontWeight.w700)),
        ]));
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(R.xl),
        border: Border.all(color: Colors.white.withOpacity(0.15))),
      child: Text('مجاني', style: TExtra.mont(s: FS.sm, c: Colors.white54, w: FontWeight.w600)));
  }

  Widget _buildSubscriptionCard(BuildContext ctx, user, bool isPaid) {
    if (isPaid) return _paidCard(ctx);
    if (user != null) return _freeCard(ctx);
    return const SizedBox.shrink();
  }

  Widget _paidCard(BuildContext ctx) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [C.goldBg, C.surface],
          begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(R.xl),
        border: Border.all(color: C.gold.withOpacity(0.35), width: 1.2),
        boxShadow: [BoxShadow(color: C.gold.withOpacity(0.12), blurRadius: 24, spreadRadius: 1)]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          // أيقونة التطبيق بإطار ذهبي لامع
          Container(width: 54, height: 54,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: C.gold, width: 2),
              boxShadow: [
                BoxShadow(color: C.gold.withOpacity(0.55), blurRadius: 16, spreadRadius: 1),
                BoxShadow(color: C.gold.withOpacity(0.22), blurRadius: 30, spreadRadius: 4),
              ]),
            child: ClipOval(child: Padding(
              padding: const EdgeInsets.all(2),
              child: Image.asset('assets/images/logo.png', fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  color: C.gold.withOpacity(0.15),
                  child: const Icon(Icons.workspace_premium_rounded, color: C.gold, size: 26))))) ),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('TOTV+', textDirection: TextDirection.ltr, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: C.gold)),
              const SizedBox(width: 7),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFFE27A), C.gold]),
                  borderRadius: BorderRadius.circular(R.pill)),
                child: Text('PREMIUM',
                    style: T.cairo(s: FS.xs, w: FontWeight.w900, c: Colors.black, ls: 0.5))),
            ]),
            const SizedBox(height: 5),
            Row(children: [
              const Icon(Icons.check_circle_rounded, color: C.green, size: 13),
              const SizedBox(width: 4),
              Text('نشط', style: T.caption(c: C.green)),
            ]),
          ])),
        ]),
        const SizedBox(height: 18),
        Wrap(spacing: 8, runSpacing: 7, children: [
          _chip('∞ مشاهدة'), _chip('4K جودة'), _chip('كل القنوات'), _chip('بلا إعلانات'),
        ]),
        const SizedBox(height: 16),
        // زر واتساب — الدعم الفني
        GestureDetector(
          onTap: _openSupport,
          child: Container(width: double.infinity, height: 48,
            decoration: BoxDecoration(
              color: const Color(0x1A25D366),
              borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: const Color(0x4D25D366))),
            child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.headset_mic_rounded, color: Color(0xFF25D366), size: 18),
              const SizedBox(width: 8),
              Text('الدعم الفني (محادثة)',
                style: T.cairo(s: FS.sm, w: FontWeight.w700, c: const Color(0xFF25D366))),
            ])))),
      ]));
  }

  Widget _serverChip(String label, String value, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(R.xl),
      border: Border.all(color: color.withOpacity(0.3))),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      Text(label, style: T.caption(c: CC.textSec)),
      const SizedBox(width: 4),
      Text(value, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: color)),
    ]));

  Widget _freeCard(BuildContext ctx) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md),
      border: Border.all(color: Colors.white.withOpacity(0.07))),
    child: Column(children: [
      Row(children: [
        Container(width: 38, height: 38, decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), shape: BoxShape.circle),
          child: const Icon(Icons.lock_open_rounded, color: C.textDim, size: 18)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('الباقة المجانية', style: T.cairo(s: FS.md, w: FontWeight.w700)),
          Text('ساعة مشاهدة يومياً', style: T.caption(c: CC.textSec)),
        ])),
      ]),
      const SizedBox(height: 14),
      _compRow('مدة المشاهدة', '60 دقيقة/يوم', '∞ غير محدودة'),
      _compRow('الجودة', 'HD', 'FHD / 4K'),
      _compRow('القنوات', 'محدودة', 'جميع القنوات'),
      const SizedBox(height: 14),
      GestureDetector(
        onTap: () => PayPlansSheet.show(context),
        child: Container(width: double.infinity, height: 46,
          decoration: BoxDecoration(gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md),
            boxShadow: [BoxShadow(color: C.gold.withOpacity(0.2), blurRadius: FS.sm, offset: const Offset(0,4))]),
          child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.workspace_premium_rounded, color: Colors.black, size: 16),
            const SizedBox(width: 8),
            Text('ترقية للـ Premium', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black)),
          ])))),
      const SizedBox(height: 10),
      // ★ تفعيل فوري بكود الاشتراك
      const RedeemCodeButton(compact: true),
      const SizedBox(height: 12),
      // ★ بطاقة تلجرام الزجاجية
      const TelegramGlassCard(),
    ]));

  Widget _dateInfo(String l, String v, {bool highlight = false}) => Column(children: [
    Text(l, style: T.caption(c: CC.textSec), textAlign: TextAlign.center),
    const SizedBox(height: 3),
    Text(v, style: T.cairo(s: FS.sm, w: FontWeight.w700, c: highlight ? C.gold : Colors.white),
        textAlign: TextAlign.center),
  ]);

  Widget _chip(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: C.gold.withOpacity(0.08), borderRadius: BorderRadius.circular(R.xl),
      border: Border.all(color: C.gold.withOpacity(0.2))),
    child: Text(t, style: T.caption(c: C.gold)));

  Widget _compRow(String l, String free, String paid) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Row(children: [
      Expanded(flex: 2, child: Text(l, style: T.caption(c: CC.textSec))),
      Expanded(child: Text(free, style: T.caption(c: Colors.white30), textAlign: TextAlign.center)),
      Expanded(child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.check_circle_rounded, color: C.gold, size: 11),
        const SizedBox(width: 4),
        Text(paid, style: T.caption(c: C.gold)),
      ])),
    ]));

  Widget _guestCard(BuildContext ctx) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md),
      border: Border.all(color: Colors.white.withOpacity(0.07))),
    child: Column(children: [
      Container(width: 56, height: 56,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.06), shape: BoxShape.circle),
        child: Icon(Icons.person_outline_rounded, size: 28, color: C.textDim.withOpacity(0.24))),
      const SizedBox(height: 12),
      Text('تسجيل الدخول', style: T.cairo(s: FS.lg, w: FontWeight.w700)),
      const SizedBox(height: 4),
      Text('احصل على ساعة مشاهدة مجانية يومياً',
          style: T.caption(c: C.grey), textAlign: TextAlign.center),
      const SizedBox(height: 16),
      GestureDetector(
        onTap: () => Navigator.push(ctx, PageRouteBuilder(
          pageBuilder: (_, __, ___) => const FirebaseLoginPage(),
          transitionDuration: const Duration(milliseconds: 280),
          transitionsBuilder: (_, a, __, c) => SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: c))),
        child: Container(height: 46, decoration: BoxDecoration(gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md)),
          child: Center(child: Text('تسجيل الدخول مجاناً',
              style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.black))))),
    ]));

  Widget _sectionLabel(String t) => Padding(
    padding: const EdgeInsets.only(right: 2, bottom: 0),
    child: Row(children: [
      Container(width: 3, height: 14, decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(R.tiny))),
      const SizedBox(width: 8),
      Text(t, style: T.caption(c: C.textDim).copyWith(letterSpacing: 0.8, fontWeight: FontWeight.w700)),
    ]));

  Widget _menuGroup(List<Widget> items) => Container(
    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md),
      border: Border.all(color: Colors.white.withOpacity(0.06))),
    child: Column(children: List.generate(items.length, (i) => Column(children: [
      items[i],
      if (i < items.length - 1) Divider(height: 1, indent: 52, color: Colors.white.withOpacity(0.05)),
    ]))));

  Widget _menuRow(IconData icon, String title, String sub, VoidCallback onTap) =>
    GestureDetector(onTap: () { Sound.hapticL(); onTap(); }, behavior: HitTestBehavior.opaque,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(children: [
          Container(width: 36, height: 36,
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: Colors.white.withOpacity(0.06))),
            child: Icon(icon, size: 17, color: C.gold)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: T.cairo(s: FS.md, w: FontWeight.w600)),
            if (sub.isNotEmpty) Text(sub, style: T.caption(c: C.grey), maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
          Icon(Icons.arrow_back_ios_rounded, size: 12, color: Colors.white.withOpacity(0.2)),
        ])));

  Widget _loginBtn(BuildContext ctx) => GestureDetector(
    onTap: () => Navigator.push(ctx, PageRouteBuilder(
      pageBuilder: (_, __, ___) => const FirebaseLoginPage(),
      transitionDuration: const Duration(milliseconds: 280),
      transitionsBuilder: (_, a, __, c) => SlideTransition(
        position: Tween<Offset>(begin: const Offset(1,0), end: Offset.zero)
            .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: c))),
    child: Container(height: 50,
      decoration: BoxDecoration(gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md)),
      child: Center(child: Text('تسجيل الدخول',
          style: T.cairo(s: FS.lg, w: FontWeight.w800, c: Colors.black)))));

  Widget _logoutBtn() => GestureDetector(
    onTap: () async {
      final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
        backgroundColor: C.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
        title: Text('تسجيل الخروج', style: T.cairo(s: FS.lg, w: FontWeight.w700)),
        content: Text('هل تريد تسجيل الخروج؟', style: T.body()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false),
              child: Text('إلغاء', style: T.cairo(s: FS.md, c: C.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.sm))),
            onPressed: () => Navigator.pop(context, true),
            child: Text('خروج', style: T.cairo(s: FS.md, c: C.textPri, w: FontWeight.w700))),
        ]));
      if (ok == true) {
        // ★ إنهاء الجلسة فقط — الاشتراك يبقى محفوظاً في Firestore
        //   ويُستعاد كاملاً بمجرد إعادة تسجيل الدخول بنفس الحساب.
        await Sub.endSession();
        GuestSession.reset();
        await AuthService.signOut();          // خروج فعلي من الحساب
        if (!mounted) return;
        // العودة فوراً لشاشة تسجيل الدخول الجديدة وإزالة كل ما قبلها
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const FirebaseLoginPage()),
          (route) => false,
        );
      }
    },
    child: Container(height: 48,
      decoration: BoxDecoration(color: Colors.red.withOpacity(0.07),
        borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: Colors.red.withOpacity(0.2))),
      child: Center(child: Text('تسجيل الخروج',
          style: T.cairo(s: FS.md, w: FontWeight.w600, c: Colors.redAccent)))));

  void _push(Widget p) => Navigator.push(context, PageRouteBuilder(
    pageBuilder: (_, __, ___) => p,
    transitionDuration: const Duration(milliseconds: 280),
    transitionsBuilder: (_, a, __, c) => SlideTransition(
      position: Tween<Offset>(begin: const Offset(1,0), end: Offset.zero)
          .animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)), child: c)));
  void _openUrl(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  void _openSupport() {
    final wa = RC.whatsapp;
    final url = wa.isNotEmpty ? 'https://wa.me/${wa.replaceAll('+','')}' : RC.telegram;
    if (url.isNotEmpty) _openUrl(url);
  }
  String _fmtDate(DateTime? d) {
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2,'0')}/${d.month.toString().padLeft(2,'0')}/${d.year}';
  }
}


// ════════════════════════════════════════════════════════════════
//  PURCHASE PLANS BUTTON — زر واحد يفتح sheet الخطط
// ════════════════════════════════════════════════════════════════

// ════════════════════════════════════════════════════════════════
//  PURCHASE PLANS BUTTON
// ════════════════════════════════════════════════════════════════
class _PurchasePlansButton extends StatelessWidget {
  final String buyUrl;
  const _PurchasePlansButton({required this.buyUrl});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () { Sound.hapticM(); _showPlans(context); },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(R.xl),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [C.gold.withOpacity(0.16), C.gold.withOpacity(0.04)],
                begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(R.xl),
              border: Border.all(color: C.gold.withOpacity(0.45), width: 1),
              boxShadow: [BoxShadow(color: C.gold.withOpacity(0.1), blurRadius: 24)]),
            child: Row(children: [
              // Icon container
              Container(
                width: 48, height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [C.gold.withOpacity(0.25), C.gold.withOpacity(0.08)]),
                  shape: BoxShape.circle,
                  border: Border.all(color: C.gold.withOpacity(0.4))),
                child: const Center(
                    child: Icon(Icons.workspace_premium_rounded, color: C.gold, size: 22))),
              const SizedBox(width: 14),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('خطط الاشتراك TOTV+',
                    style: T.cairo(s: FS.md, w: FontWeight.w900)),
                const SizedBox(height: 3),
                Text('شهري • 3 أشهر • سنوي — اضغط لعرض الخطط',
                    style: T.caption(c: CC.textSec)),
              ])),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                    gradient: C.playGrad, borderRadius: BorderRadius.circular(R.md),
                    boxShadow: [BoxShadow(color: C.gold.withOpacity(0.3), blurRadius: 10)]),
                child: Text('اشترك', style: T.cairo(s: FS.sm, w: FontWeight.w900, c: Colors.black))),
            ])),
        ),
      ),
    );
  }

  void _showPlans(BuildContext ctx) {
    PayPlansSheet.show(ctx); // التصميم الموحّد الوحيد
  }
}

// ════════════════════════════════════════════════════════════════
//  PLANS SHEET — اختيار الباقة
// ════════════════════════════════════════════════════════════════
class _PlansSheet extends StatelessWidget {
  final String buyUrl;
  const _PlansSheet({required this.buyUrl});

  static const _plans = [
    {'id':'monthly',   'title':'شهري',   'price':'5,000',  'priceNum':5000,
     'period':'/شهر',    'devices':1, 'badge':'الأكثر شيوعاً', 'accent':0xFFFFD740},
    {'id':'quarterly', 'title':'3 أشهر','price':'13,000', 'priceNum':13000,
     'period':'/3 أشهر', 'devices':2, 'badge':'وفّر 13%',       'accent':0xFF00D2FF},
    {'id':'yearly',    'title':'سنوي',   'price':'45,000', 'priceNum':45000,
     'period':'/سنة',    'devices':2, 'badge':'أفضل قيمة',      'accent':0xFFFF6B35},
  ];

  List<String> _posters() {
    final all = <String>[];
    for (final m in [...AppState.allMovies.take(4), ...AppState.allSeries.take(4)]) {
      final u = m['stream_icon']?.toString() ?? m['cover']?.toString() ?? '';
      if (u.isNotEmpty) all.add(u);
    }
    return all.take(6).toList();
  }

  @override
  Widget build(BuildContext context) {
    final posters = _posters();
    return DraggableScrollableSheet(
      initialChildSize: 0.90, minChildSize: 0.5, maxChildSize: 0.96,
      builder: (_, sc) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF0C0C0F),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(children: [
              // ── Handle ────────────────────────────────────────
              Center(child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 4),
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.white12, borderRadius: BorderRadius.circular(R.tiny)))),

              // ── Hero BG (بوسترات) ─────────────────────────────
              Stack(children: [
                if (posters.isNotEmpty)
                  SizedBox(height: 130,
                    child: Row(children: posters.map((u) => Expanded(
                      child: CachedNetworkImage(
                        imageUrl: u, fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => Container(color: C.card),
                        placeholder: (_, __) => Container(color: C.card)))).toList()))
                else
                  Container(height: 130, color: C.card),
                // Gradient overlay
                Container(height: 130,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Color(0x88000000), Color(0xFF0C0C0F)]))),
                // Title
                Positioned(bottom: 12, right: 20, left: 20, child: Row(children: [
                  ShaderMask(
                    shaderCallback: (b) => const LinearGradient(
                        colors: [C.gold, C.imdb, C.goldDim]).createShader(b),
                    blendMode: BlendMode.srcIn,
                    child: Text('TOTV+',
          textDirection: TextDirection.ltr,
                        style: GoogleFonts.cinzelDecorative(
                            fontSize: 20, fontWeight: FontWeight.w900, color: Colors.white))),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: C.gold.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(R.xl),
                      border: Border.all(color: C.gold.withOpacity(0.4))),
                    child: Text('Premium', style: T.cairo(s: FS.xs, c: C.gold, w: FontWeight.w700))),
                  const Spacer(),
                  Text('اختر خطتك', style: T.cairo(s: FS.lg, w: FontWeight.w900)),
                ])),
              ]),

              // ── Plans list ────────────────────────────────────
              Expanded(child: ListView(controller: sc,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  ..._plans.map((plan) => _PlanCard(
                    plan: plan,
                    onTap: (p) {
                      Navigator.pop(context);
                      _openPayment(context, p, buyUrl);
                    },
                  )),
                  const SizedBox(height: 8),
                  // Features box
                  ClipRRect(
                    borderRadius: BorderRadius.circular(R.md),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(R.md),
                          border: Border.all(color: Colors.white.withOpacity(0.08))),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('كل الخطط تشمل:',
                              style: T.cairo(s: FS.sm, w: FontWeight.w800, c: C.gold)),
                          const SizedBox(height: 10),
                          ...[
                            (Icons.live_tv_rounded,         'جميع القنوات والأفلام والمسلسلات'),
                            (Icons.hd_rounded,              'SD / HD / FHD / 4K'),
                            (Icons.psychology_rounded,      'ذكاء اصطناعي لاختيار المحتوى'),
                            (Icons.block_rounded,           'بدون إعلانات — دعم فني 24/7'),
                          ].map((f) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Row(children: [
                              Icon(f.$1, color: C.gold, size: 15),
                              const SizedBox(width: 10),
                              Text(f.$2, style: T.cairo(s: FS.sm, c: Colors.white70)),
                            ]))),
                        ]),
                      ),
                    ),
                  ),
                ])),
            ]),
          ),
        ),
      ),
    );
  }

  static void _openPayment(BuildContext ctx, Map plan, String buyUrl) {
    showModalBottomSheet(
      context: ctx, isScrollControlled: true,
      backgroundColor: Colors.transparent, useSafeArea: true,
      builder: (_) => _PaymentSheet(plan: plan, buyUrl: buyUrl));
  }
}

// ════════════════════════════════════════════════════════════════
//  PLAN CARD
// ════════════════════════════════════════════════════════════════
class _PlanCard extends StatelessWidget {
  final Map plan;
  final void Function(Map) onTap;
  const _PlanCard({required this.plan, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color   = Color(plan['accent'] as int);
    final popular = plan['id'] == 'monthly';
    return GestureDetector(
      onTap: () { Sound.hapticM(); onTap(plan); },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(R.md),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: popular
                      ? [color.withOpacity(0.12), color.withOpacity(0.04)]
                      : [Colors.white.withOpacity(0.07), Colors.white.withOpacity(0.02)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(
                    color: color.withOpacity(popular ? 0.55 : 0.2),
                    width: popular ? 1.5 : 0.8),
                boxShadow: popular
                    ? [BoxShadow(color: color.withOpacity(0.12), blurRadius: 20)]
                    : null),
              child: Row(children: [
                // Color dot + title box
                Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(R.md),
                    border: Border.all(color: color.withOpacity(0.3), width: 0.8)),
                  child: Center(child: Text(plan['title'] as String,
                    style: T.cairo(s: FS.sm, w: FontWeight.w900, c: color),
                    textAlign: TextAlign.center))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('اشتراك ${plan['title']}',
                        style: T.cairo(s: FS.md, w: FontWeight.w800)),
                    const SizedBox(width: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(R.sm),
                        border: Border.all(color: color.withOpacity(0.35))),
                      child: Text(plan['badge'] as String,
                          style: T.cairo(s: 9, c: color, w: FontWeight.w700))),
                  ]),
                  const SizedBox(height: 3),
                  Text(
                    '${plan['devices']} ${plan['devices'] == 1 ? "جهاز" : "جهازان"} • كل الأجهزة',
                    style: T.caption(c: CC.textSec)),
                ])),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  ShaderMask(
                    shaderCallback: (r) => LinearGradient(
                        colors: [color, color.withOpacity(0.7)]).createShader(r),
                    child: Text(plan['price'] as String,
                        style: T.cairo(s: FS.lg, w: FontWeight.w900, c: C.textPri))),
                  Text('د.ع${plan['period']}',
                      style: T.cairo(s: FS.xs, c: color.withOpacity(0.8))),
                ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  PAYMENT SHEET — نظام الدفع المتقدم مع الصور الرسمية
// ════════════════════════════════════════════════════════════════
class _PaymentSheet extends StatefulWidget {
  final Map    plan;
  final String buyUrl;
  const _PaymentSheet({required this.plan, required this.buyUrl});
  @override State<_PaymentSheet> createState() => _PaymentSheetState();
}

class _PaymentSheetState extends State<_PaymentSheet>
    with SingleTickerProviderStateMixin {

  int     _step   = 0;   // 0=method  1=details  2=success
  String? _method;

  // ── Payment info ─────────────────────────────────────────────
  static const _fibNum   = '07714415816';
  static const _zainNum  = '07714415816';
  static const _qiNum    = '7065169257';
  static const _fibName  = 'حيدر عصام';
  static const _qiName   = 'حيدر عصام';

  static const _tgBotToken = '7929309914:AAGsv_xZFX1I-KvFQUd8_xtGAeubH2YiReE';
  static const _tgChatId   = '1418184484';

  final _nameCtrl  = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool   _busy = false;
  String _err  = '';

  late final AnimationController _successCtrl;
  late final Animation<double>   _successScale;

  @override
  void initState() {
    super.initState();
    _successCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 600));
    _successScale = CurvedAnimation(parent: _successCtrl, curve: Curves.elasticOut);
  }

  @override
  void dispose() {
    _nameCtrl.dispose(); _phoneCtrl.dispose();
    _successCtrl.dispose();
    super.dispose();
  }

  Color get _ac => Color(widget.plan['accent'] as int);

  // ── Payment methods data ──────────────────────────────────────
  static const _methods = [
    {
      'id':     'fib',
      'label':  'FIB',
      'asset':  'assets/payment/fib.png',
      'num':    _fibNum,
      'name':   _fibName,
      'sub':    'First Iraqi Bank — تحويل بنكي فوري',
      'badge':  'الأسرع',
      'color':  0xFF00C9A7,
      'bg':     0xFF0B2C2E,
    },
    {
      'id':     'zain',
      'label':  'Zain Cash',
      'asset':  'assets/payment/zain.png',
      'num':    _zainNum,
      'name':   null,
      'sub':    'زين كاش — محفظة إلكترونية',
      'badge':  'شائع',
      'color':  0xFFFFFFFF,
      'bg':     0xFF111111,
    },
    {
      'id':     'qi',
      'label':  'Qi Card',
      'asset':  'assets/payment/qi.png',
      'num':    _qiNum,
      'name':   _qiName,
      'sub':    'بطاقة كي — تحويل إلكتروني',
      'badge':  null,
      'color':  0xFFFFD800,
      'bg':     0xFF1A1600,
    },
    {
      'id':     'website',
      'label':  'الموقع الإلكتروني',
      'asset':  null,
      'num':    null,
      'name':   null,
      'sub':    'ادفع مباشرة عبر موقعنا الرسمي',
      'badge':  'آمن 🔒',
      'color':  0xFF4CAF50,
      'bg':     0xFF0A1F0A,
    },
  ];

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: _step == 2 ? 0.75 : 0.88,
      minChildSize: 0.4, maxChildSize: 0.96,
      builder: (_, sc) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF0C0C0F),
              borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
            child: Column(children: [
              // Handle
              Center(child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 2),
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.white12, borderRadius: BorderRadius.circular(R.tiny)))),
              // Header
              _buildHeader(),
              // Body
              Expanded(child: SingleChildScrollView(
                controller: sc,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (child, a) => FadeTransition(opacity: a,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0), end: Offset.zero)
                        .animate(CurvedAnimation(parent: a, curve: Curves.easeOut)),
                      child: child)),
                  child: _step == 0
                      ? _buildStep0()
                      : _step == 1 ? _buildStep1() : _buildStep2(),
                ))),
            ]),
          ),
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────────────────────────
  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
    child: Row(children: [
      GestureDetector(
        onTap: () {
          if (_step > 0 && _step < 2) {
            setState(() { _step--; _method = null; _err = ''; });
          } else {
            Navigator.pop(context);
          }
        },
        child: Container(width: 36, height: 36,
          decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.1))),
          child: const Center(child: Icon(Icons.arrow_back_ios_rounded,
              size: 14, color: Colors.white54)))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_step == 2 ? 'تم إرسال الطلب 🎉' : 'إتمام الشراء',
            style: T.cairo(s: FS.lg, w: FontWeight.w900)),
        Text('اشتراك ${widget.plan['title']} — ${widget.plan['price']} د.ع',
            style: T.caption(c: _ac)),
      ])),
      // Step indicator
      if (_step < 2)
        Row(children: List.generate(3, (i) => AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          width: i == _step ? 22 : 6, height: 6,
          margin: const EdgeInsets.only(left: 4),
          decoration: BoxDecoration(
            color: i == _step ? _ac : i < _step ? _ac.withOpacity(0.4) : Colors.white12,
            borderRadius: BorderRadius.circular(R.tiny))))),
    ]));

  // ════════════════════════════════════════════════════════════════
  //  STEP 0 — اختيار طريقة الدفع
  // ════════════════════════════════════════════════════════════════
  Widget _buildStep0() => Column(key: const ValueKey('s0'),
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Text('اختر طريقة الدفع',
        style: T.cairo(s: FS.lg, w: FontWeight.w900)),
    const SizedBox(height: 4),
    Text('حوّل المبلغ واحصل على تفاصيل الدفع',
        style: T.caption(c: CC.textSec)),
    const SizedBox(height: 18),

    // ── المبلغ المطلوب ────────────────────────────────────────
    Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [_ac.withOpacity(0.12), _ac.withOpacity(0.03)],
            begin: Alignment.topRight, end: Alignment.bottomLeft),
        borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: _ac.withOpacity(0.3))),
      child: Row(children: [
        Icon(Icons.payments_rounded, color: _ac, size: 20),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('المبلغ المطلوب', style: T.caption(c: CC.textSec)),
          Text('${widget.plan['price']} د.ع',
              style: T.cairo(s: FS.xl, w: FontWeight.w900, c: _ac)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: _ac.withOpacity(0.12),
            borderRadius: BorderRadius.circular(R.xl),
            border: Border.all(color: _ac.withOpacity(0.3))),
          child: Text(widget.plan['period'] as String,
              style: T.cairo(s: FS.xs, c: _ac, w: FontWeight.w700))),
      ]),
    ),
    const SizedBox(height: 20),

    // ── طرق الدفع ─────────────────────────────────────────────
    ..._methods.map((m) => _MethodCard(method: m, onTap: () {
      Sound.hapticL();
      final id = m['id'] as String;
      if (id == 'website') {
        Navigator.pop(context);
        final url = widget.buyUrl.isNotEmpty
            ? '${widget.buyUrl}?plan=${widget.plan['id']}'
            : 'https://payment-totv.vercel.app/?plan=${widget.plan['id']}';
        launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
        return;
      }
      setState(() { _method = id; _step = 1; });
    })),
  ]);

  // ════════════════════════════════════════════════════════════════
  //  STEP 1 — تفاصيل الدفع
  // ════════════════════════════════════════════════════════════════
  Widget _buildStep1() {
    final m = _methods.firstWhere((e) => e['id'] == _method);
    final color    = Color(m['color'] as int);
    final bg       = Color(m['bg'] as int);
    final num      = m['num'] as String?;
    final name     = m['name'] as String?;
    final asset    = m['asset'] as String?;
    final label    = m['label'] as String;

    return Column(key: const ValueKey('s1'),
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [

      // ── بطاقة الدفع الرئيسية ─────────────────────────────────
      ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: bg.withOpacity(0.85),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: color.withOpacity(0.3), width: 1)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [

              // Logo + Title
              Row(children: [
                if (asset != null)
                  Container(
                    width: 80, height: 44,
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(R.sm)),
                    child: Image.asset(asset, fit: BoxFit.contain))
                else
                  Container(
                    width: 80, height: 44,
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(R.sm),
                      border: Border.all(color: color.withOpacity(0.3))),
                    child: Icon(Icons.language_rounded, color: color, size: 22)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: color)),
                  Text('حوّل المبلغ إلى الرقم أدناه',
                      style: T.caption(c: Colors.white38)),
                ])),
                // المبلغ
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Text('${widget.plan['price']}',
                      style: T.cairo(s: FS.xl, w: FontWeight.w900, c: color)),
                  Text('د.ع', style: T.caption(c: color.withOpacity(0.7))),
                ]),
              ]),

              const SizedBox(height: 20),
              Container(height: 0.5, color: color.withOpacity(0.2)),
              const SizedBox(height: 16),

              // رقم الحساب — قابل للنسخ
              if (num != null) ...[
                Text('رقم الحساب', style: T.caption(c: Colors.white38)),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _copyToClipboard(context, num, 'رقم الحساب'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(R.md),
                      border: Border.all(color: color.withOpacity(0.3))),
                    child: Row(children: [
                      Expanded(child: Text(num,
                        style: T.cairo(s: FS.xl, w: FontWeight.w900, c: Colors.white)
                            .copyWith(letterSpacing: 2))),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                              colors: [color.withOpacity(0.2), color.withOpacity(0.08)]),
                          borderRadius: BorderRadius.circular(R.sm),
                          border: Border.all(color: color.withOpacity(0.4))),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          Icon(Icons.copy_rounded, size: 14, color: color),
                          const SizedBox(width: 5),
                          Text('نسخ', style: T.cairo(s: FS.sm, c: color, w: FontWeight.w700)),
                        ])),
                    ])),
                ),
                const SizedBox(height: 12),
              ],

              // اسم المستلم
              if (name != null) ...[
                Text('اسم المستلم', style: T.caption(c: Colors.white38)),
                const SizedBox(height: 6),
                GestureDetector(
                  onTap: () => _copyToClipboard(context, name, 'اسم المستلم'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.05),
                      borderRadius: BorderRadius.circular(R.md),
                      border: Border.all(color: color.withOpacity(0.2))),
                    child: Row(children: [
                      Icon(Icons.person_outline_rounded, color: color, size: 18),
                      const SizedBox(width: 10),
                      Expanded(child: Text(name,
                          style: T.cairo(s: FS.md, w: FontWeight.w700, c: Colors.white))),
                      Icon(Icons.copy_rounded, size: 14, color: color.withOpacity(0.5)),
                    ])),
                ),
                const SizedBox(height: 12),
              ],

              // تحذير مهم
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(R.sm),
                  border: Border.all(color: Colors.amber.withOpacity(0.2))),
                child: Row(children: [
                  const Icon(Icons.info_outline_rounded, color: Colors.amber, size: 15),
                  const SizedBox(width: 8),
                  Expanded(child: Text('حوّل المبلغ كاملاً ثم أرسل بياناتك أدناه لتفعيل الاشتراك',
                      style: T.cairo(s: FS.sm, c: Colors.amber.withOpacity(0.9)))),
                ]),
              ),
            ]),
          ),
        ),
      ),

      const SizedBox(height: 24),

      // ── بياناتك ──────────────────────────────────────────────
      Text('بياناتك', style: T.cairo(s: FS.lg, w: FontWeight.w900)),
      const SizedBox(height: 4),
      Text('سيتواصل معك فريق الدعم لتفعيل اشتراكك',
          style: T.caption(c: CC.textSec)),
      const SizedBox(height: 14),

      _GlassInput(ctrl: _nameCtrl, hint: 'اسمك الكامل',   icon: Icons.person_outline_rounded),
      const SizedBox(height: 10),
      _GlassInput(ctrl: _phoneCtrl, hint: 'رقم هاتفك',   icon: Icons.phone_outlined,
          type: TextInputType.phone),
      const SizedBox(height: 10),

      // خلاصة الطلب
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: Colors.white.withOpacity(0.08))),
        child: Row(children: [
          Icon(Icons.workspace_premium_rounded, color: _ac, size: 18),
          const SizedBox(width: 10),
          Text('اشتراك ${widget.plan['title']} — ${widget.plan['price']} د.ع عبر $label',
              style: T.cairo(s: FS.sm, w: FontWeight.w600)),
        ])),

      // Error
      if (_err.isNotEmpty) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red.withOpacity(0.08),
            borderRadius: BorderRadius.circular(R.sm),
            border: Border.all(color: Colors.red.withOpacity(0.25))),
          child: Row(children: [
            const Icon(Icons.error_outline_rounded, color: Colors.redAccent, size: 15),
            const SizedBox(width: 8),
            Expanded(child: Text(_err, style: T.cairo(s: FS.sm, c: Colors.redAccent))),
          ])),
      ],

      const SizedBox(height: 20),

      // زر الإرسال
      GestureDetector(
        onTap: _busy ? null : _submit,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 54,
          decoration: BoxDecoration(
            gradient: _busy ? null : LinearGradient(
                colors: [_ac, _ac.withOpacity(0.7)]),
            color: _busy ? Colors.white12 : null,
            borderRadius: BorderRadius.circular(R.md),
            boxShadow: _busy ? null : [
              BoxShadow(color: _ac.withOpacity(0.35), blurRadius: 16, offset: const Offset(0, 4))]),
          child: Center(child: _busy
            ? const SizedBox(width: 22, height: 22,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.send_rounded, color: Colors.black, size: 18),
                const SizedBox(width: 8),
                Text('إرسال الطلب', style: T.cairo(s: FS.lg, w: FontWeight.w900, c: Colors.black)),
              ])))),
    ]);
  }

  // ════════════════════════════════════════════════════════════════
  //  STEP 2 — نجاح
  // ════════════════════════════════════════════════════════════════
  Widget _buildStep2() {
    final methodMap = _methods.firstWhere(
        (e) => e['id'] == _method, orElse: () => _methods[0]);
    final label = methodMap['label'] as String;
    return Column(key: const ValueKey('s2'),
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [

      const SizedBox(height: 10),

      // Success icon
      Center(child: ScaleTransition(
        scale: _successScale,
        child: Container(
          width: 84, height: 84,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
                colors: [C.green.withOpacity(0.2), C.green.withOpacity(0.05)]),
            border: Border.all(color: C.green.withOpacity(0.6), width: 2),
            boxShadow: [BoxShadow(color: C.green.withOpacity(0.25), blurRadius: 24)]),
          child: const Center(child: Icon(Icons.check_rounded, color: C.green, size: 42))))),

      const SizedBox(height: 16),
      Text('تم إرسال طلبك بنجاح! 🎉',
          style: T.cairo(s: FS.xl, w: FontWeight.w900), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      Text('سيتم التواصل معك خلال دقائق لتفعيل الاشتراك',
          style: T.body(c: CC.textSec), textAlign: TextAlign.center),

      const SizedBox(height: 24),

      // Order summary card
      ClipRRect(
        borderRadius: BorderRadius.circular(R.md),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.06),
              borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: Colors.white.withOpacity(0.1))),
            child: Column(children: [
              _summaryRow('الخطة', 'اشتراك ${widget.plan['title']}'),
              _summaryRow('المبلغ', '${widget.plan['price']} د.ع'),
              _summaryRow('طريقة الدفع', label),
              _summaryRow('الاسم', _nameCtrl.text.trim()),
              _summaryRow('الهاتف', _phoneCtrl.text.trim()),
              _summaryRow('الحالة', '⏳ قيد المراجعة'),
            ]))),
      ),

      const SizedBox(height: 16),

      // (أُزيل تفعيل الكود اليدوي — التفعيل فقط من الإدارة أو البريد الإلكتروني)

      const SizedBox(height: 12),

      // واتساب
      if (RC.whatsapp.isNotEmpty)
        GestureDetector(
          onTap: () {
            final wa  = RC.whatsapp;
            final msg = Uri.encodeComponent(
              'مرحباً، أرسلت طلب اشتراك ${widget.plan['title']}\n'
              'الاسم: ${_nameCtrl.text.trim()}\n'
              'الهاتف: ${_phoneCtrl.text.trim()}');
            launchUrl(Uri.parse('https://wa.me/${wa.replaceAll('+','')}?text=$msg'),
                mode: LaunchMode.externalApplication);
          },
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: C.whatsapp.withOpacity(0.08),
              borderRadius: BorderRadius.circular(R.md),
              border: Border.all(color: C.whatsapp.withOpacity(0.3))),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.support_agent_rounded, color: C.whatsapp, size: 18),
              const SizedBox(width: 8),
              Text('تواصل مع الدعم عبر المحادثة',
                  style: T.cairo(s: FS.md, c: C.whatsapp, w: FontWeight.w700)),
            ]))),

      const SizedBox(height: 8),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text('إغلاق', style: T.cairo(s: FS.md, c: Colors.white24))),
    ]);
  }

  // ── Helpers ───────────────────────────────────────────────────
  void _copyToClipboard(BuildContext ctx, String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    Sound.hapticL();
    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
      content: Row(children: [
        const Icon(Icons.check_circle_rounded, color: C.gold, size: 16),
        const SizedBox(width: 8),
        Text('تم نسخ $label ✓', style: T.cairo(s: FS.sm)),
      ]),
      duration: const Duration(seconds: 2),
      backgroundColor: C.card,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
      margin: const EdgeInsets.all(16)));
  }

  Widget _summaryRow(String k, String v) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [
      Text(k, style: T.caption(c: CC.textSec)),
      const Spacer(),
      Text(v, style: T.cairo(s: FS.sm, w: FontWeight.w700)),
    ]));

  Widget _GlassInput({
    required TextEditingController ctrl,
    required String hint,
    required IconData icon,
    TextInputType? type,
  }) =>
    TextField(
      controller: ctrl, keyboardType: type,
      textDirection: TextDirection.rtl,
      style: T.cairo(s: FS.md, c: Colors.white),
      decoration: InputDecoration(
        hintText: hint, hintStyle: T.cairo(s: FS.sm, c: Colors.white30),
        prefixIcon: Icon(icon, size: 18, color: Colors.white30),
        filled: true, fillColor: Colors.white.withOpacity(0.07),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(R.md), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(R.md),
            borderSide: BorderSide(color: _ac.withOpacity(0.7), width: 1)),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(R.md),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1), width: 0.5))));

  // ── Submit ────────────────────────────────────────────────────
  Future<void> _submit() async {
    final name  = _nameCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    if (name.isEmpty || phone.isEmpty) {
      setState(() => _err = 'يرجى إدخال الاسم ورقم الهاتف');
      return;
    }
    setState(() { _busy = true; _err = ''; });

    final user    = FirebaseAuth.instance.currentUser;
    final m       = _methods.firstWhere((e) => e['id'] == _method);
    final label   = m['label'] as String;
    final orderId = 'ORD-${DateTime.now().millisecondsSinceEpoch}';

    // ① Firestore
    try {
      await FirebaseFirestore.instance.collection('orders').doc(orderId).set({
        'order_id': orderId, 'uid': user?.uid ?? 'guest',
        'email': user?.email ?? '', 'name': name, 'phone': phone,
        'plan': widget.plan['id'], 'plan_title': widget.plan['title'],
        'price': widget.plan['price'], 'method': label,
        'status': 'pending', 'created': FieldValue.serverTimestamp(),
      });
    } catch (e) { debugPrint('[payment] firestore: $e'); }

    // ② Telegram Bot
    final num = m['num'] as String? ?? '—';
    final msg =
      '🔔 *طلب اشتراك جديد*\n\n'
      '🆔 `$orderId`\n'
      '👤 الاسم: $name\n'
      '📞 الهاتف: $phone\n'
      '📦 الخطة: اشتراك ${widget.plan['title']}\n'
      '💰 المبلغ: ${widget.plan['price']} د.ع\n'
      '💳 طريقة الدفع: $label ($num)\n'
      '📧 البريد: ${user?.email ?? 'ضيف'}\n'
      '⏰ الوقت: ${DateTime.now().toLocal().toString().substring(0, 16)}\n\n'
      '✅ *لتفعيل الاشتراك:* ابحث عن المستخدم في Firebase وفعّل اشتراكه';
    try {
      await DioClient.telegram.post(
        'https://api.telegram.org/bot$_tgBotToken/sendMessage',
        data: {'chat_id': _tgChatId, 'text': msg, 'parse_mode': 'Markdown'},
      ).timeout(const Duration(seconds: 8));
    } catch (e) { debugPrint('[payment] telegram: $e'); }

    await Sound.hapticOk();
    if (mounted) {
      setState(() { _busy = false; _step = 2; });
      _successCtrl.forward();
    }
  }
}

// ════════════════════════════════════════════════════════════════
//  METHOD CARD — بطاقة طريقة الدفع مع الصورة الرسمية
// ════════════════════════════════════════════════════════════════
class _MethodCard extends StatelessWidget {
  final Map method;
  final VoidCallback onTap;
  const _MethodCard({required this.method, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = Color(method['color'] as int);
    final bg    = Color(method['bg'] as int);
    final asset = method['asset'] as String?;
    final badge = method['badge'] as String?;
    final isWeb = method['id'] == 'website';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(R.md),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: bg.withOpacity(0.7),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: color.withOpacity(0.25), width: 0.8)),
              child: Row(children: [
                // Logo / Icon
                Container(
                  width: 56, height: 44,
                  decoration: BoxDecoration(
                    color: isWeb ? color.withOpacity(0.1) : Colors.white,
                    borderRadius: BorderRadius.circular(R.sm)),
                  child: isWeb
                      ? Center(child: Icon(Icons.language_rounded, color: color, size: 24))
                      : Padding(
                          padding: const EdgeInsets.all(6),
                          child: Image.asset(asset!, fit: BoxFit.contain))),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(method['label'] as String,
                        style: T.cairo(s: FS.md, w: FontWeight.w800, c: Colors.white)),
                    if (badge != null) ...[
                      const SizedBox(width: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: color.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(R.sm),
                          border: Border.all(color: color.withOpacity(0.35))),
                        child: Text(badge, style: T.cairo(s: 9, c: color, w: FontWeight.w700))),
                    ],
                  ]),
                  const SizedBox(height: 2),
                  Text(method['sub'] as String, style: T.caption(c: Colors.white38)),
                ])),
                Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.white.withOpacity(0.2)),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _PrivacyPolicyPage extends StatelessWidget {
  const _PrivacyPolicyPage();

  @override
  Widget build(BuildContext context) {
    final posters = <String>[];
    for (final m in AppState.allMovies.take(3)) {
      final u = m['stream_icon']?.toString() ?? '';
      if (u.isNotEmpty) posters.add(u);
    }
    final poster = posters.isNotEmpty ? posters.first : '';

    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(children: [
        // خلفية زجاجية من بوسترات الأفلام
        if (poster.isNotEmpty)
          Positioned.fill(child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 50, sigmaY: 50),
            child: CachedNetworkImage(imageUrl: poster, fit: BoxFit.cover))),
        Positioned.fill(child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.85),
                Colors.black.withOpacity(0.95),
                Colors.black,
              ])))),
        SafeArea(child: Column(children: [
          // Header
          Padding(padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
            child: Row(children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: C.textPri),
                onPressed: () => Navigator.pop(context)),
              Expanded(child: Text('سياسة الخصوصية',
                  style: T.cairo(s: FS.lg, w: FontWeight.w800))),
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: C.gold.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(R.xl),
                  border: Border.all(color: C.gold.withOpacity(0.35))),
                child: Text('TOTV+', textDirection: TextDirection.ltr, style: TExtra.mont(s: FS.xs, c: C.gold, w: FontWeight.w700))),
            ])),
          Divider(height: 1, color: Colors.white.withOpacity(0.07)),
          // Content
          Expanded(child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
            children: [
              _hero(context),
              const SizedBox(height: 28),
              _block('نظرة عامة',
                Icons.shield_outlined,
                'TOTV+ ملتزم بحماية خصوصيتك بالكامل. هذه الوثيقة توضح ما نجمعه ولماذا وكيف نستخدمه — بلغة واضحة وبسيطة.'),
              _block('ما نجمعه',
                Icons.folder_open_rounded,
                'نجمع معلوماتك عند إنشاء حساب: البريد الإلكتروني، اسم المستخدم، وصورة الملف الشخصي الاختيارية. بيانات الاستخدام مجهولة الهوية ومجمّعة فقط لتحسين الأداء.'),
              _block('كيف نستخدم بياناتك',
                Icons.tune_rounded,
                'نستخدم بياناتك لإدارة حسابك، تخصيص المحتوى المقترح، إرسال إشعارات الخدمة، ومنع الاحتيال. لا نستخدم بياناتك لأي أغراض إعلانية.'),
              _block('مشاركة البيانات',
                Icons.share_rounded,
                'لا نبيع أو نشارك معلوماتك الشخصية مع أطراف خارجية. نشارك فقط ما يلزم مع مزودي الخدمة الذين يساعدوننا في تشغيل المنصة، وجميعهم ملزمون باتفاقيات سرية صارمة.'),
              _block('الاحتفاظ بالبيانات',
                Icons.history_rounded,
                'نحتفظ ببياناتك طالما حسابك نشط. يمكنك طلب حذف حسابك وجميع بياناتك في أي وقت من خلال صفحة الإعدادات أو بمراسلة فريق الدعم.'),
              _block('الأمان',
                Icons.lock_outline_rounded,
                'نستخدم تشفير TLS لجميع البيانات المنقولة، ونطبق معايير أمنية عالية لحماية بياناتك المخزنة. تخضع أنظمتنا لمراجعات أمنية دورية.'),
              _block('ملفات تعريف الارتباط',
                Icons.cookie_outlined,
                'نستخدم ملفات تعريف ارتباط وظيفية ضرورية فقط لتشغيل التطبيق (مثل الجلسات وتفضيلات اللغة). لا نستخدم ملفات تتبع إعلانية.'),
              _block('حقوقك',
                Icons.person_pin_rounded,
                'لديك الحق في الوصول لبياناتك، تصحيحها، حذفها، أو تصديرها. للاستفسار عن أي من هذه الحقوق تواصل معنا عبر قسم الدعم في التطبيق.'),
              _block('التحديثات',
                Icons.update_rounded,
                'قد نحدّث هذه السياسة من وقت لآخر. سنخطرك بأي تغييرات جوهرية عبر البريد الإلكتروني أو إشعار داخل التطبيق قبل 30 يوماً من سريانها.'),
              const SizedBox(height: 8),
              // Contact
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.04),
                  borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: Colors.white.withOpacity(0.08))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    const Icon(Icons.mail_outline_rounded, color: C.gold, size: 16),
                    const SizedBox(width: 8),
                    Text('تواصل مع فريق الخصوصية', style: T.cairo(s: FS.md, w: FontWeight.w700, c: C.gold)),
                  ]),
                  const SizedBox(height: 8),
                  Text('لأي استفسار متعلق بخصوصيتك، تواصل معنا عبر قسم الدعم الفني في التطبيق وسنرد خلال 48 ساعة.',
                      style: T.caption(c: CC.textSec)),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () {
                      final wa = RC.whatsapp;
                      if (wa.isNotEmpty) launchUrl(Uri.parse('https://wa.me/${wa.replaceAll("+","")}'),
                          mode: LaunchMode.externalApplication);
                    },
                    child: Container(
                      height: 40,
                      decoration: BoxDecoration(
                        color: C.whatsapp.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(R.md),
                        border: Border.all(color: C.whatsapp.withOpacity(0.3))),
                      child: Center(child: Text('تواصل معنا',
                          style: T.cairo(s: FS.md, c: C.whatsapp, w: FontWeight.w700))))),
                ])),
              const SizedBox(height: 12),
              Center(child: Text('آخر تحديث: أبريل 2026  •  TOTV+ v${AppVersion.version}',
                  style: T.caption(c: Colors.white.withOpacity(0.12)))),
            ])),
        ])),
      ]));
  }

  Widget _hero(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Container(width: 52, height: 52,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [C.gold.withOpacity(0.2), C.gold.withOpacity(0.05)]),
        shape: BoxShape.circle,
        border: Border.all(color: C.gold.withOpacity(0.3))),
      child: const Icon(Icons.shield_rounded, color: C.gold, size: 24)),
    const SizedBox(height: 14),
    Text('خصوصيتك تعني لنا', style: T.cairo(s: FS.xl, w: FontWeight.w900)),
    const SizedBox(height: 6),
    Text('نحن لا نبيع بياناتك. أبداً.',
        style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w700)),
    const SizedBox(height: 8),
    Text('TOTV+ تؤمن بأن خصوصيتك حق أساسي، وليس خياراً.',
        style: T.body(c: CC.textSec)),
  ]);

  Widget _block(String title, IconData icon, String body) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: 38, height: 38, margin: const EdgeInsets.only(left: 14, top: 2),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: Colors.white.withOpacity(0.08))),
        child: Icon(icon, color: C.gold, size: 18)),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: T.cairo(s: FS.md, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(body, style: T.body(c: CC.textSec).copyWith(height: 1.6)),
      ])),
    ]));
}
class _DevicesPage extends StatefulWidget {
  const _DevicesPage();
  @override State<_DevicesPage> createState() => _DevicesPageState();
}
class _DevicesPageState extends State<_DevicesPage> {
  List<Map<String, dynamic>> _devices = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final uid = AuthService.currentUser?.uid;
    if (uid == null) { setState(() => _loading = false); return; }
    try {
      final doc = await FirebaseFirestore.instance.collection('users').doc(uid).get();
      final devs = (doc.data()?['devices'] as List?)?.cast<Map<String, dynamic>>() ?? [];
      if (mounted) setState(() { _devices = devs; _loading = false; });
    } catch (_) { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _removeDevice(String deviceId) async {
    final uid = AuthService.currentUser?.uid;
    if (uid == null) return;
    setState(() => _devices.removeWhere((d) => d['device_id'] == deviceId));
    await FirebaseFirestore.instance.collection('users').doc(uid).update({
      'devices': _devices,
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => Navigator.pop(context)),
        title: Text('الأجهزة المتصلة', style: TExtra.h2())),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.gold))
          : _devices.isEmpty
              ? Center(child: Text('لا توجد أجهزة مسجّلة', style: T.body(c: CC.textSec)))
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemCount: _devices.length,
                  itemBuilder: (ctx, i) {
                    final d = _devices[i];
                    final isThis = d['device_id'] == 'current';
                    return Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md),
                        border: Border.all(color: isThis ? C.gold.withOpacity(0.3) : CExtra.border)),
                      child: Row(children: [
                        Icon(d['platform'] == 'ios' ? Icons.phone_iphone_rounded : Icons.phone_android_rounded,
                            color: C.gold, size: 28),
                        const SizedBox(width: 12),
                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(d['model']?.toString() ?? 'جهاز غير معروف', style: T.cairo(s: FS.md, w: FontWeight.w600)),
                          Text(d['platform']?.toString() ?? '', style: T.caption(c: CC.textSec)),
                          if (isThis) Text('الجهاز الحالي', style: T.caption(c: C.gold)),
                        ])),
                        if (!isThis)
                          GestureDetector(
                            onTap: () => _removeDevice(d['device_id']?.toString() ?? ''),
                            child: Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(color: Colors.red.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(R.sm),
                                border: Border.all(color: Colors.red.withOpacity(0.3))),
                              child: Text('إزالة', style: T.caption(c: Colors.redAccent)))),
                      ]));
                  }),
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  ProfileEditPage
// ════════════════════════════════════════════════════════════════
class _ProfileEditPage extends StatefulWidget {
  const _ProfileEditPage();
  @override State<_ProfileEditPage> createState() => _ProfileEditPageState();
}
class _ProfileEditPageState extends State<_ProfileEditPage> {
  final _nameCtrl  = TextEditingController();
  final _photoCtrl = TextEditingController();
  bool _busy = false;
  @override void initState() {
    super.initState();
    _nameCtrl.text  = AuthService.currentUser?.displayName ?? '';
    _photoCtrl.text = AuthService.currentUser?.photoURL ?? '';
  }
  @override void dispose() { _nameCtrl.dispose(); _photoCtrl.dispose(); super.dispose(); }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await AuthService.currentUser?.updateDisplayName(_nameCtrl.text.trim());
      if (_photoCtrl.text.trim().isNotEmpty) {
        await AuthService.currentUser?.updatePhotoURL(_photoCtrl.text.trim());
      }
      // Sync to Firestore
      final uid = AuthService.currentUser?.uid;
      if (uid != null) {
        await FirebaseFirestore.instance.collection('users').doc(uid).set({
          'display_name': _nameCtrl.text.trim(),
          'photo_url': _photoCtrl.text.trim(),
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      if (mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم الحفظ ✓', style: T.cairo(s: FS.md, c: Colors.black)), backgroundColor: C.gold, behavior: SnackBarBehavior.floating)); Navigator.pop(context); }
    } catch (e) {
      setState(() => _busy = false);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e', style: T.cairo(s: FS.sm)), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
    }
  }

  @override
  Widget build(BuildContext context) {
    final photo = AuthService.currentUser?.photoURL ?? '';
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => Navigator.pop(context)),
        title: Text('تعديل الملف الشخصي', style: TExtra.h2()),
        actions: [TextButton(onPressed: _busy ? null : _save, child: Text('حفظ', style: T.cairo(s: FS.md, c: C.gold, w: FontWeight.w700)))]),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
        Center(child: CircleAvatar(radius: 50, backgroundColor: C.surface,
          backgroundImage: photo.isNotEmpty ? CachedNetworkImageProvider(photo) : null,
          child: photo.isEmpty ? Icon(Icons.person_rounded, size: 50, color: C.textDim.withOpacity(0.24)) : null)),
        const SizedBox(height: 24),
        _label('الاسم الكامل'),
        const SizedBox(height: 8),
        _field(_nameCtrl, 'أدخل اسمك'),
        const SizedBox(height: 16),
        _label('رابط صورة البروفايل (URL)'),
        const SizedBox(height: 8),
        _field(_photoCtrl, 'https://example.com/photo.jpg', type: TextInputType.url),
        const SizedBox(height: 28),
        if (_busy) const Center(child: CircularProgressIndicator(color: C.gold)),
      ])));
  }

  Widget _label(String t) => Align(alignment: Alignment.centerRight, child: Text(t, style: T.cairo(s: FS.md, c: CC.textSec)));
  Widget _field(TextEditingController c, String hint, {TextInputType? type}) => TextField(
    controller: c, keyboardType: type,
    style: T.cairo(s: FS.md),
    decoration: InputDecoration(hintText: hint, hintStyle: T.cairo(s: FS.md, c: C.textDim),
      filled: true, fillColor: C.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: CExtra.border, width: 0.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: CExtra.border, width: 0.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.gold, width: 1))));
}

// ════════════════════════════════════════════════════════════════
//  SETTINGS PAGE
// ════════════════════════════════════════════════════════════════
class _SettingsPage extends StatefulWidget {
  const _SettingsPage();
  @override State<_SettingsPage> createState() => _SettingsPageState();
}
class _SettingsPageState extends State<_SettingsPage> {
  bool _notifs  = true;
  bool _autoPlay= true;
  String _quality = 'auto';
  @override
  void initState() {
    super.initState();
    SPref.i.then((p) {
      if (mounted) setState(() {
        _notifs   = p.getBool('pref_notifs') ?? true;
        _autoPlay = p.getBool('pref_autoplay') ?? true;
        _quality  = p.getString('pref_quality') ?? 'auto';
      });
    });
  }
  void _save(String key, dynamic value) {
    SPref.i.then((p) {
      if (value is bool) p.setBool(key, value);
      if (value is String) p.setString(key, value);
    });
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => Navigator.pop(context)),
        title: Text('الإعدادات', style: TExtra.h2())),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _sTitle('المشاهدة'),
        _toggle('التشغيل التلقائي', 'تشغيل العنصر التالي تلقائياً', _autoPlay, (v) {
          setState(() => _autoPlay = v); _save('pref_autoplay', v);
        }),
        _divider(),
        _selectRow('جودة البث الافتراضية', _quality, ['auto','sd','hd','fhd'],
            ['تلقائي','SD (480p)','HD (720p)','FHD (1080p)'], (v) {
          setState(() => _quality = v); _save('pref_quality', v);
        }),
        const SizedBox(height: 20),
        _sTitle('الإشعارات'),
        _toggle('إشعارات التطبيق', 'تلقي إشعارات الاشتراك والتحديثات', _notifs, (v) {
          setState(() => _notifs = v); _save('pref_notifs', v);
        }),
        const SizedBox(height: 20),
        _sTitle('التخزين'),
        _actionRow('مسح ذاكرة التخزين المؤقت', Icons.cleaning_services_rounded, C.gold, () async {
          final p = await SPref.i;
          await p.remove('wh_history_v1'); await p.remove('wh_progress_v1');
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم المسح ✓', style: T.cairo(s: FS.sm, c: Colors.black)), backgroundColor: C.gold, behavior: SnackBarBehavior.floating));
        }),
        _divider(),
        _actionRow('مسح قائمة المشاهدة', Icons.playlist_remove_rounded, Colors.orange, () async {
          final p = await SPref.i;
          await p.remove('wl_items_v1');
          if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم المسح ✓', style: T.cairo(s: FS.sm, c: Colors.black)), backgroundColor: C.gold, behavior: SnackBarBehavior.floating));
        }),
      ]));
  }
  Widget _sTitle(String t) => Padding(padding: const EdgeInsets.fromLTRB(4,0,4,10),
    child: Text(t, style: T.caption(c: C.textDim).copyWith(letterSpacing: 1.0, fontWeight: FontWeight.w600)));
  Widget _divider() => Divider(height: 1, color: CExtra.border.withOpacity(0.5), indent: 16, endIndent: 16);
  Widget _toggle(String title, String sub, bool val, Function(bool) onChange) =>
    Container(color: C.surface, child: SwitchListTile(
      title: Text(title, style: T.cairo(s: FS.md, w: FontWeight.w600)),
      subtitle: Text(sub, style: T.caption(c: CC.textSec)),
      value: val, onChanged: onChange,
      activeColor: C.gold, inactiveThumbColor: C.dim, inactiveTrackColor: C.surface));
  Widget _selectRow(String title, String current, List<String> vals, List<String> labels, Function(String) onSelect) =>
    Container(color: C.surface, child: ListTile(
      title: Text(title, style: T.cairo(s: FS.md, w: FontWeight.w600)),
      trailing: DropdownButton<String>(value: current, dropdownColor: C.surface, underline: const SizedBox(),
        style: T.cairo(s: FS.sm, c: C.gold),
        items: List.generate(vals.length, (i) => DropdownMenuItem(value: vals[i], child: Text(labels[i]))),
        onChanged: (v) { if (v != null) onSelect(v); })));
  Widget _actionRow(String title, IconData icon, Color color, VoidCallback onTap) =>
    ListTile(tileColor: C.surface, leading: Icon(icon, color: color, size: 20),
      title: Text(title, style: T.cairo(s: FS.md, w: FontWeight.w600, c: color)), onTap: onTap);
}

// ════════════════════════════════════════════════════════════════
//  SECURITY PAGE
// ════════════════════════════════════════════════════════════════
class _SecurityPage extends StatelessWidget {
  const _SecurityPage();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => Navigator.pop(context)),
        title: Text('الأمان والخصوصية', style: TExtra.h2())),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        _item(context, Icons.lock_reset_rounded, 'تغيير كلمة المرور', 'أرسل رابط إعادة تعيين', Colors.blueAccent, () async {
          final email = AuthService.currentUser?.email;
          if (email == null) return;
          try {
            await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم إرسال رابط التغيير إلى $email', style: T.cairo(s: FS.sm, c: Colors.black)), backgroundColor: C.gold, behavior: SnackBarBehavior.floating));
          } catch (e) { debugPrint('[profile_player_header] $e'); }
        }),
        const SizedBox(height: 10),
        _item(context, Icons.delete_outline_rounded, 'حذف الحساب', 'حذف جميع البيانات نهائياً', Colors.red, () async {
          final ok = await showDialog<bool>(context: context, builder: (_) => AlertDialog(
            backgroundColor: C.surface, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(R.md)),
            title: Text('حذف الحساب', style: T.cairo(s: FS.lg, w: FontWeight.w700, c: Colors.red)),
            content: Text('سيتم حذف حسابك وجميع بياناتك بشكل نهائي. هذا الإجراء لا يمكن التراجع عنه.', style: T.body()),
            actions: [TextButton(onPressed: () => Navigator.pop(context, false), child: Text('إلغاء', style: T.cairo(s: FS.md, c: C.grey))),
              ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: Text('حذف نهائياً', style: T.cairo(s: FS.md, c: C.textPri)))]));
          if (ok == true) {
            try {
              final uid = AuthService.currentUser?.uid;
              if (uid != null) await FirebaseFirestore.instance.collection('users').doc(uid).delete();
              await AuthService.currentUser?.delete();
              if (context.mounted) Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
            } catch (e) { debugPrint('[profile_player_header] $e'); }
          }
        }),
      ]));
  }
  Widget _item(BuildContext ctx, IconData icon, String title, String sub, Color color, VoidCallback onTap) =>
    GestureDetector(onTap: onTap, child: Container(padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: color.withOpacity(0.2))),
      child: Row(children: [
        Container(width: 40, height: 40, decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: T.cairo(s: FS.md, w: FontWeight.w600, c: color)),
          Text(sub, style: T.caption(c: CC.textSec)),
        ])),
        Icon(Icons.arrow_forward_ios_rounded, size: 14, color: color.withOpacity(0.5)),
      ])));
}

// ════════════════════════════════════════════════════════════════
//  TOTV SERVER PAGE stub — kept from original
// ════════════════════════════════════════════════════════════════
class _TOTVServerPage extends StatefulWidget {
  const _TOTVServerPage();
  @override State<_TOTVServerPage> createState() => _TOTVServerPageState();
}
class _TOTVServerPageState extends State<_TOTVServerPage> {
  final _hostCtrl = TextEditingController();
  final _userCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  bool _busy = false, _ok = false;
  String _msg = '';

  @override void initState() {
    super.initState();
    _hostCtrl.text = RC.serverHost;
    // ★ البوابة: المشترك لا يرى بيانات الخط المعار
    _userCtrl.text = Sub.gateway ? '' : Sub.username;
    _passCtrl.text = Sub.gateway ? '' : Sub.password;
  }
  @override void dispose() { _hostCtrl.dispose(); _userCtrl.dispose(); _passCtrl.dispose(); super.dispose(); }

  Future<void> _connect() async {
    setState(() { _busy = true; _msg = ''; });
    final res = await Sub.activate(username: _userCtrl.text.trim(), password: _passCtrl.text.trim());
    if (!mounted) return;
    setState(() { _busy = false; _ok = res.ok; _msg = res.msg; });
    if (res.ok) AppState.loadAll(force: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18), onPressed: () => Navigator.pop(context)),
        title: Text('سيرفر Xtream', style: TExtra.h2())),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
        _f(_userCtrl, 'اسم المستخدم'),
        const SizedBox(height: 12),
        _f(_passCtrl, 'كلمة المرور', ob: true),
        const SizedBox(height: 24),
        GestureDetector(onTap: _busy ? null : _connect,
          child: Container(height: 50, decoration: BoxDecoration(gradient: _busy ? null : C.playGrad, color: _busy ? C.surface : null, borderRadius: BorderRadius.circular(R.md)),
            child: Center(child: _busy ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: C.gold, strokeWidth: 2)) : Text('اتصال', style: T.cairo(s: FS.lg, c: Colors.black, w: FontWeight.w800))))),
        if (_msg.isNotEmpty) ...[const SizedBox(height: 16),
          Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: _ok ? CC.success.withOpacity(0.1) : Colors.red.withOpacity(0.1), borderRadius: BorderRadius.circular(R.md), border: Border.all(color: _ok ? CC.success.withOpacity(0.3) : Colors.red.withOpacity(0.3))),
            child: Text(_msg, style: T.body(c: _ok ? CC.success : Colors.redAccent)))],
      ])));
  }
  Widget _f(TextEditingController c, String hint, {bool ob = false}) => TextField(controller: c, obscureText: ob,
    style: T.cairo(s: FS.md), decoration: InputDecoration(hintText: hint, hintStyle: T.cairo(s: FS.md, c: C.textDim), filled: true, fillColor: C.surface, contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: CExtra.border, width: 0.5)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: CExtra.border, width: 0.5)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(R.md), borderSide: const BorderSide(color: C.gold, width: 1))));
}

// ════════════════════════════════════════════════════════════════
//  AI SUPPORT PAGE stub
// ════════════════════════════════════════════════════════════════
class _AISupportPage extends StatefulWidget {
  const _AISupportPage();
  @override State<_AISupportPage> createState() => _AISupportPageState();
}

class _AISupportPageState extends State<_AISupportPage> {
  final _scroll = ScrollController();
  final _input  = TextEditingController();
  final List<_Msg> _msgs = [];
  bool _typing = false;

  static const _tgBot  = '7929309914:AAGsv_xZFX1I-KvFQUd8_xtGAeubH2YiReE';
  static const _tgChat = '1418184484';

  static const _system = '''أنت مساعد TOTV+ الذكي والمتعاطف. قواعدك:
1. رد دائماً بالعربية بأسلوب واضح ومحترم
2. ردود موجزة (3-5 أسطر) إلا إذا طُلب شرح مفصّل
3. المعلومات الثابتة:
   - الأسعار: شهري 5,000 د.ع | 3 أشهر 13,000 | سنوي 45,000
   - FIB وسوبر كي: رقم 07714415816 (حيدر عصام)
   - كي: رقم 7065169257
4. للمشاكل التقنية: اقترح إعادة التشغيل أولاً ثم تغيير الجودة
5. إذا لم تعرف الجواب: وجّه للدعم البشري في محادثة التطبيق
6. تعامل مع الأسئلة الغريبة أو المبهمة بطلب توضيح
7. لا تختلق معلومات غير موجودة عن التطبيق
8. إذا غضب المستخدم: تعاطف معه أولاً ثم ساعده
9. اللهجة العراقية مقبولة ومرحب بها''';

  @override
  void initState() {
    super.initState();
    _addBot('مرحبا! انا مساعد TOTV+ الذكي\n\nاستطيع مساعدتك في:\n- مشاكل الاشتراك والدفع\n- مشاكل البث التقنية\n- تفعيل الاشتراك\n- اي سؤال عن التطبيق\n\nاكتب سؤالك!');
  }

  @override
  void dispose() { _scroll.dispose(); _input.dispose(); super.dispose(); }

  void _addBot(String text) {
    setState(() => _msgs.add(_Msg(text: text, isUser: false)));
    _scrollDown();
  }

  void _scrollDown() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  String? _localReply(String q) {
    final s = q.toLowerCase().trim();
    if (s.length < 2) return 'لم أفهم سؤالك، ممكن توضح أكثر؟ 😊';

    if (_has(s, ['مرحبا','هلو','هاي','السلام','اهلا','هاي','hi','hello','hey']))
      return 'أهلاً وسهلاً! 👋\nأنا مساعد TOTV+ الذكي.\nكيف يمكنني مساعدتك اليوم؟';

    if (_has(s, ['سعر','بكم','بكم','كم سعر','كم يكلف','اشتراك','باقة','باقه','اسعار']))
      return 'أسعار TOTV+ 💰\n• شهري: 5,000 د.ع — جهاز واحد\n• 3 أشهر: 13,000 د.ع — جهازان\n• سنوي: 45,000 د.ع — جهازان\nجميع الجودات + بلا إعلانات ✅';

    if (_has(s, ['fib','فيب','فب','دفع','ادفع','كيف ادفع','طريقة الدفع']))
      return 'الدفع عبر FIB 🏦\n1️⃣ حوّل المبلغ لـ: 07714415816\n   الاسم: حيدر عصام\n2️⃣ أرسل إيصال التحويل من صفحة الاشتراك\n✅ يتم التفعيل خلال دقائق';

    if (_has(s, ['سوبر كي','super','سوبر']))
      return 'الدفع عبر سوبر كي 📱\n• الرقم: 07714415816\n• الاسم: حيدر عصام\nبعد التحويل أرسل الإيصال وسيتم التفعيل فوراً ✅';

    if (_has(s, ['زين كاش','كاش','zcash']))
      return 'الدفع عبر زين كاش:\n• الرقم: 07714415816\n• الاسم: حيدر عصام\nأرسل الإيصال بعد التحويل ✅';

    if (s.contains('كي') && _has(s, ['كي','key cash','كاش']) && !_has(s, ['سوبر','super']))
      return 'الدفع عبر كي 🔑\n• الرقم: 7065169257\nبعد التحويل أرسل الإيصال من صفحة الاشتراك ✅';

    if (_has(s, ['تفعيل','فعّل','فعل','اشترك','username','يوزر','كود التفعيل','تفعيل الاشتراك']))
      return 'تفعيل الاشتراك 🔐\n١- اختر باقة من "عرض خطط الاشتراك"\n٢- حوّل المبلغ وأرسل صورة الحوالة\n٣- يُفعّل حسابك من قِبل الإدارة خلال دقائق\n✅ لا حاجة لإدخال يوزر أو باسوورد — التفعيل تلقائي من الإدارة!';

    if (_has(s, ['توقف','يتوقف','بطيء','تقطع','تقطيع','لا يعمل','مو شغال','ما يشتغل','مشكلة','مشكله','بث','يبث']))
      return 'حل مشاكل البث 📺\n1️⃣ تحقق من سرعة الإنترنت (يحتاج 5Mbps+)\n2️⃣ خفّض جودة البث (SD أو HD)\n3️⃣ أغلق التطبيق وأعد فتحه\n4️⃣ تحقق من انتهاء اشتراكك\nإذا استمر → تواصل مع الدعم 🛠';

    if (_has(s, ['ما يدخل','لا يدخل','تسجيل دخول','دخول','لوجن','login','ما تقبل']))
      return 'مشكلة تسجيل الدخول 🔑\n• تأكد من صحة البريد وكلمة المرور\n• جرب "نسيت كلمة المرور"\n• إذا لم تتذكر بريدك → تواصل مع الدعم 📞';

    if (_has(s, ['نسيت','نسيت كلمة','كلمة مرور','password','باسورد']))
      return 'استعادة كلمة المرور 🔄\n1️⃣ اضغط "تسجيل الدخول"\n2️⃣ اضغط "نسيت كلمة المرور"\n3️⃣ أدخل بريدك الإلكتروني\n4️⃣ افتح الرابط في بريدك ✅';

    if (_has(s, ['جودة','hd','4k','sd','fhd','كيفية تغيير الجودة']))
      return 'جودات البث المتاحة 🎬\n• SD — للإنترنت البطيء (2Mbps)\n• HD 720p — (5Mbps)\n• FHD 1080p — (10Mbps)\n• 4K — للمشتركين فقط (25Mbps)\nغيّر الجودة من ⚙️ أثناء التشغيل';

    if (_has(s, ['جهاز','اجهزة','موبايل','تلفزيون','تي في','tv','ايفون','iphone','android','ios']))
      return 'الأجهزة المدعومة 📱\n• Android 5.0+\n• iOS 12+\n• Android TV / Google TV\n• Amazon Fire Stick\n\nالباقة الشهرية: جهاز واحد\nالبقية: جهازان';

    if (_has(s, ['حساب','اكونت','account','بروفايل','profile']))
      return 'لإدارة حسابك 👤\nاذهب لـ صفحة "حسابي" في التطبيق حيث يمكنك:\n• عرض معلومات اشتراكك\n• تغيير الإعدادات\n• التواصل مع الدعم';

    if (_has(s, ['الغ','الغاء','استرداد','refund','ارجاع','استرجاع']))
      return 'الإلغاء والاسترداد 📋\nللإلغاء أو استرداد المبلغ تواصل مع الدعم خلال 24 ساعة من الاشتراك.\nسنعالج طلبك في أقرب وقت 🤝';

    if (_has(s, ['شكرا','شكراً','ممتاز','رائع','حلو','تمام','يسلمو','thanks','thank']))
      return 'العفو! سعيد بمساعدتك 😊\nإذا احتجت أي شيء آخر، أنا هنا دائماً!';

    if (s.length < 5 || _has(s, ['؟','?','..','لا افهم','ايش']))
      return 'ممكن توضح سؤالك أكثر؟ 🤔\nمثلاً: "كيف أدفع؟" أو "سعر الاشتراك؟" أو "مشكلة في البث"';

    return null;
  }

  bool _has(String text, List<String> keywords) =>
      keywords.any((k) => text.contains(k));

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _typing) return;
    _input.clear();
    Sound.hapticL();

    setState(() { _msgs.add(_Msg(text: text, isUser: true)); _typing = true; });
    _scrollDown();

    final local = _localReply(text);
    if (local != null) {
      await Future.delayed(const Duration(milliseconds: 700));
      if (mounted) setState(() { _typing = false; _msgs.add(_Msg(text: local, isUser: false)); });
      _scrollDown();
      unawaited(_forwardTg(text, local));
      return;
    }

    try {
      final history = _msgs.length > 10 ? _msgs.sublist(_msgs.length - 10) : _msgs;
      final msgs = history.map((m) => {'role': m.isUser ? 'user' : 'assistant', 'content': m.text}).toList();
      msgs.add({'role': 'user', 'content': text});

      final res = await DioClient.instance.post(
        'https://api.anthropic.com/v1/messages',
        options: Options(headers: {
          'x-api-key': RC.aiKey.isNotEmpty ? RC.aiKey : '',
          'anthropic-version': '2023-06-01',
          'content-type': 'application/json',
        }),
        data: {'model': 'claude-haiku-4-5-20251001', 'max_tokens': 250, 'system': _system, 'messages': msgs},
      ).timeout(const Duration(seconds: 6));

      final blocks = res.data['content'] as List? ?? [];
      final reply  = blocks.firstWhere((b) => b['type'] == 'text', orElse: () => null)?['text']?.toString() ?? '';
      if (reply.isNotEmpty && mounted) {
        setState(() { _typing = false; _msgs.add(_Msg(text: reply, isUser: false)); });
        _scrollDown();
        unawaited(_forwardTg(text, reply));
        return;
      }
    } catch (e) { debugPrint('[profile_player_header] $e'); }

    final fb = 'شكرا على سؤالك!\nللمساعدة الفورية تواصل مع الدعم عبر الزر ادناه.';
    if (mounted) setState(() { _typing = false; _msgs.add(_Msg(text: fb, isUser: false)); });
    _scrollDown();
    unawaited(_forwardTg(text, fb));
  }

  Future<void> _forwardTg(String q, String a) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      await DioClient.telegram.post(
        'https://api.telegram.org/bot$_tgBot/sendMessage',
        data: {
          'chat_id': _tgChat,
          'text': 'مساعد TOTV+\n'
            'المستخدم: ${user?.email ?? 'غير مسجل'}\n'
            'السؤال: $q\n'
            'الرد: $a\n'
            'الوقت: ${DateTime.now().toLocal().toString().substring(0,16)}',
        }).timeout(const Duration(seconds: 5));
    } catch (e) { debugPrint('[profile_player_header] $e'); }
  }

  @override
  Widget build(BuildContext context) {
    final poster = AppState.allMovies.isNotEmpty
        ? (AppState.allMovies.first['stream_icon']?.toString() ?? '') : '';

    return Scaffold(
      backgroundColor: C.bg,
      body: Stack(children: [
        if (poster.isNotEmpty)
          Positioned.fill(child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
            child: CachedNetworkImage(imageUrl: poster, fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(color: C.bg)))),
        Positioned.fill(child: Container(color: Colors.black.withOpacity(0.90))),

        SafeArea(child: Column(children: [
          _buildHeader(context),
          Divider(height: 1, color: Colors.white.withOpacity(0.06), indent: 16, endIndent: 16),
          _buildChips(),
          Expanded(child: ListView.builder(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            itemCount: _msgs.length + (_typing ? 1 : 0),
            itemBuilder: (_, i) {
              if (i == _msgs.length) return const _TypingBubble();
              return _ChatBubble(msg: _msgs[i]);
            })),
          _buildInput(),
        ])),
      ]));
  }

  Widget _buildHeader(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Row(children: [
      GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(width: 36, height: 36,
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), shape: BoxShape.circle),
          child: const Icon(Icons.arrow_back_ios_rounded, size: 14, color: C.textPri))),
      const SizedBox(width: 12),
      Container(width: 36, height: 36,
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: C.playGrad,
          boxShadow: [BoxShadow(color: C.gold.withOpacity(0.3), blurRadius: 8)]),
        child: const Icon(Icons.smart_toy_rounded, color: Colors.black, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('مساعد TOTV+', style: T.cairo(s: FS.md, w: FontWeight.w800)),
        Row(children: [
          Container(width: 6, height: 6, margin: const EdgeInsets.only(left: 4),
            decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle)),
          Text('متصل', style: T.caption(c: C.green)),
        ]),
      ])),
      GestureDetector(
        onTap: () {
          final wa = RC.whatsapp.isNotEmpty
              ? RC.whatsapp.replaceAll('+', '')
              : '9647714415816';
          final msg = Uri.encodeComponent('مرحباً، أحتاج مساعدة في تطبيق TOTV+');
          launchUrl(
            Uri.parse('https://wa.me/$wa?text=$msg'),
            mode: LaunchMode.externalApplication);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: C.whatsapp.withOpacity(0.1),
            borderRadius: BorderRadius.circular(R.xl),
            border: Border.all(color: C.whatsapp.withOpacity(0.3))),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.support_agent_rounded, color: C.whatsapp, size: 14),
            const SizedBox(width: 4),
            Text('بشري', style: T.cairo(s: FS.sm, c: C.whatsapp, w: FontWeight.w700)),
          ]))),
    ]));

  Widget _buildChips() => SizedBox(height: 36,
    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
      children: ['الاسعار', 'مشكلة بث', 'الدفع', 'التفعيل', 'الاجهزة'].map((chip) =>
        GestureDetector(
          onTap: () { _input.text = chip; _send(); },
          child: Container(
            margin: const EdgeInsets.only(left: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.07),
              borderRadius: BorderRadius.circular(R.xl),
              border: Border.all(color: Colors.white.withOpacity(0.12))),
            child: Text(chip, style: T.cairo(s: FS.sm, c: Colors.white70))))).toList()));

  Widget _buildInput() => Container(
    margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.07),
      borderRadius: BorderRadius.circular(R.xl),
      border: Border.all(color: Colors.white.withOpacity(0.1))),
    child: Row(children: [
      Expanded(child: TextField(
        controller: _input,
        textDirection: TextDirection.rtl,
        style: T.cairo(s: FS.md, c: C.textPri),
        decoration: InputDecoration(
          hintText: 'اكتب سؤالك...',
          hintStyle: T.cairo(s: FS.sm, c: Colors.white30),
          border: InputBorder.none, isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 8)),
        onSubmitted: (_) => _send())),
      const SizedBox(width: 8),
      GestureDetector(
        onTap: _send,
        child: Container(width: 34, height: 34,
          decoration: BoxDecoration(gradient: C.playGrad, shape: BoxShape.circle),
          child: const Icon(Icons.send_rounded, color: Colors.black, size: 16))),
    ]));
}

class _Msg {
  final String text;
  final bool isUser;
  const _Msg({required this.text, required this.isUser});
}

class _ChatBubble extends StatelessWidget {
  final _Msg msg;
  const _ChatBubble({required this.msg});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      mainAxisAlignment: msg.isUser ? MainAxisAlignment.start : MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        if (!msg.isUser) ...[
          Container(width: 26, height: 26, margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: C.playGrad),
            child: const Icon(Icons.smart_toy_rounded, color: Colors.black, size: 13)),
        ],
        Flexible(child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: msg.isUser ? C.gold.withOpacity(0.15) : Colors.white.withOpacity(0.08),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(msg.isUser ? 16 : 4),
              bottomRight: Radius.circular(msg.isUser ? 4 : 16)),
            border: Border.all(
              color: msg.isUser ? C.gold.withOpacity(0.25) : Colors.white.withOpacity(0.07))),
          child: Text(msg.text,
            style: T.cairo(s: FS.sm, c: Colors.white.withOpacity(0.9)),
            textDirection: TextDirection.rtl))),
        if (msg.isUser) ...[
          const SizedBox(width: 6),
          Container(width: 26, height: 26,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.07), shape: BoxShape.circle),
            child: const Icon(Icons.person_rounded, color: Colors.white30, size: 13)),
        ],
      ]));
}

class _TypingBubble extends StatefulWidget {
  const _TypingBubble();
  @override State<_TypingBubble> createState() => _TypingBubbleState();
}
class _TypingBubbleState extends State<_TypingBubble> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  @override void initState() { super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 500))..repeat(reverse: true); }
  @override void dispose() { _c.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      Container(width: 26, height: 26, margin: const EdgeInsets.only(right: 6),
        decoration: BoxDecoration(shape: BoxShape.circle, gradient: C.playGrad),
        child: const Icon(Icons.smart_toy_rounded, color: Colors.black, size: 13)),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(R.md),
          border: Border.all(color: Colors.white.withOpacity(0.07))),
        child: Row(mainAxisSize: MainAxisSize.min, children: List.generate(3, (i) =>
          AnimatedBuilder(animation: _c, builder: (_, __) => Container(
            width: 6, height: 6, margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(shape: BoxShape.circle,
              color: C.gold.withOpacity(0.3 + 0.7 * ((_c.value + i * 0.33) % 1.0)))))))),
    ]));
}


// BannedPage defined in splash_shell.dart

// ════════════════════════════════════════════════════════════════════════
//  صندوق الشكاوى — يرسل برقية إلى بوت تلجرام (رقم الشكوى/الاسم/التفاصيل/الإيميل)
// ════════════════════════════════════════════════════════════════════════
class ComplaintSheet extends StatefulWidget {
  const ComplaintSheet({super.key});
  static void show(BuildContext ctx) => showModalBottomSheet(
      context: ctx, isScrollControlled: true,
      backgroundColor: Colors.transparent, useSafeArea: true,
      builder: (_) => const ComplaintSheet());
  @override State<ComplaintSheet> createState() => _ComplaintSheetState();
}

class _ComplaintSheetState extends State<ComplaintSheet> {
  static const _tgBot  = '7929309914:AAGsv_xZFX1I-KvFQUd8_xtGAeubH2YiReE';
  static const _tgChat = '1418184484';
  final _name = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false, _done = false;
  String _ticket = '';
  // ★ فئات الشكوى
  static const _cats = [
    ('التفعيل', Icons.verified_user_rounded),
    ('الدفع', Icons.payments_rounded),
    ('الجودة', Icons.high_quality_rounded),
    ('أخرى', Icons.more_horiz_rounded),
  ];
  String _cat = 'التفعيل';

  @override
  void initState() {
    super.initState();
    final u = FirebaseAuth.instance.currentUser;
    if ((u?.displayName ?? '').isNotEmpty) _name.text = u!.displayName!;
  }
  @override
  void dispose() { _name.dispose(); _body.dispose(); super.dispose(); }

  Future<void> _send() async {
    if (_name.text.trim().isEmpty || _body.text.trim().length < 5) {
      setState(() {}); return;
    }
    setState(() => _busy = true);
    final u = FirebaseAuth.instance.currentUser;
    _ticket = 'CMP-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
    // Firestore (للأرشفة)
    try {
      await FirebaseFirestore.instance.collection('complaints').doc(_ticket).set({
        'ticket': _ticket, 'category': _cat, 'name': _name.text.trim(), 'body': _body.text.trim(),
        'email': u?.email ?? '', 'uid': u?.uid ?? 'guest',
        'status': 'open', 'created': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
    // Telegram
    final msg = '📮 *شكوى جديدة — $_cat*\n\n'
        '🎫 `$_ticket`\n🏷️ النوع: $_cat\n👤 ${_name.text.trim()}\n'
        '📧 ${u?.email ?? 'ضيف'}\n\n'
        '📝 ${_body.text.trim()}';
    try {
      await DioClient.telegram.post(
        'https://api.telegram.org/bot$_tgBot/sendMessage',
        data: {'chat_id': _tgChat, 'text': msg, 'parse_mode': 'Markdown'},
      ).timeout(const Duration(seconds: 8));
    } catch (_) {}
    if (mounted) setState(() { _busy = false; _done = true; });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.of(context).viewInsets.bottom + 28),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFF0C0C0F),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: C.gold.withOpacity(0.25))),
        child: _done ? _success() : Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 40, height: 4, margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3)))),
          Row(children: [
            const Icon(Icons.support_agent_rounded, color: C.gold, size: 22),
            const SizedBox(width: 9),
            Text('تقديم شكوى', style: T.cairo(s: FS.lg, w: FontWeight.w900)),
          ]),
          const SizedBox(height: 4),
          Text('سنرد عليك في أقرب وقت عبر فريق الدعم.', style: T.caption(c: C.textSec)),
          const SizedBox(height: 14),
          // ★ نوع الشكوى
          Text('نوع الشكوى', style: T.cairo(s: FS.sm, w: FontWeight.w700, c: C.textSec)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in _cats)
              GestureDetector(
                onTap: () => setState(() => _cat = c.$1),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
                  decoration: BoxDecoration(
                    color: _cat == c.$1 ? C.gold.withOpacity(0.14) : Colors.white.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(R.pill),
                    border: Border.all(color: _cat == c.$1 ? C.gold : Colors.white12,
                        width: _cat == c.$1 ? 1.4 : 1)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(c.$2, size: 15, color: _cat == c.$1 ? C.gold : C.textSec),
                    const SizedBox(width: 6),
                    Text(c.$1, style: T.cairo(s: FS.sm,
                        w: _cat == c.$1 ? FontWeight.w800 : FontWeight.w600,
                        c: _cat == c.$1 ? C.gold : C.textSec)),
                  ]))),
          ]),
          const SizedBox(height: 16),
          _field(_name, 'الاسم', Icons.person_rounded),
          const SizedBox(height: 10),
          _field(_body, 'تفاصيل الشكوى', Icons.edit_note_rounded, lines: 4),
          const SizedBox(height: 18),
          GestureDetector(
            onTap: _busy ? null : _send,
            child: Container(height: 52,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFFFFE27A), C.gold]),
                borderRadius: BorderRadius.circular(R.md)),
              child: Center(child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.black))
                : Text('إرسال الشكوى', style: T.cairo(s: FS.md, w: FontWeight.w900, c: Colors.black))))),
          const SizedBox(height: 10),
          // ★ زر واتساب — يكتب الرسالة تلقائياً (المشكلة + الإيميل + الوقت + الباقة + الدفع)
          GestureDetector(
            onTap: _openWhatsApp,
            child: Container(height: 50,
              decoration: BoxDecoration(
                color: const Color(0x1A25D366),
                borderRadius: BorderRadius.circular(R.md),
                border: Border.all(color: const Color(0x4D25D366))),
              child: Center(child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.chat_rounded, color: Color(0xFF25D366), size: 19),
                const SizedBox(width: 8),
                Text('تواصل مع الدعم عبر المحادثة',
                    style: T.cairo(s: FS.sm, w: FontWeight.w800, c: const Color(0xFF25D366))),
              ])))),
        ]),
      ));
  }

  void _openWhatsApp() {
    final u = FirebaseAuth.instance.currentUser;
    final now = DateTime.now();
    String two(int x)=>x.toString().padLeft(2,'0');
    final time = '${now.year}/${two(now.month)}/${two(now.day)} ${two(now.hour)}:${two(now.minute)}';
    final sub = SubCompat.isPremium ? 'مشترك (بريميوم)' : 'غير مشترك';
    final msg = '🆘 *شكوى — $_cat*\n'
        '${_body.text.trim().isNotEmpty ? '📝 ${_body.text.trim()}\n' : ''}'
        '👤 ${_name.text.trim().isNotEmpty ? _name.text.trim() : '—'}\n'
        '📧 ${u?.email ?? '—'}\n'
        '🕒 وقت الطلب: $time\n'
        '💎 نوع الاشتراك: $sub';
    final wa = RC.whatsapp.replaceAll('+', '');
    if (wa.isNotEmpty) {
      launchUrl(Uri.parse('https://wa.me/$wa?text=${Uri.encodeComponent(msg)}'),
          mode: LaunchMode.externalApplication);
    }
  }

  Widget _success() => Column(mainAxisSize: MainAxisSize.min, children: [
    const SizedBox(height: 8),
    const Icon(Icons.check_circle_rounded, color: C.green, size: 56),
    const SizedBox(height: 14),
    Text('تم استلام شكواك', style: T.cairo(s: FS.xl, w: FontWeight.w900)),
    const SizedBox(height: 6),
    Text('رقم الشكوى', style: T.caption(c: C.textSec)),
    Text(_ticket, style: T.cairo(s: FS.lg, w: FontWeight.w900, c: C.gold)),
    const SizedBox(height: 20),
    GestureDetector(
      onTap: () => Navigator.pop(context),
      child: Container(height: 48,
        decoration: BoxDecoration(color: Colors.white.withOpacity(0.06),
          borderRadius: BorderRadius.circular(R.md), border: Border.all(color: Colors.white12)),
        child: Center(child: Text('تم', style: T.cairo(s: FS.md, w: FontWeight.w800, c: C.gold))))),
  ]);

  Widget _field(TextEditingController c, String hint, IconData icon, {int lines = 1}) =>
    Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: Colors.white.withOpacity(0.1))),
      child: TextField(
        controller: c, maxLines: lines, minLines: lines,
        style: T.cairo(s: FS.md, c: C.textPri),
        decoration: InputDecoration(
          hintText: hint, hintStyle: T.cairo(s: FS.sm, c: C.dim),
          prefixIcon: Icon(icon, color: C.gold, size: 19),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13))));
}


// ════════════════════════════════════════════════════════════
//  STATS PAGE — إحصائيات المشاهدة
// ════════════════════════════════════════════════════════════
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});
  @override State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  Map<String, dynamic> _stats = {};
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final history = WatchHistory.recentHistory.take(100).toList();
    // حساب إجمالي وقت المشاهدة من progress المحفوظة
    int totalSecs = 0;
    for (final h in history) {
      final posMs = WatchHistory.getProgressMs(h['id']?.toString() ?? '');
      totalSecs += posMs ~/ 1000;
    }
    final hours   = totalSecs ~/ 3600;
    final minutes = (totalSecs % 3600) ~/ 60;
    final movies  = history.where((h) => h['type'] == 'movie').length;
    final series  = history.where((h) => h['type'] == 'series').length;
    final live    = history.where((h) => h['type'] == 'live').length;
    final favs    = WL.all.length;
    if (mounted) setState(() {
      _stats = {
        'hours': hours, 'minutes': minutes,
        'movies': movies, 'series': series, 'live': live,
        'total': history.length, 'favs': favs,
      };
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: C.bg,
      appBar: AppBar(backgroundColor: C.bg,
        leading: IconButton(icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
            onPressed: () => Navigator.pop(context)),
        title: Text('إحصائياتي', style: TExtra.h2())),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: C.gold))
          : SingleChildScrollView(padding: const EdgeInsets.all(16), child: Column(children: [
              // Watch Time Hero
              Container(
                width: double.infinity, padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [C.gold.withOpacity(0.15), Colors.transparent]),
                  borderRadius: BorderRadius.circular(R.md),
                  border: Border.all(color: C.gold.withOpacity(0.3)),
                ),
                child: Column(children: [
                  Text('وقت المشاهدة الكلي', style: T.caption()),
                  const SizedBox(height: 8),
                  Text('${_stats['hours']}س ${_stats['minutes']}د',
                      style: TExtra.display(c: C.gold).copyWith(fontSize: FS.x3l)),
                ]),
              ),
              const SizedBox(height: 16),
              // Stats Grid
              GridView.count(
                shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.8,
                children: [
                  _statCard('🎬', 'أفلام شاهدتها', '${_stats['movies']}', CC.info),
                  _statCard('📺', 'مسلسلات', '${_stats['series']}', CExtra.live),
                  _statCard('📡', 'قنوات مباشرة', '${_stats['live']}', CC.success),
                  _statCard('❤️', 'المفضلة', '${_stats['favs']}', C.gold),
                ],
              ),
              const SizedBox(height: 16),
              // Last Watched
              if (WatchHistory.recentHistory.isNotEmpty) ...[
                Align(alignment: Alignment.centerRight,
                    child: Text('آخر ما شاهدت', style: TExtra.h2())),
                const SizedBox(height: 10),
                ...WatchHistory.recentHistory.take(5).map((h) {
                  final pct = WatchHistory.getPercent(h['id']?.toString() ?? '', 0);
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(color: C.surface, borderRadius: BorderRadius.circular(R.md)),
                    child: Row(children: [
                      const Icon(Icons.play_circle_outline_rounded, color: C.gold, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(h['name']?.toString() ?? '', style: T.cairo(s: FS.sm, w: FontWeight.w600), maxLines: 1),
                        if (pct > 0)
                          LinearProgressIndicator(value: pct, backgroundColor: CExtra.border, color: C.gold, minHeight: 2),
                      ])),
                      Text('${(pct * 100).round()}%', style: T.caption(c: C.gold)),
                    ]),
                  );
                }),
              ],
            ])),
    );
  }

  Widget _statCard(String emoji, String label, String value, Color color) =>
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(R.md),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(emoji, style: const TextStyle(fontSize: FS.xl)),
        const SizedBox(height: 4),
        Text(value, style: TExtra.mont(s: FS.xl, w: FontWeight.w700, c: color)),
        Text(label, style: T.caption(), textAlign: TextAlign.center),
      ]),
    );
}
