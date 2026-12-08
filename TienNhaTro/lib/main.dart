import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'connect_dialog.dart';
import 'models.dart';
import 'room_tab.dart';
import 'store.dart';
import 'auto_sync.dart';
import 'sync.dart';
import 'sync_dialog.dart';
import 'total_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  runApp(App(store: store));
}

class App extends StatelessWidget {
  final Store store;
  const App({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tiền Nhà Trọ',
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: messengerKey,
      locale: const Locale('vi'),
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF2E7D6B),
        useMaterial3: true,
      ),
      home: Home(store: store),
    );
  }
}

class Home extends StatefulWidget {
  final Store store;
  const Home({super.key, required this.store});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TabController _tabs =
      TabController(length: rooms.length + 1, vsync: this);
  late final SheetSync _sync = SheetSync(widget.store);
  bool _checking = false;

  Store get store => widget.store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _autoSync());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _autoSync();
  }

  DateTime? _lastAuto;

  /// Mở app / quay lại app (sheet là chuẩn):
  /// 1. Đẩy nốt thay đổi còn treo (lúc trước mất mạng).
  /// 2. So với sheet: khớp → snackbar; khác → popup, OK thì cập nhật app theo sheet.
  Future<void> _autoSync({bool force = false}) async {
    if (_checking || store.scriptUrl.isEmpty) return;
    final now = DateTime.now();
    if (!force &&
        _lastAuto != null &&
        now.difference(_lastAuto!).inSeconds < 20) {
      return;
    }
    _lastAuto = now;
    SyncDiff d;
    setState(() => _checking = true);
    try {
      await AutoSync.flush(store);
      d = await _sync.diff();
      if (d.isSame) {
        await _sync.markClean();
        toast('Đã đồng bộ với sheet ✓');
        return;
      }
    } catch (_) {
      toast('Không kiểm tra được sheet (mất mạng?)');
      return;
    } finally {
      if (mounted) setState(() => _checking = false);
    }
    if (!mounted) return;
    if (!await confirmSync(context, d, SyncMode.pull)) return;
    try {
      await _sync.applyPull(d);
      toast('Đã cập nhật theo sheet ✓');
    } catch (e) {
      toast('Lỗi: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _settings() => showConnectDialog(context, store);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Tiền Nhà Trọ'),
            actions: [
              ValueListenableBuilder<bool>(
                valueListenable: AutoSync.busy,
                builder: (_, pushing, _) => (pushing || _checking)
                    ? const Padding(
                        padding: EdgeInsets.all(14),
                        child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : const SizedBox.shrink(),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'check') _autoSync(force: true);
                  if (v == 'settings') _settings();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'check',
                      child: ListTile(
                          leading: Icon(Icons.sync),
                          title: Text('Kiểm tra với sheet'))),
                  PopupMenuItem(
                      value: 'settings',
                      child: ListTile(
                          leading: Icon(Icons.settings_outlined),
                          title: Text('Kết nối sheet'))),
                ],
              ),
            ],
            bottom: TabBar(
              controller: _tabs,
              isScrollable: MediaQuery.sizeOf(context).width < 520,
              tabAlignment: MediaQuery.sizeOf(context).width < 520
                  ? TabAlignment.start
                  : TabAlignment.fill,
              tabs: [
                for (final r in rooms) Tab(text: r.name),
                const Tab(text: 'Tổng'),
              ],
            ),
          ),
          body: TabBarView(
            controller: _tabs,
            children: [
              for (final r in rooms) RoomTab(store: store, room: r),
              TotalTab(store: store),
            ],
          ),
        );
      },
    );
  }
}
