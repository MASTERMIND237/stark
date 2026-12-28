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
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: border),
              borderRadius: BorderRadius.circular(10),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 620;
                final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Bonjour !',
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Bonne journée au bar.',
                      style: TextStyle(color: muted),
                    ),
                    const SizedBox(height: 22),
                    const Text(
                      'CHIFFRE D’AFFAIRES DU JOUR',
                      style: TextStyle(
                        color: muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      data == null ? '—' : '${data['revenue']} F',
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    ),
                  ],
                );
                final actions = Column(
                  crossAxisAlignment: compact
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.end,
                  children: [
                    _Status(api: widget.api),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: closing ? null : _closeDay,
                      icon: const Icon(Icons.lock_clock_outlined),
                      label: Text(closing ? 'Clôture…' : 'Clôturer la journée'),
                    ),
                  ],
                );
                return compact
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          heading,
                          const SizedBox(height: 18),
                          actions,
                        ],
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [heading, actions],
                      );
              },
            ),
          ),
          const SizedBox(height: 16),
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
        _showNotice(
          context,
          'Journée clôturée. Les commandes sont archivées.',
          kind: _NoticeKind.success,
          duration: const Duration(seconds: 6),
          action: SnackBarAction(label: 'ANNULER', onPressed: _undoCloseDay),
        );
        _undoTimer?.cancel();
        final generation = ++_undoGeneration;
        _undoTimer = Timer(const Duration(seconds: 6), () {
          if (generation == _undoGeneration && mounted) {
            FrontendLog.info('Fenêtre d’annulation de clôture expirée');
          }
        });
      }
    } catch (error, stack) {
      FrontendLog.error('Clôture de journée impossible', error, stack);
      if (mounted)
        _showNotice(
          context,
          'Clôture impossible : $error',
          kind: _NoticeKind.error,
        );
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
      _showNotice(
        context,
        'Clôture de journée annulée.',
        kind: _NoticeKind.success,
      );
    } catch (error, stack) {
      FrontendLog.error('Annulation de clôture impossible', error, stack);
      if (mounted)
        _showNotice(
          context,
          'Annulation impossible : $error',
          kind: _NoticeKind.error,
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
          color: online ? successTint : informationTint,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Icon(Icons.circle, size: 8, color: online ? success : information),
            const SizedBox(width: 7),
            Text(
              online
                  ? 'Serveur en ligne'
                  : s.connectionState == ConnectionState.waiting
                  ? 'Connexion…'
                  : 'Serveur hors ligne',
              style: TextStyle(
                fontSize: 12,
                color: online ? success : information,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
    },
  );
}
