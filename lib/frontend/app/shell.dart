part of '../app.dart';

class StarkApp extends StatelessWidget {
  const StarkApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Stark — Gestion du bar',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: orange),
      scaffoldBackgroundColor: canvas,
      useMaterial3: true,
      fontFamily: 'Arial',
      cardTheme: const CardThemeData(color: Colors.white, elevation: 0),
      dialogTheme: DialogThemeData(
        backgroundColor: Colors.white,
        elevation: 14,
        shadowColor: const Color(0x26000000),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFD5D5D5), width: 1.5),
        ),
        titleTextStyle: const TextStyle(
          color: ink,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD5D5D5)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD5D5D5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: orange, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.hovered) ? orangeHover : orange,
          ),
          foregroundColor: const WidgetStatePropertyAll(Colors.white),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.hovered) ? Colors.black : ink,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.hovered)
                ? const Color(0xFFE5E5E5)
                : Colors.white,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.hovered)
                  ? Colors.black
                  : border,
            ),
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.hovered) ? orangeHover : muted,
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.hovered)
                ? const Color(0xFFFFF2EA)
                : Colors.transparent,
          ),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: informationTint,
        contentTextStyle: const TextStyle(color: information),
        actionTextColor: information,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: Color(0xFFC9D8F5)),
        ),
      ),
    ),
    home: const BarWebShell(),
  );
}

class BarWebShell extends StatefulWidget {
  const BarWebShell({super.key});
  @override
  State<BarWebShell> createState() => _BarWebShellState();
}

class _BarWebShellState extends State<BarWebShell> {
  int tab = 0;
  int refreshToken = 0;
  final api = StarkApiClient(baseUrl: _apiUrl());
  static const labels = [
    'Accueil',
    'Commandes',
    'Stock',
    'Historiques',
    'Sauvegarde',
    'Statistiques',
    'Rapports de vente',
  ];
  @override
  void dispose() {
    api.close();
    super.dispose();
  }

  Future<void> _createGroup() async {
    final groupId = await showDialog<String>(
      context: context,
      builder: (_) => _CreateGroupDialog(api: api),
    );
    if (groupId == null || !mounted) return;
    setState(() {
      tab = 1;
      refreshToken++;
    });
    await showDialog<bool>(
      context: context,
      builder: (_) => _OrderDialog(api: api, initialGroupId: groupId),
    );
    if (mounted) setState(() => refreshToken++);
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 820;
    return Scaffold(
      appBar: mobile
          ? AppBar(
              title: Text(
                'Stark · ${labels[tab]}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              backgroundColor: Colors.white,
              surfaceTintColor: Colors.white,
            )
          : null,
      body: Row(
        children: [
          if (!mobile)
            _SideBar(tab: tab, onTab: (v) => setState(() => tab = v)),
          Expanded(
            child: _Content(
              key: ValueKey(refreshToken),
              tab: tab,
              api: api,
              onTab: (v) => setState(() => tab = v),
              onDayClosed: () => setState(() => refreshToken++),
            ),
          ),
        ],
      ),
      bottomNavigationBar: mobile
          ? NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (v) => setState(() => tab = v),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.home_outlined),
                  label: 'Accueil',
                ),
                NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined),
                  label: 'Commandes',
                ),
                NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined),
                  label: 'Stock',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history),
                  label: 'Historique',
                ),
                NavigationDestination(
                  icon: Icon(Icons.backup_outlined),
                  label: 'Sauvegarde',
                ),
                NavigationDestination(
                  icon: Icon(Icons.bar_chart_outlined),
                  label: 'Stats',
                ),
                NavigationDestination(
                  icon: Icon(Icons.description_outlined),
                  label: 'Rapports',
                ),
              ],
            )
          : null,
    );
  }
}

String _apiUrl() {
  const configured = String.fromEnvironment('STARK_API_URL');
  if (configured.isNotEmpty) return configured;
  // The native Windows backend binds IPv4 loopback. Avoid `localhost` here:
  // Wine and some Windows resolver configurations can prefer ::1.
  if (Uri.base.scheme == 'file') return 'http://127.0.0.1:8080';
  final host = Uri.base.host;
  final safeHost = host.isEmpty || host == '0.0.0.0' ? 'localhost' : host;
  return 'http://$safeHost:8080';
}

class _SideBar extends StatelessWidget {
  const _SideBar({required this.tab, required this.onTab});
  final int tab;
  final ValueChanged<int> onTab;
  @override
  Widget build(BuildContext context) => Container(
    width: 238,
    color: Colors.white,
    padding: const EdgeInsets.fromLTRB(14, 24, 14, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.only(left: 12, bottom: 32),
          child: Text(
            'stark.',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: -1.5,
            ),
          ),
        ),
        _SidebarSection(
          title: 'Gestion',
          items: const [
            (Icons.home_outlined, 'Accueil', 0),
            (Icons.receipt_long_outlined, 'Commandes', 1),
            (Icons.inventory_2_outlined, 'Stock', 2),
          ],
          selected: tab,
          onTab: onTab,
        ),
        const SizedBox(height: 8),
        _SidebarSection(
          title: 'Suivi',
          items: const [
            (Icons.history, 'Historiques', 3),
            (Icons.bar_chart_outlined, 'Statistiques', 5),
            (Icons.description_outlined, 'Rapports de vente', 6),
          ],
          selected: tab,
          onTab: onTab,
        ),
        const Spacer(),
        const Divider(),
        _SidebarSection(
          title: 'Administration',
          items: const [(Icons.backup_outlined, 'Sauvegarde', 4)],
          selected: tab,
          onTab: onTab,
          extra: _Nav(
            icon: Icons.settings_outlined,
            label: 'Paramètres',
            onTap: () {},
          ),
        ),
      ],
    ),
  );
}

class _SidebarSection extends StatelessWidget {
  const _SidebarSection({
    required this.title,
    required this.items,
    required this.selected,
    required this.onTab,
    this.extra,
  });
  final String title;
  final List<(IconData, String, int)> items;
  final int selected;
  final ValueChanged<int> onTab;
  final Widget? extra;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned.fill(
        child: CustomPaint(painter: _SidebarBracketPainter(color: border)),
      ),
      Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 0, 5),
              child: Text(
                title,
                style: const TextStyle(
                  color: muted,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            for (final item in items)
              _Nav(
                icon: item.$1,
                label: item.$2,
                active: selected == item.$3,
                onTap: () => onTab(item.$3),
              ),
            if (extra != null) extra!,
          ],
        ),
      ),
    ],
  );
}

class _SidebarBracketPainter extends CustomPainter {
  const _SidebarBracketPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final path = Path()
      ..moveTo(1, 40)
      ..lineTo(1, size.height - 10)
      ..quadraticBezierTo(1, size.height - 2, 9, size.height - 2);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SidebarBracketPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _Nav extends StatelessWidget {
  const _Nav({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: ListTile(
        onTap: onTap,
        dense: true,
        hoverColor: active ? const Color(0xFFFFE5D4) : surfaceSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        tileColor: active ? const Color(0xFFFFE5D4) : null,
        leading: Icon(icon, size: 20, color: active ? orange : ink),
        title: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? orange : ink,
          ),
        ),
      ),
    ),
  );
}

class _Content extends StatelessWidget {
  const _Content({
    super.key,
    required this.tab,
    required this.api,
    required this.onTab,
    required this.onDayClosed,
  });
  final int tab;
  final StarkApiClient api;
  final ValueChanged<int> onTab;
  final VoidCallback onDayClosed;
  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(28, 12, 28, 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 1200,
          minHeight: MediaQuery.sizeOf(context).height - top - 24,
        ),
        child: switch (tab) {
          1 => _Orders(api: api, onTab: onTab),
          2 => _ProductCatalog(api: api),
          3 => _History(api: api),
          4 => _BackupRestore(api: api),
          5 => _Stats(api: api),
          6 => _SalesReports(api: api),
          _ => _Home(api: api, onTab: onTab, onDayClosed: onDayClosed),
        },
      ),
    );
  }
}
