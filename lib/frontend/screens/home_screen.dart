part of '../app.dart';

class _Home extends StatefulWidget {
  const _Home({
    required this.api,
    required this.onTab,
    required this.onDayClosed,
  });
  final StarkApiClient api;
  final ValueChanged<int> onTab;
  final VoidCallback onDayClosed;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  bool closing = false;
  Timer? _undoTimer;
  int _undoGeneration = 0;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: widget.api.dashboard(),
    builder: (context, snapshot) {
      final data = snapshot.data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bonjour !',
                    style: TextStyle(fontSize: 29, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 4),
                  Text('Bonne journée au bar.', style: TextStyle(color: muted)),
                ],
              ),
              _Status(api: widget.api),
            ],
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: closing ? null : _closeDay,
              icon: const Icon(Icons.lock_clock_outlined),
              label: Text(closing ? 'Clôture…' : 'Clôturer la journée'),
            ),
          ),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (_, c) => GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: c.maxWidth > 700 ? 4 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.2,
              children: [
                _Metric(
                  icon: Icons.people_alt_outlined,
                  value: data == null ? '—' : '${data['orderCount']}',
                  label: 'Commandes aujourd’hui',
                ),
                _Metric(
                  icon: Icons.bar_chart,
                  value: data == null ? '—' : '${data['revenue']} F',
                  label: 'Ventes du jour',
                ),
                _Metric(
                  icon: Icons.shopping_cart_outlined,
                  value: data == null ? '—' : '${data['averageOrder']} F',
                  label: 'Panier moyen',
                ),
                const _Metric(
                  icon: Icons.warning_amber_rounded,
                  value: '—',
                  label: 'Alertes stock',
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          _SectionTitle(
            title: 'Commandes actives',
            action: 'Voir tout',
            onTap: () => widget.onTab(1),
          ),
          const SizedBox(height: 10),
          _Groups(api: widget.api),
          const SizedBox(height: 28),
          _SectionTitle(
            title: 'Produits populaires',
            action: 'Voir le stock',
            onTap: () => widget.onTab(2),
          ),
          const SizedBox(height: 10),
          _Products(api: widget.api),
        ],
      );
    },
  );

  Future<void> _closeDay() async {
    setState(() => closing = true);
    try {
      await widget.api.closeBusinessDay();
      widget.onDayClosed();
      if (mounted) {
        FrontendLog.info('Journée clôturée avec succès');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text(
              'Journée clôturée. Les commandes sont archivées.',
            ),
            duration: const Duration(seconds: 15),
            action: SnackBarAction(label: 'ANNULER', onPressed: _undoCloseDay),
          ),
        );
        _undoTimer?.cancel();
        final generation = ++_undoGeneration;
        _undoTimer = Timer(const Duration(seconds: 15), () {
          if (generation == _undoGeneration && mounted) {
            FrontendLog.info('Fenêtre d’annulation de clôture expirée');
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          }
        });
      }
    } catch (error, stack) {
      FrontendLog.error('Clôture de journée impossible', error, stack);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Clôture impossible : $error')));
    } finally {
      if (mounted) setState(() => closing = false);
    }
  }

  Future<void> _undoCloseDay() async {
    _undoTimer?.cancel();
    _undoGeneration++;
    FrontendLog.info('Annulation de la clôture de journée');
    try {
      await widget.api.undoCloseBusinessDay();
      if (!mounted) return;
      widget.onDayClosed();
      FrontendLog.info('Clôture de journée annulée avec succès');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Clôture de journée annulée.')),
      );
    } catch (error, stack) {
      FrontendLog.error('Annulation de clôture impossible', error, stack);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Annulation impossible : $error')),
        );
    }
  }
}

class _Status extends StatelessWidget {
  const _Status({required this.api});
  final StarkApiClient api;
  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: api.health(),
    builder: (_, s) {
      final online = s.hasData && s.data?['status'] == 'ok';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        decoration: BoxDecoration(
          color: online ? const Color(0xFFE7F8EC) : const Color(0xFFFFEFE8),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(Icons.circle, size: 8, color: online ? Colors.green : orange),
            const SizedBox(width: 7),
            Text(
              online
                  ? 'Serveur en ligne'
                  : s.connectionState == ConnectionState.waiting
                  ? 'Connexion…'
                  : 'Serveur hors ligne',
              style: TextStyle(
                fontSize: 12,
                color: online ? Colors.green : orange,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    },
  );
}
