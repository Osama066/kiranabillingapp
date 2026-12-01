import 'package:material_ui/material_ui.dart';

import 'screens/billing_screen.dart';
import 'screens/catalog_screen.dart';
import 'screens/settings_screen.dart';
import 'state/store_controller.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ScanBillApp());
}

class ScanBillApp extends StatefulWidget {
  const ScanBillApp({super.key});

  @override
  State<ScanBillApp> createState() => _ScanBillAppState();
}

class _ScanBillAppState extends State<ScanBillApp> {
  final StoreController _store = StoreController();

  @override
  void initState() {
    super.initState();
    _store.load();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ScanBill',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1D4ED8),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF1D4ED8),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
      ),
      home: _ScanBillShell(store: _store),
    );
  }
}

class _ScanBillShell extends StatefulWidget {
  const _ScanBillShell({required this.store});

  final StoreController store;

  @override
  State<_ScanBillShell> createState() => _ScanBillShellState();
}

class _ScanBillShellState extends State<_ScanBillShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.store,
      builder: (context, _) {
        final store = widget.store;
        if (!store.loaded) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final titles = [
          store.settings.shopName,
          'Catalog & Rates',
          'Shop Settings',
        ];

        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Icon(Icons.qr_code_scanner, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    titles[_tabIndex],
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            actions: [
              if (_tabIndex == 0 && store.settings.upiId.trim().isEmpty)
                TextButton.icon(
                  onPressed: () => setState(() => _tabIndex = 2),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFEF08A),
                  ),
                  icon: const Icon(Icons.warning_amber_rounded, size: 18),
                  label: const Text('Set UPI'),
                ),
            ],
          ),
          body: IndexedStack(
            index: _tabIndex,
            children: [
              BillingScreen(
                store: store,
                onGoToCatalog: () => setState(() => _tabIndex = 1),
                onGoToSettings: () => setState(() => _tabIndex = 2),
              ),
              CatalogScreen(
                store: store,
                onAddedToBill: () {
                  setState(() => _tabIndex = 0);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      duration: Duration(milliseconds: 900),
                      content: Text('Added item to current bill'),
                    ),
                  );
                },
              ),
              SettingsScreen(store: store),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tabIndex,
            onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
            destinations: [
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: store.cartItemCount > 0,
                  label: Text('${store.cartItemCount}'),
                  child: const Icon(Icons.point_of_sale_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: store.cartItemCount > 0,
                  label: Text('${store.cartItemCount}'),
                  child: const Icon(Icons.point_of_sale),
                ),
                label: 'Bill',
              ),
              const NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                selectedIcon: Icon(Icons.inventory_2),
                label: 'Catalog',
              ),
              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Settings',
              ),
            ],
          ),
        );
      },
    );
  }
}
