part of '../app.dart';

class _History extends StatelessWidget {
  const _History({required this.api});
  final StarkApiClient api;

  String _label(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    const months = [
      'janvier',
      'février',
      'mars',
      'avril',
      'mai',
      'juin',
      'juillet',
      'août',
      'septembre',
      'octobre',
      'novembre',
      'décembre',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: api.salesHistory(days: 90),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting)
        return const _Loading();
      if (snapshot.hasError) return _Error(message: snapshot.error.toString());
      final days = snapshot.data!;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Historiques',
            style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          const Text(
            'Journal des ventes validées, classé par jour.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 20),
          if (days.isEmpty) const _Empty(message: 'Aucune vente enregistrée.'),
          for (final day in days)
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(cardRadius),
                side: cardBorder,
              ),
              child: ExpansionTile(
                title: Text(
                  _label('${day['date']}'),
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(
                  '${day['orderCount']} vente(s) · ${day['revenue']} F',
                  style: const TextStyle(color: muted),
                ),
                children: [
                  for (final order in (day['orders'] as List).cast<Map>())
                    ListTile(
                      dense: true,
                      title: Text(
                        'Commande #${order['groupNumber']} · ${order['totalAmount']} F',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        (order['items'] as List)
                            .map(
                              (item) =>
                                  '${item['quantity']} × ${item['productName']}',
                            )
                            .join('\n'),
                      ),
                      trailing: Text(
                        '${order['createdAt']}'.toString().substring(11, 16),
                      ),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}

class _Stats extends StatefulWidget {
  const _Stats({required this.api});
  final StarkApiClient api;
  @override
  State<_Stats> createState() => _StatsState();
}

class _StatsState extends State<_Stats> {
  String period = 'week';
  late Future<Map<String, dynamic>> future;
  @override
  void initState() {
    super.initState();
    future = widget.api.analytics(period: period);
  }

  void _changePeriod(String value) => setState(() {
    period = value;
    future = widget.api.analytics(period: value);
  });

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting)
        return const _Loading();
      if (snapshot.hasError) return _Error(message: snapshot.error.toString());
      final data = snapshot.data!;
      final categories = (data['categories'] as List)
          .cast<Map<String, dynamic>>();
      final series = (data['salesByPeriod'] as List)
          .cast<Map<String, dynamic>>();
      final top = (data['topProducts'] as List).cast<Map<String, dynamic>>();
      final least = (data['leastProducts'] as List)
          .cast<Map<String, dynamic>>();
      final variance = (data['stockVariance'] as List)
          .cast<Map<String, dynamic>>();
      final turnover = (data['stockTurnover'] as List)
          .cast<Map<String, dynamic>>();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Statistiques',
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
              ),
              DropdownButton<String>(
                value: period,
                items: const [
                  DropdownMenuItem(value: 'day', child: Text('Jour')),
                  DropdownMenuItem(value: 'week', child: Text('Semaine')),
                  DropdownMenuItem(value: 'year', child: Text('Année')),
                ],
                onChanged: (value) {
                  if (value != null) _changePeriod(value);
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Analyse persistante des ventes, du stock et des écarts d’inventaire.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (_, c) => GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: c.maxWidth >= 800 ? 4 : 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.2,
              children: [
                _Metric(
                  icon: Icons.bar_chart,
                  value: '${data['revenue']} F',
                  label: 'Chiffre d’affaires',
                ),
                _Metric(
                  icon: Icons.receipt_long_outlined,
                  value: '${data['orderCount']}',
                  label: 'Ventes',
                ),
                _Metric(
                  icon: Icons.shopping_cart_outlined,
                  value: '${data['averageOrder']} F',
                  label: 'Panier moyen',
                ),
                _Metric(
                  icon: Icons.autorenew,
                  value:
                      '${turnover.isEmpty ? 0 : turnover.first['soldQuantity']}',
                  label: 'Articles écoulés',
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (_, c) {
              final wide = c.maxWidth >= 800;
              final bars = _StatPanel(
                title: 'Ventes par catégorie',
                child: _AnalyticsBarChart(items: categories),
              );
              final pie = _StatPanel(
                title: 'Répartition des ventes',
                child: _AnalyticsPieChart(items: categories),
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: bars),
                        const SizedBox(width: 12),
                        Expanded(child: pie),
                      ],
                    )
                  : Column(children: [bars, const SizedBox(height: 12), pie]);
            },
          ),
          const SizedBox(height: 12),
          _StatPanel(
            title: 'Évolution des ventes',
            child: _AnalyticsLineChart(items: series),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (_, c) {
              final wide = c.maxWidth >= 800;
              final most = _RankingPanel(
                title: 'Boissons les plus vendues',
                items: top,
                empty: 'Aucune vente sur cette période.',
              );
              final leastPanel = _RankingPanel(
                title: 'Boissons les moins vendues',
                items: least,
                empty: 'Aucune donnée.',
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: most),
                        const SizedBox(width: 12),
                        Expanded(child: leastPanel),
                      ],
                    )
                  : Column(
                      children: [most, const SizedBox(height: 12), leastPanel],
                    );
            },
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (_, c) {
              final wide = c.maxWidth >= 800;
              final stock = _StockAnalysisPanel(
                title: 'Écart stock théorique / réel',
                items: variance,
                variance: true,
              );
              final speed = _StockAnalysisPanel(
                title: 'Vitesse de renouvellement',
                items: turnover,
                variance: false,
              );
              return wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: stock),
                        const SizedBox(width: 12),
                        Expanded(child: speed),
                      ],
                    )
                  : Column(
                      children: [stock, const SizedBox(height: 12), speed],
                    );
            },
          ),
        ],
      );
    },
  );
}

class _StatPanel extends StatelessWidget {
  const _StatPanel({required this.title, required this.child});
  final String title;
  final Widget child;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _RankingPanel extends StatelessWidget {
  const _RankingPanel({
    required this.title,
    required this.items,
    required this.empty,
  });
  final String title;
  final List<Map<String, dynamic>> items;
  final String empty;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty) Text(empty, style: const TextStyle(color: muted)),
        for (final item in items.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${item['name']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${item['quantity']} unités',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Text(
                  '${item['category']}',
                  style: const TextStyle(color: muted, fontSize: 11),
                ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _StockAnalysisPanel extends StatelessWidget {
  const _StockAnalysisPanel({
    required this.title,
    required this.items,
    required this.variance,
  });
  final String title;
  final List<Map<String, dynamic>> items;
  final bool variance;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const Text('Aucune donnée.', style: TextStyle(color: muted)),
        for (final item in items.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 9),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${item['name']}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  variance
                      ? '${item['actualStock']} / ${item['theoreticalStock']}'
                      : '${(item['turnoverRate'] as num).toStringAsFixed(2)}×',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: variance && item['variance'] != 0 ? orange : ink,
                  ),
                ),
                if (variance)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Text(
                      'écart ${item['variance']}',
                      style: const TextStyle(color: muted, fontSize: 11),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
}

class _AnalyticsBarChart extends StatelessWidget {
  const _AnalyticsBarChart({required this.items});
  final List<Map<String, dynamic>> items;
  @override
  Widget build(BuildContext context) {
    final maxValue = items.isEmpty
        ? 1
        : items
              .map((e) => e['quantity'] as int)
              .reduce((a, b) => a > b ? a : b);
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final item in items.take(6))
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${item['quantity']}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          heightFactor: (item['quantity'] as int) / maxValue,
                          widthFactor: .7,
                          child: Container(
                            decoration: BoxDecoration(
                              color: orange,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${item['category']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10, color: muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AnalyticsPieChart extends StatelessWidget {
  const _AnalyticsPieChart({required this.items});
  final List<Map<String, dynamic>> items;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 190,
    child: Row(
      children: [
        SizedBox(
          width: 150,
          height: 150,
          child: CustomPaint(painter: _PiePainter(items)),
        ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final item in items.take(6))
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    '${item['category']} · ${item['quantity']}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AnalyticsLineChart extends StatelessWidget {
  const _AnalyticsLineChart({required this.items});
  final List<Map<String, dynamic>> items;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 220,
    child: CustomPaint(
      painter: _LinePainter(items),
      child: const SizedBox.expand(),
    ),
  );
}

class _PiePainter extends CustomPainter {
  _PiePainter(this.items);
  final List<Map<String, dynamic>> items;
  final colors = const [
    orange,
    Colors.blueGrey,
    Colors.green,
    Colors.amber,
    Colors.redAccent,
    Colors.indigo,
  ];
  @override
  void paint(Canvas canvas, Size size) {
    final total = items.fold<int>(
      0,
      (sum, item) => sum + (item['quantity'] as int),
    );
    if (total == 0) return;
    var start = -math.pi / 2;
    final rect = Offset.zero & size;
    for (var i = 0; i < items.length && i < colors.length; i++) {
      final sweep = ((items[i]['quantity'] as int) / total) * math.pi * 2;
      canvas.drawArc(
        rect.deflate(5),
        start,
        sweep,
        true,
        Paint()..color = colors[i],
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PiePainter oldDelegate) =>
      oldDelegate.items != items;
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.items);
  final List<Map<String, dynamic>> items;
  @override
  void paint(Canvas canvas, Size size) {
    final values = items.map((item) => item['sales'] as int).toList();
    if (values.isEmpty) return;
    final maxValue = values.reduce((a, b) => a > b ? a : b).clamp(1, 999999);
    final paint = Paint()
      ..color = orange
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : i * size.width / (values.length - 1);
      final y = size.height - 20 - (values[i] / maxValue) * (size.height - 40);
      if (i == 0)
        path.moveTo(x, y);
      else
        path.lineTo(x, y);
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = orange);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) =>
      oldDelegate.items != items;
}
