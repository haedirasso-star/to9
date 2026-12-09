part of '../main.dart';

// ════════════════════════════════════════════════════════════════════
//  الغلاف: الرئيسية (ومعها أقسام مباشر/أفلام/مسلسلات في الأعلى) · بحث · ريلز · المزيد
// ════════════════════════════════════════════════════════════════════
final ValueNotifier<int> shellTab = ValueNotifier(0);

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();

  static void go(int i) => shellTab.value = i;
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _idx = 0;
  final Set<int> _built = {0};   // الصفحات تُبنى عند أول زيارة فقط (فتح أسرع)

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    shellTab.value = 0;
    shellTab.addListener(_onTab);
    Xt.loadAll();
    Reels.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    shellTab.removeListener(_onTab);
    super.dispose();
  }

  DateTime _lastResume = DateTime.now();
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && DateTime.now().difference(_lastResume).inMinutes >= 30) {
      _lastResume = DateTime.now();
      Reels.load();
    }
  }

  void _onTab() {
    final i = shellTab.value;
    if (i == _idx || !mounted) return;
    HapticFeedback.selectionClick();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _idx = i; _built.add(i); });
  }

  Widget _page(int i) => switch (i) {
        0 => const HomePage(),
        1 => const LivePage(),
        2 => const BrowsePage(type: 'movie'),
        3 => const BrowsePage(type: 'series'),
        4 => const SearchPage(),
        5 => const ReelsTab(),
        _ => const MorePage(),
      };

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _idx == 0,
        onPopInvokedWithResult: (didPop, _) { if (!didPop) Shell.go(0); },
        child: Scaffold(
          backgroundColor: C.bg,
          extendBody: true,
          body: IndexedStack(index: _idx, children: [
            for (var i = 0; i < 7; i++)
              _built.contains(i) ? TickerMode(enabled: i == _idx, child: _page(i)) : const SizedBox.shrink(),
          ]),
          bottomNavigationBar: _nav(),
        ),
      );

  Widget _nav() {
    final bottom = MediaQuery.of(context).padding.bottom;
    final reels = _idx == 5;
    return Container(
      padding: EdgeInsets.only(bottom: bottom),
      decoration: BoxDecoration(
        color: reels ? Colors.black.withValues(alpha: .55) : const Color(0xF2050507),
        border: const Border(top: BorderSide(color: Color(0xFF1C1C21), width: .8)),
      ),
      child: SizedBox(height: 62, child: Row(children: [
        _btn(0, _idx <= 3, Icons.home_rounded, Icons.home_outlined, 'الرئيسية'),
        _btn(4, _idx == 4, Icons.search_rounded, Icons.search_rounded, 'بحث'),
        _btn(5, _idx == 5, Icons.slow_motion_video_rounded, Icons.slow_motion_video_outlined, 'ريلز'),
        _btn(6, _idx == 6, Icons.grid_view_rounded, Icons.grid_view_outlined, 'المزيد'),
      ])),
    );
  }

  Widget _btn(int i, bool on, IconData a, IconData b, String label) => Expanded(child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => Shell.go(i),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          AnimatedScale(scale: on ? 1.08 : 1, duration: const Duration(milliseconds: 220),
              child: Icon(on ? a : b, size: 25, color: on ? C.gold : Colors.white.withValues(alpha: .55))),
          const SizedBox(height: 3),
          Text(label, style: T.cairo(s: FS.sm, w: on ? FontWeight.w800 : FontWeight.w500, c: on ? C.gold : Colors.white.withValues(alpha: .55))),
        ]),
      ));
}
