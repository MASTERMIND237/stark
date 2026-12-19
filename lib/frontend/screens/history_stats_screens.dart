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

class _BackupRestore extends StatefulWidget {
  const _BackupRestore({required this.api});
  final StarkApiClient api;

  @override
  State<_BackupRestore> createState() => _BackupRestoreState();
}

class _BackupRestoreState extends State<_BackupRestore> {
  bool creating = false;
  bool restoring = false;

  String _fileStamp() {
    final now = DateTime.now();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}';
  }

  Future<void> _createBackup() async {
    setState(() => creating = true);
    try {
      FrontendLog.info('Création sauvegarde complète');
      final data = await widget.api.createBackup();
      final encoded = const JsonEncoder.withIndent('  ').convert(data);
      final blob = html.Blob([encoded], 'application/json;charset=utf-8');
      final url = html.Url.createObjectUrlFromBlob(blob);
      html.AnchorElement(href: url)
        ..setAttribute('download', 'stark-sauvegarde-${_fileStamp()}.json')
        ..click();
      html.Url.revokeObjectUrl(url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sauvegarde téléchargée.')),
        );
      }
    } catch (error, stack) {
      FrontendLog.error('Création sauvegarde impossible', error, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Sauvegarde impossible : $error')),
        );
      }
    } finally {
      if (mounted) setState(() => creating = false);
    }
  }

  Future<void> _selectBackup() async {
    final input = html.FileUploadInputElement()
      ..accept = '.json,application/json';
    input.click();
    await input.onChange.first;
    final files = input.files;
    if (files == null || files.isEmpty || !mounted) return;
    final file = files.first;
    final reader = html.FileReader()..readAsText(file);
    await reader.onLoad.first;
    final content = reader.result;
    if (content is! String) {
      throw const FormatException('Le fichier sélectionné est illisible.');
    }
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic> ||
        decoded['format'] != 'stark-backup') {
      throw const FormatException(
        'Ce fichier ne semble pas être une sauvegarde Stark.',
      );
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restaurer cette sauvegarde ?'),
        content: Text(
          'Le contenu actuel de la base sera remplacé par les données du fichier « ${file.name} ». Cette action ne peut pas être annulée.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Garder les données actuelles'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Restaurer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => restoring = true);
    try {
      FrontendLog.info('Restauration sauvegarde sélectionnée', file.name);
      final result = await widget.api.restoreBackup(decoded);
      final counts = (result['counts'] as Map).entries
          .map((entry) => '${entry.value} ${entry.key}')
          .join(' · ');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restauration terminée. $counts')),
        );
      }
    } catch (error, stack) {
      FrontendLog.error('Restauration sauvegarde impossible', error, stack);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restauration impossible : $error')),
        );
      }
    } finally {
      if (mounted) setState(() => restoring = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Sauvegarde & restauration',
        style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
      ),
      const SizedBox(height: 8),
      const Text(
        'Protégez les produits, les stocks, les commandes et les historiques.',
        style: TextStyle(color: muted),
      ),
      const SizedBox(height: 20),
      _Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.cloud_download_outlined, color: orange, size: 30),
            const SizedBox(height: 10),
            const Text(
              'Créer une sauvegarde',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const Text(
              'Télécharge un fichier JSON contenant toutes les données enregistrées dans Stark. Conserve ce fichier dans un endroit sûr.',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: creating || restoring ? null : _createBackup,
              icon: const Icon(Icons.download),
              label: Text(creating ? 'Création…' : 'Télécharger la sauvegarde'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      _Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.settings_backup_restore, color: orange, size: 30),
            const SizedBox(height: 10),
            const Text(
              'Restaurer une sauvegarde',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 6),
            const Text(
              'Sélectionne un fichier JSON Stark déjà téléchargé. Une confirmation sera demandée avant le remplacement des données actuelles.',
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: creating || restoring
                  ? null
                  : () async {
                      try {
                        await _selectBackup();
                      } catch (error, stack) {
                        FrontendLog.error(
                          'Lecture fichier sauvegarde impossible',
                          error,
                          stack,
                        );
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Fichier invalide : $error'),
                            ),
                          );
                        }
                      }
                    },
              icon: const Icon(Icons.upload_file),
              label: Text(restoring ? 'Restauration…' : 'Choisir un fichier'),
            ),
          ],
        ),
      ),
    ],
  );
}

class _Stats extends StatefulWidget {
  const _Stats({required this.api});
  final StarkApiClient api;
  @override
  State<_Stats> createState() => _StatsState();
}

class _SalesReports extends StatefulWidget {
  const _SalesReports({required this.api});
  final StarkApiClient api;
  @override
  State<_SalesReports> createState() => _SalesReportsState();
}

class _SalesReportsState extends State<_SalesReports> {
  late DateTime from;
  late DateTime to;
  String format = 'pdf';
  Future<Map<String, dynamic>>? report;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    from = DateTime(now.year, now.month, now.day);
    to = from;
  }

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year.toString().substring(2)}';

  Future<void> _pick(bool start) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? from : to,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (start) {
        from = picked;
        if (to.isBefore(from)) to = from;
      } else {
        to = picked;
        if (to.isBefore(from)) from = to;
      }
      report = null;
    });
  }

  void _run() => setState(() {
    report = widget.api.salesReport(from: from, to: to);
  });

  void _downloadBytes(List<int> bytes, String filename, String mimeType) {
    final blob = html.Blob([bytes], mimeType);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    html.Url.revokeObjectUrl(url);
  }

  void _downloadCsv(Map<String, dynamic> data) {
    final rows = <List<String>>[
      ['Rapport de ventes', '${_date(from)} - ${_date(to)}'],
      ['CA brut', '${data['grossRevenue']}'],
      ['CA net', '${data['netRevenue']}'],
      ['Panier moyen', '${data['averageOrder']}'],
      ['Marge brute estimée', '${data['grossMargin']}'],
      [],
      [
        'Catégorie / produit',
        'CA net',
        'Coût d’achat',
        'Marge brute',
        'Quantité',
      ],
      for (final row
          in (data['categories'] as List).cast<Map<String, dynamic>>())
        [
          '${row['category']}',
          '${row['netRevenue']}',
          '${row['purchaseCost']}',
          '${row['grossMargin']}',
          '${row['quantity']}',
        ],
    ];
    final csv = const ListToCsvConverter(fieldDelimiter: ';').convert(rows);
    _downloadBytes(
      csv.codeUnits,
      'rapport-ventes-${from.toIso8601String().substring(0, 10)}.csv',
      'text/csv;charset=utf-8',
    );
  }

  Future<void> _downloadPdf(Map<String, dynamic> data) async {
    FrontendLog.info('Génération du rapport de ventes PDF');
    final categories = (data['categories'] as List)
        .cast<Map<String, dynamic>>();
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Header(level: 0, text: 'Rapport de ventes'),
          pw.Text('Période : ${_date(from)} - ${_date(to)}'),
          pw.SizedBox(height: 16),
          pw.Table.fromTextArray(
            headers: const ['Indicateur', 'Valeur'],
            data: [
              ['CA brut', '${data['grossRevenue']} F'],
              ['CA net', '${data['netRevenue']} F'],
              ['Panier moyen', '${data['averageOrder']} F'],
              ['Marge brute estimée', '${data['grossMargin']} F'],
              ['Commandes', '${data['orderCount']}'],
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text('Répartition par catégorie'),
          pw.SizedBox(height: 8),
          pw.Table.fromTextArray(
            headers: const [
              'Catégorie',
              'CA',
              'Coût achat',
              'Marge',
              'Quantité',
            ],
            data: [
              for (final row in categories)
                [
                  '${row['category']}',
                  '${row['netRevenue']} F',
                  '${row['purchaseCost']} F',
                  '${row['grossMargin']} F',
                  '${row['quantity']}',
                ],
            ],
          ),
          pw.SizedBox(height: 18),
          pw.Text(
            'Paiements : caisse ${(data['payments'] as Map)['cash'] ?? 0} F · Mobile Money ${(data['payments'] as Map)['mobile_money'] ?? 0} F',
          ),
        ],
      ),
    );
    _downloadBytes(
      await document.save(),
      'rapport-ventes-${from.toIso8601String().substring(0, 10)}.pdf',
      'application/pdf',
    );
  }

  @override
  Widget build(BuildContext context) {
    final current = report;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Rapports de vente',
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
            ),
            if (current != null)
              DropdownButton<String>(
                value: format,
                items: const [
                  DropdownMenuItem(value: 'pdf', child: Text('PDF')),
                  DropdownMenuItem(value: 'csv', child: Text('CSV')),
                ],
                onChanged: (value) => setState(() => format = value ?? 'pdf'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Générez un rapport détaillé sur une période sélectionnée.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 18),
        _Surface(
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              OutlinedButton.icon(
                onPressed: () => _pick(true),
                icon: const Icon(Icons.calendar_month),
                label: Text('Du ${_date(from)}'),
              ),
              OutlinedButton.icon(
                onPressed: () => _pick(false),
                icon: const Icon(Icons.calendar_month),
                label: Text('Au ${_date(to)}'),
              ),
              FilledButton.icon(
                onPressed: _run,
                icon: const Icon(Icons.assessment_outlined),
                label: const Text('Générer le rapport'),
              ),
              if (current != null)
                OutlinedButton.icon(
                  onPressed: () => current.then(
                    (data) => format == 'csv'
                        ? _downloadCsv(data)
                        : _downloadPdf(data),
                  ),
                  icon: Icon(
                    format == 'csv' ? Icons.download : Icons.picture_as_pdf,
                  ),
                  label: Text(
                    format == 'csv' ? 'Télécharger CSV' : 'Télécharger PDF',
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (current == null)
          const _Empty(
            message: 'Sélectionnez une période puis générez le rapport.',
          ),
        if (current != null)
          FutureBuilder<Map<String, dynamic>>(
            future: current,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting)
                return const _Loading();
              if (snapshot.hasError)
                return _Error(message: snapshot.error.toString());
              return _ReportView(data: snapshot.data!);
            },
          ),
      ],
    );
  }
}

class _ReportView extends StatelessWidget {
  const _ReportView({required this.data});
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final categories = (data['categories'] as List)
        .cast<Map<String, dynamic>>();
    final max = categories.fold<int>(
      0,
      (value, row) => math.max(value, row['netRevenue'] as int),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
                icon: Icons.point_of_sale,
                value: '${data['grossRevenue']} F',
                label: 'CA brut',
              ),
              _Metric(
                icon: Icons.receipt_long,
                value: '${data['netRevenue']} F',
                label: 'CA net',
              ),
              _Metric(
                icon: Icons.shopping_basket_outlined,
                value: '${data['averageOrder']} F',
                label: 'Panier moyen',
              ),
              _Metric(
                icon: Icons.trending_up,
                value: '${data['grossMargin']} F',
                label: 'Marge brute estimée',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Répartition par mode de paiement',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 12),
              Text('Caisse : ${(data['payments'] as Map)['cash'] ?? 0} F'),
              Text(
                'Mobile Money : ${(data['payments'] as Map)['mobile_money'] ?? 0} F',
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CA net par catégorie',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 14),
              if (categories.isEmpty)
                const Text(
                  'Aucune vente sur cette période.',
                  style: TextStyle(color: muted),
                ),
              for (final row in categories)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      SizedBox(width: 100, child: Text('${row['category']}')),
                      Expanded(
                        child: LinearProgressIndicator(
                          value: max == 0
                              ? 0
                              : (row['netRevenue'] as int) / max,
                          minHeight: 12,
                          color: orange,
                          backgroundColor: const Color(0xFFFFE5D6),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('${row['netRevenue']} F'),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _Surface(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Détail catégorie / produit',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              for (final row in categories)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('${row['category']}'),
                  subtitle: Text(
                    '${row['quantity']} unité(s) · coût ${row['purchaseCost']} F',
                  ),
                  trailing: Text(
                    '${row['netRevenue']} F',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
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
