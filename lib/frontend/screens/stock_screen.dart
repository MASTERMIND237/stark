part of '../app.dart';

class _Groups extends StatelessWidget {
  const _Groups({
    required this.api,
    this.detailed = false,
    this.onAddOrder,
    this.onChanged,
    this.status = 'active',
  });
  final StarkApiClient api;
  final bool detailed;
  final ValueChanged<String>? onAddOrder;
  final VoidCallback? onChanged;
  final String status;
  @override
  Widget build(BuildContext context) {
    final future = status == 'all'
        ? Future.wait([
            api.groups(status: 'active'),
            api.groups(status: 'closed'),
          ]).then((parts) => [...parts[0], ...parts[1]])
        : api.groups(status: status);
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const _Loading();
        if (snapshot.hasError)
          return _Error(message: snapshot.error.toString());
        final groups = snapshot.data!;
        if (groups.isEmpty)
          return const _Empty(message: 'Aucun groupe dans ce filtre.');
        return _Surface(
          child: Column(
            children: [
              for (final group in groups)
                ListTile(
                  onTap: detailed
                      ? () => showDialog(
                          context: context,
                          barrierColor: Colors.transparent,
                          builder: (_) => _GroupDetailsDialogLive(
                            api: api,
                            groupId: group['id'] as String,
                            onChanged: onChanged,
                          ),
                        )
                      : null,
                  leading: Icon(
                    Icons.people_alt_outlined,
                    color: group['status'] == 'closed' ? muted : orange,
                  ),
                  title: Text(
                    'Commande #${group['displayNumber']} ${group['name'] ?? ''}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(
                    '${group['peopleCount'] ?? '—'} personne(s) · ${group['status'] == 'closed' ? 'Commande clôturée' : 'Commande active'}',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${group['totalAmount']} F',
                        style: const TextStyle(fontWeight: FontWeight.w900),
                      ),
                      if (detailed && group['status'] != 'closed')
                        IconButton(
                          tooltip: 'Ajouter une commande',
                          onPressed: () =>
                              onAddOrder?.call(group['id'] as String),
                          icon: const Icon(
                            Icons.add_circle_outline,
                            color: orange,
                          ),
                        ),
                      if (detailed) const Icon(Icons.chevron_right),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _ProductCatalog extends StatefulWidget {
  const _ProductCatalog({required this.api});
  final StarkApiClient api;
  @override
  State<_ProductCatalog> createState() => _ProductCatalogState();
}

class _ProductCatalogState extends State<_ProductCatalog> {
  int refresh = 0;
  String stockFilter = 'all';
  String categoryFilter = 'Toutes';

  Future<void> _edit([Map<String, dynamic>? product]) async {
    final result = await showDialog<bool>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (_) => _ProductDialog(api: widget.api, product: product),
    );
    if (result == true && mounted) setState(() => refresh++);
  }

  Future<void> _movement(Map<String, dynamic> product, String type) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _StockMovementDialog(api: widget.api, product: product, type: type),
    );
    if (result == true && mounted) setState(() => refresh++);
  }

  Future<void> _delete(Map<String, dynamic> product) async {
    final id = product['id'] as String;
    final name = '${product['name']}';
    try {
      await widget.api.deleteProduct(id);
      if (!mounted) return;
      setState(() => refresh++);
      _showNotice(
        context,
        '« $name » supprimé du catalogue.',
        kind: _NoticeKind.success,
        duration: const Duration(seconds: 15),
        action: SnackBarAction(
          label: 'ANNULER',
          onPressed: () => _restoreDeleted(id, name),
        ),
      );
    } catch (error, stack) {
      FrontendLog.error('Suppression du produit impossible', error, stack);
      if (mounted) {
        _showNotice(
          context,
          'Suppression impossible : $error',
          kind: _NoticeKind.error,
        );
      }
    }
  }

  Future<void> _restoreDeleted(String id, String name) async {
    try {
      await widget.api.restoreProduct(id);
      if (!mounted) return;
      setState(() => refresh++);
      _showNotice(context, '« $name » restauré.', kind: _NoticeKind.success);
    } catch (error, stack) {
      FrontendLog.error('Restauration du produit impossible', error, stack);
      if (mounted) {
        _showNotice(
          context,
          'Restauration impossible : $error',
          kind: _NoticeKind.error,
        );
      }
    }
  }

  Future<void> _history() async {
    await showDialog(
      context: context,
      builder: (_) => _MovementHistoryDialog(api: widget.api),
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Catalogue et stock',
              style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _history,
                  icon: const Icon(Icons.history),
                  label: const Text('Historique'),
                ),
                FilledButton.icon(
                  onPressed: () => _edit(),
                  icon: const Icon(Icons.add),
                  label: const Text('Nouveau produit'),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Gérez les produits et les quantités réellement disponibles.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 8,
          children: [
            for (final option in const [
              ('all', 'Tous'),
              ('low', 'Stock faible'),
              ('empty', 'Épuisés'),
            ])
              ChoiceChip(
                label: Text(option.$2),
                selected: stockFilter == option.$1,
                selectedColor: const Color(0xFFFFE5D6),
                onSelected: (_) => setState(() => stockFilter = option.$1),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in ['Toutes', ...productCategories])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(category),
                    selected: categoryFilter == category,
                    selectedColor: const Color(0xFFFFE5D6),
                    onSelected: (_) =>
                        setState(() => categoryFilter = category),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        FutureBuilder<List<Map<String, dynamic>>>(
          key: ValueKey(refresh),
          future: widget.api.products(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting)
              return const _Loading();
            if (snapshot.hasError)
              return _Error(message: snapshot.error.toString());
            final products = snapshot.data!.where((p) {
              final quantity = p['stockQuantity'] as int;
              final threshold = p['lowStockThreshold'] as int;
              return (stockFilter == 'low'
                      ? quantity <= threshold && quantity > 0
                      : stockFilter == 'empty'
                      ? quantity == 0
                      : true) &&
                  (categoryFilter == 'Toutes' ||
                      p['category'] == categoryFilter);
            }).toList();
            if (products.isEmpty)
              return const _Empty(message: 'Aucun produit pour ce filtre.');
            return LayoutBuilder(
              builder: (_, constraints) {
                final columns = constraints.maxWidth >= 1100
                    ? 4
                    : constraints.maxWidth >= 720
                    ? 3
                    : constraints.maxWidth >= 460
                    ? 2
                    : 1;
                return GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.82,
                  children: [
                    for (final product in products)
                      _CatalogProductRow(
                        product: product,
                        api: widget.api,
                        onEdit: () => _edit(product),
                        onChanged: () => setState(() => refresh++),
                        onRestock: () => _movement(product, 'restock'),
                        onWithdraw: () => _movement(product, 'withdrawal'),
                        onAdjust: () => _movement(product, 'adjustment'),
                        onDelete: () => _delete(product),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final sidebar = SizedBox(
          width: 280,
          child: _StockSummarySidebar(api: widget.api),
        );
        if (constraints.maxWidth < 900) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [catalog, const SizedBox(height: 18), sidebar],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: catalog),
            const SizedBox(width: 18),
            sidebar,
          ],
        );
      },
    );
  }
}

class _StockSummarySidebar extends StatelessWidget {
  const _StockSummarySidebar({required this.api});
  final StarkApiClient api;

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: api.products(),
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting)
        return const _Loading();
      if (snapshot.hasError) return _Error(message: snapshot.error.toString());
      final products = snapshot.data!;
      final low = products
          .where(
            (p) =>
                (p['stockQuantity'] as int) <= (p['lowStockThreshold'] as int),
          )
          .toList();
      final value = products.fold<int>(
        0,
        (sum, p) => sum + (p['stockQuantity'] as int) * (p['salePrice'] as int),
      );
      return Column(
        children: [
          _StockSummaryCard(
            icon: Icons.inventory_2_outlined,
            value: '${products.length}',
            label: 'Produits suivis',
            onTap: () => _showProducts(context, 'Tous les produits', products),
          ),
          const SizedBox(height: 10),
          _StockSummaryCard(
            icon: Icons.payments_outlined,
            value: '$value F',
            label: 'Valeur actuelle du stock',
            onTap: () => _showProducts(
              context,
              'Valeur du stock',
              products,
              showValue: true,
            ),
          ),
          const SizedBox(height: 10),
          _StockSummaryCard(
            icon: Icons.shopping_cart_outlined,
            value: '${low.length}',
            label: 'Produits à commander',
            warning: low.isNotEmpty,
            backgroundColor: Colors.white,
            borderColor: const Color(0xFFDC2626),
            onTap: () => _showProducts(
              context,
              'Produits à commander',
              low,
              showValue: true,
            ),
          ),
        ],
      );
    },
  );

  void _showProducts(
    BuildContext context,
    String title,
    List<Map<String, dynamic>> products, {
    bool showValue = false,
  }) {
    final isReorderList = title == 'Produits à commander';
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (_) => BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: AlertDialog(
          backgroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isReorderList
                  ? const Color(0xFFDC2626)
                  : const Color(0xFFD5D5D5),
              width: 1,
            ),
          ),
          title: Text(title),
          icon: isReorderList
              ? const Icon(Icons.error_outline, color: danger)
              : null,
          content: SizedBox(
            width: 460,
            height: 420,
            child: products.isEmpty
                ? const Text('Aucun produit.')
                : ListView.separated(
                    itemCount: products.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, index) {
                      final p = products[index];
                      final quantity = p['stockQuantity'] as int;
                      final itemValue = quantity * (p['salePrice'] as int);
                      return ListTile(
                        title: Text(
                          '${p['name']}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${p['category']} · $quantity ${p['stockUnit']}',
                        ),
                        trailing: Text(
                          showValue ? '$itemValue F' : '${p['salePrice']} F',
                        ),
                      );
                    },
                  ),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockSummaryCard extends StatelessWidget {
  const _StockSummaryCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.onTap,
    this.warning = false,
    this.backgroundColor = Colors.white,
    this.borderColor = border,
  });
  final IconData icon;
  final String value;
  final String label;
  final VoidCallback onTap;
  final bool warning;
  final Color backgroundColor;
  final Color borderColor;
  @override
  Widget build(BuildContext context) => Card(
    color: backgroundColor,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(cardRadius),
      side: BorderSide(color: borderColor, width: 1),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(cardRadius),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: warning ? orange : orange),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    label,
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: muted, size: 18),
          ],
        ),
      ),
    ),
  );
}

class _CatalogProductRow extends StatelessWidget {
  const _CatalogProductRow({
    required this.product,
    required this.api,
    required this.onEdit,
    required this.onChanged,
    required this.onRestock,
    required this.onWithdraw,
    required this.onAdjust,
    required this.onDelete,
  });
  final Map<String, dynamic> product;
  final StarkApiClient api;
  final VoidCallback onEdit;
  final VoidCallback onChanged;
  final VoidCallback onRestock;
  final VoidCallback onWithdraw;
  final VoidCallback onAdjust;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final available = product['isAvailable'] == true;
    final quantity = product['stockQuantity'] as int;
    final threshold = product['lowStockThreshold'] as int;
    final warning = quantity <= threshold;
    return Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: cardBorder,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _ProductImage(
                      data: product['imageData'] as String?,
                      iconColor: available
                          ? (warning ? orange : success)
                          : muted,
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<String>(
                              tooltip: 'Actions produit',
                              padding: EdgeInsets.zero,
                              onSelected: (value) {
                                if (value == 'add') onRestock();
                                if (value == 'remove') onWithdraw();
                                if (value == 'adjust') onAdjust();
                                if (value == 'edit') onEdit();
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'add',
                                  child: Text('Ajouter du stock'),
                                ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Retirer du stock'),
                                ),
                                PopupMenuItem(
                                  value: 'adjust',
                                  child: Text('Corriger l’inventaire'),
                                ),
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Modifier'),
                                ),
                              ],
                            ),
                            IconButton(
                              tooltip: available ? 'Désactiver' : 'Activer',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                await api.updateProduct(
                                  product['id'] as String,
                                  isAvailable: !available,
                                );
                                onChanged();
                              },
                              icon: Icon(
                                available
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                color: orange,
                                size: 19,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Supprimer le produit',
                              visualDensity: VisualDensity.compact,
                              onPressed: onDelete,
                              icon: const Icon(
                                Icons.delete_outline,
                                color: danger,
                                size: 19,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${product['name']}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Text(
              '${product['category']}',
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: muted, fontSize: 12),
            ),
            const SizedBox(height: 4),
            Text(
              '$quantity ${product['stockUnit']}',
              style: TextStyle(
                color: warning ? orange : muted,
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              '${product['salePrice']} F',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockMovementDialog extends StatefulWidget {
  const _StockMovementDialog({
    required this.api,
    required this.product,
    required this.type,
  });
  final StarkApiClient api;
  final Map<String, dynamic> product;
  final String type;
  @override
  State<_StockMovementDialog> createState() => _StockMovementDialogState();
}

class _StockMovementDialogState extends State<_StockMovementDialog> {
  final quantity = TextEditingController();
  final reason = TextEditingController();
  bool saving = false;
  String? error;
  String get title => widget.type == 'restock'
      ? 'Entrée de stock'
      : widget.type == 'withdrawal'
      ? 'Retrait de stock'
      : 'Correction d’inventaire';
  @override
  void dispose() {
    quantity.dispose();
    reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('$title — ${widget.product['name']}'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: quantity,
          autofocus: true,
          keyboardType: TextInputType.number,
          onSubmitted: saving ? null : (_) => _save(),
          decoration: InputDecoration(
            labelText: widget.type == 'adjustment'
                ? 'Nouveau stock réel'
                : 'Quantité',
          ),
        ),
        TextField(
          controller: reason,
          onSubmitted: saving ? null : (_) => _save(),
          decoration: const InputDecoration(labelText: 'Motif (facultatif)'),
        ),
        if (error != null)
          Text(error!, style: const TextStyle(color: Colors.red)),
      ],
    ),
    actions: [
      TextButton(
        style: _cancelButtonStyle,
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: saving ? null : _save,
        child: Text(saving ? 'Enregistrement…' : 'Valider'),
      ),
    ],
  );
  Future<void> _save() async {
    final value = int.tryParse(quantity.text);
    if (value == null ||
        value < 0 ||
        (widget.type != 'adjustment' && value == 0)) {
      setState(() => error = 'Saisis une quantité valide.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      if (widget.type == 'restock') {
        await widget.api.restock(
          widget.product['id'] as String,
          value,
          reason: reason.text,
        );
      } else {
        await widget.api.adjustStock(
          widget.product['id'] as String,
          movementType: widget.type,
          quantity: value,
          reason: reason.text,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e, stack) {
      FrontendLog.error('Mouvement de stock impossible', e, stack);
      if (mounted)
        setState(() {
          saving = false;
          error = e.toString();
        });
    }
  }
}

class _MovementHistoryDialog extends StatefulWidget {
  const _MovementHistoryDialog({required this.api});
  final StarkApiClient api;
  @override
  State<_MovementHistoryDialog> createState() => _MovementHistoryDialogState();
}

class _MovementHistoryDialogState extends State<_MovementHistoryDialog> {
  bool cleared = false;
  String display = 'list';
  late final Future<List<Map<String, dynamic>>> history;

  @override
  void initState() {
    super.initState();
    history = widget.api.inventoryMovements();
  }

  @override
  Widget build(BuildContext context) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
    child: AlertDialog(
      title: const Text('Historique des mouvements de stock'),
      content: FutureBuilder<List<Map<String, dynamic>>>(
        future: history,
        builder: (_, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              width: 620,
              height: 480,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) return Text(snapshot.error.toString());
          final movements = cleared ? <Map<String, dynamic>>[] : snapshot.data!;
          final chronological = movements.reversed.toList();
          final chartMovements = chronological.length > 14
              ? chronological.sublist(chronological.length - 14)
              : chronological;
          return SizedBox(
            width: 620,
            height: 480,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Affichage',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    for (final option in const [
                      ('list', 'Liste', Icons.view_list_outlined),
                      ('bars', 'Barres', Icons.bar_chart_outlined),
                      ('line', 'Courbe', Icons.show_chart_outlined),
                    ])
                      Padding(
                        padding: const EdgeInsets.only(left: 5),
                        child: ChoiceChip(
                          label: Text(option.$2),
                          avatar: Icon(option.$3, size: 16),
                          selected: display == option.$1,
                          onSelected: (_) =>
                              setState(() => display = option.$1),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: movements.isEmpty
                      ? const Center(child: Text('Aucun mouvement enregistré.'))
                      : display == 'list'
                      ? ListView.builder(
                          itemCount: movements.length,
                          itemBuilder: (_, index) {
                            final movement = movements[index];
                            final delta = movement['quantityDelta'] as int;
                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              color: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(cardRadius),
                                side: cardBorder,
                              ),
                              child: ListTile(
                                leading: Icon(
                                  delta >= 0
                                      ? Icons.arrow_downward
                                      : Icons.arrow_upward,
                                  color: delta >= 0 ? success : danger,
                                ),
                                title: Text(
                                  '${movement['movementType']} · ${delta >= 0 ? '+' : ''}$delta',
                                ),
                                subtitle: Text(
                                  'Stock après : ${movement['quantityAfter']} · ${movement['reason'] ?? 'Sans motif'}',
                                ),
                                trailing: Text(
                                  '${movement['createdAt']}'.replaceFirst(
                                    'T',
                                    '\n',
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      : _StockMovementChart(
                          movements: chartMovements,
                          asLine: display == 'line',
                        ),
                ),
              ],
            ),
          );
        },
      ),
      actions: [
        TextButton(
          style: _cancelButtonStyle,
          onPressed: () => setState(() => cleared = true),
          child: const Text('Clear'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    ),
  );
}

class _StockMovementChart extends StatelessWidget {
  const _StockMovementChart({required this.movements, required this.asLine});
  final List<Map<String, dynamic>> movements;
  final bool asLine;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.arrow_downward, size: 16, color: success),
            SizedBox(width: 4),
            Text('Entrées', style: TextStyle(color: muted, fontSize: 12)),
            SizedBox(width: 18),
            Icon(Icons.arrow_upward, size: 16, color: danger),
            SizedBox(width: 4),
            Text('Sorties', style: TextStyle(color: muted, fontSize: 12)),
          ],
        ),
      ),
      Expanded(
        child: CustomPaint(
          painter: _StockMovementPainter(movements, asLine: asLine),
          child: const SizedBox.expand(),
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 8),
        child: Text(
          'Quantité par mouvement · 14 derniers mouvements',
          style: TextStyle(color: muted, fontSize: 11),
        ),
      ),
      SizedBox(
        height: 20,
        child: Row(
          children: [
            for (final movement in movements)
              Expanded(
                child: Text(
                  _movementDayLabel('${movement['createdAt']}'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: muted, fontSize: 9),
                ),
              ),
          ],
        ),
      ),
    ],
  );

  static String _movementDayLabel(String value) {
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return '';
    return '${parsed.day.toString().padLeft(2, '0')}/${parsed.month.toString().padLeft(2, '0')}';
  }
}

class _StockMovementPainter extends CustomPainter {
  const _StockMovementPainter(this.movements, {required this.asLine});
  final List<Map<String, dynamic>> movements;
  final bool asLine;

  @override
  void paint(Canvas canvas, Size size) {
    if (movements.isEmpty || size.width <= 0 || size.height <= 0) return;
    final values = movements
        .map((movement) => movement['quantityDelta'] as int)
        .toList();
    final maxMagnitude = values.fold<int>(
      1,
      (maximum, value) => value.abs() > maximum ? value.abs() : maximum,
    );
    final centerY = size.height / 2;
    final amplitude = size.height / 2 - 12;
    final grid = Paint()
      ..color = border
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, centerY), Offset(size.width, centerY), grid);
    canvas.drawLine(Offset(0, 8), Offset(size.width, 8), grid);
    canvas.drawLine(
      Offset(0, size.height - 8),
      Offset(size.width, size.height - 8),
      grid,
    );
    double yFor(int value) => centerY - value / maxMagnitude * amplitude;
    if (asLine) {
      final path = Path();
      for (var index = 0; index < values.length; index++) {
        final x = values.length == 1
            ? size.width / 2
            : index * size.width / (values.length - 1);
        final y = yFor(values[index]);
        if (index == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
        canvas.drawCircle(
          Offset(x, y),
          4,
          Paint()..color = values[index] >= 0 ? success : danger,
        );
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = orange
          ..strokeWidth = 3
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    } else {
      final slotWidth = size.width / values.length;
      for (var index = 0; index < values.length; index++) {
        final y = yFor(values[index]);
        final top = math.min(centerY, y);
        final height = math.max(2.0, (centerY - y).abs());
        final rect = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            index * slotWidth + slotWidth * .2,
            top,
            slotWidth * .6,
            height,
          ),
          const Radius.circular(4),
        );
        canvas.drawRRect(
          rect,
          Paint()..color = values[index] >= 0 ? success : danger,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_StockMovementPainter oldDelegate) =>
      oldDelegate.movements != movements || oldDelegate.asLine != asLine;
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({required this.api, this.product});
  final StarkApiClient api;
  final Map<String, dynamic>? product;
  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final TextEditingController name;
  late final TextEditingController category;
  late final TextEditingController price;
  late final TextEditingController purchasePrice;
  late final TextEditingController unit;
  late final TextEditingController threshold;
  late final TextEditingController stock;
  String? imageData;
  double imageZoom = 1;
  bool saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    final p = widget.product;
    imageData = p?['imageData'] as String?;
    name = TextEditingController(text: p?['name'] as String? ?? '');
    category = TextEditingController(text: p?['category'] as String? ?? '');
    price = TextEditingController(text: p?['salePrice']?.toString() ?? '');
    purchasePrice = TextEditingController(
      text: p?['purchasePrice']?.toString() ?? '0',
    );
    unit = TextEditingController(
      text: p?['stockUnit'] as String? ?? 'bouteille',
    );
    threshold = TextEditingController(
      text: p?['lowStockThreshold']?.toString() ?? '0',
    );
    stock = TextEditingController(text: p?['stockQuantity']?.toString() ?? '0');
  }

  @override
  void dispose() {
    name.dispose();
    category.dispose();
    price.dispose();
    purchasePrice.dispose();
    unit.dispose();
    threshold.dispose();
    stock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth = (screenSize.width / 3).clamp(300.0, 680.0);
    final dialogHeight = screenSize.height * 0.68;
    final categories = {
      ...productCategories,
      if (category.text.isNotEmpty &&
          !productCategories.contains(category.text))
        category.text,
    }.toList();
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
      child: AlertDialog(
        title: Text(
          widget.product == null ? 'Nouveau produit' : 'Modifier le produit',
        ),
        content: SizedBox(
          width: dialogWidth,
          height: dialogHeight,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: double.infinity,
                  child: AspectRatio(
                    // Les vignettes Stock réservent environ ce ratio à l’image.
                    aspectRatio: 1.35,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: _imagePreview(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: saving ? null : _chooseImage,
                      icon: const Icon(Icons.upload_outlined),
                      label: Text(
                        imageData == null || imageData!.isEmpty
                            ? 'Ajouter une image'
                            : 'Changer l’image',
                      ),
                    ),
                    if (imageData != null && imageData!.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Retirer l’image',
                        onPressed: saving
                            ? null
                            : () => setState(() => imageData = ''),
                        icon: const Icon(Icons.delete_outline, color: danger),
                      ),
                    ],
                  ],
                ),
                if (imageData != null && imageData!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.zoom_in_outlined,
                        size: 18,
                        color: muted,
                      ),
                      const SizedBox(width: 8),
                      const Text('Cadrage', style: TextStyle(color: muted)),
                      Expanded(
                        child: Slider(
                          min: 1,
                          max: 3,
                          divisions: 20,
                          label: '${imageZoom.toStringAsFixed(1)}×',
                          value: imageZoom,
                          onChanged: (value) =>
                              setState(() => imageZoom = value),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Réinitialiser le cadrage',
                        onPressed: imageZoom == 1
                            ? null
                            : () => setState(() => imageZoom = 1),
                        icon: const Icon(Icons.crop_free),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Nom'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: categories.contains(category.text)
                      ? category.text
                      : null,
                  decoration: const InputDecoration(labelText: 'Catégorie'),
                  items: [
                    for (final item in categories)
                      DropdownMenuItem(value: item, child: Text(item)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => category.text = value);
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: price,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Prix de vente (F)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: purchasePrice,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Coût d’achat (F)',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: unit,
                  decoration: const InputDecoration(
                    labelText: 'Unité de stock',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: threshold,
                  keyboardType: TextInputType.number,
                  onSubmitted: widget.product == null ? null : (_) => _save(),
                  decoration: const InputDecoration(
                    labelText: 'Seuil d’alerte',
                  ),
                ),
                if (widget.product == null) const SizedBox(height: 12),
                if (widget.product == null)
                  TextField(
                    controller: stock,
                    keyboardType: TextInputType.number,
                    onSubmitted: saving ? null : (_) => _save(),
                    decoration: const InputDecoration(
                      labelText: 'Quantité initiale',
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            style: _cancelButtonStyle,
            onPressed: saving ? null : () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: saving ? null : _save,
            child: Text(saving ? 'Enregistrement…' : 'Enregistrer'),
          ),
        ],
      ),
    );
  }

  Widget _imagePreview() {
    final value = imageData;
    if (value == null || value.isEmpty) {
      return const _ProductImage(data: null, icon: Icons.add_a_photo_outlined);
    }
    final separator = value.indexOf(',');
    if (separator < 0) return const _ProductImage(data: null);
    try {
      return ColoredBox(
        color: surfaceSecondary,
        child: ClipRect(
          child: Transform.scale(
            scale: imageZoom,
            child: Image.memory(
              base64Decode(value.substring(separator + 1)),
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
              errorBuilder: (_, _, _) => const _ProductImage(data: null),
            ),
          ),
        ),
      );
    } catch (_) {
      return const _ProductImage(data: null);
    }
  }

  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final values = {
        'name': name.text,
        'category': category.text,
        'salePrice': int.tryParse(price.text) ?? -1,
        'purchasePrice': int.tryParse(purchasePrice.text) ?? -1,
        'stockUnit': unit.text,
        'lowStockThreshold': int.tryParse(threshold.text) ?? -1,
        'stockQuantity': int.tryParse(stock.text) ?? -1,
      };
      final croppedImage = await _cropImageToStockCard(imageData, imageZoom);
      if (widget.product == null) {
        await widget.api.createProduct(
          name: values['name'] as String,
          category: values['category'] as String,
          salePrice: values['salePrice'] as int,
          purchasePrice: values['purchasePrice'] as int,
          imageData: croppedImage,
          stockUnit: values['stockUnit'] as String,
          lowStockThreshold: values['lowStockThreshold'] as int,
          stockQuantity: values['stockQuantity'] as int,
        );
      } else {
        await widget.api.updateProduct(
          widget.product!['id'] as String,
          name: values['name'] as String,
          category: values['category'] as String,
          salePrice: values['salePrice'] as int,
          purchasePrice: values['purchasePrice'] as int,
          imageData: croppedImage,
          stockUnit: values['stockUnit'] as String,
          lowStockThreshold: values['lowStockThreshold'] as int,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e, stack) {
      FrontendLog.error('Enregistrement produit impossible', e, stack);
      if (mounted)
        setState(() {
          saving = false;
          error = e.toString();
        });
    }
  }

  Future<void> _chooseImage() async {
    final input = html.FileUploadInputElement()..accept = 'image/*';
    input.click();
    await input.onChange.first;
    final files = input.files;
    if (files == null || files.isEmpty || !mounted) return;
    final file = files.first;
    if (file.type.isNotEmpty && !file.type.startsWith('image/')) {
      setState(() => error = 'Choisis un fichier image.');
      return;
    }
    if (file.size > 8 * 1024 * 1024) {
      setState(() => error = 'L’image d’origine ne doit pas dépasser 8 Mo.');
      return;
    }
    final reader = html.FileReader()..readAsDataUrl(file);
    await reader.onLoad.first;
    final source = reader.result;
    if (source is! String) {
      setState(() => error = 'Impossible de lire cette image.');
      return;
    }
    final image = html.ImageElement()..src = source;
    await image.onLoad.first;
    final sourceWidth = image.naturalWidth;
    final sourceHeight = image.naturalHeight;
    if (sourceWidth == 0 || sourceHeight == 0) {
      setState(() => error = 'Cette image ne peut pas être affichée.');
      return;
    }
    final scale = math.min(1.0, 900 / math.max(sourceWidth, sourceHeight));
    final width = math.max(1, (sourceWidth * scale).round()).toInt();
    final height = math.max(1, (sourceHeight * scale).round()).toInt();
    final canvas = html.CanvasElement(width: width, height: height);
    final canvasContext = canvas.context2D;
    canvasContext
      ..fillStyle = '#ffffff'
      ..fillRect(0, 0, width, height)
      ..drawImageScaled(image, 0, 0, width, height);
    final compressed = canvas.toDataUrl('image/jpeg', 0.82);
    if (!mounted) return;
    setState(() {
      if (compressed.length > 3 * 1024 * 1024) {
        error = 'L’image compressée dépasse la limite de 2 Mo.';
      } else {
        imageData = compressed;
        imageZoom = 1;
        error = null;
      }
    });
  }

  Future<String?> _cropImageToStockCard(String? source, double zoom) async {
    if (source == null || source.isEmpty || zoom <= 1) return source;
    final image = html.ImageElement()..src = source;
    await image.onLoad.first;
    final sourceWidth = image.naturalWidth.toDouble();
    final sourceHeight = image.naturalHeight.toDouble();
    if (sourceWidth <= 0 || sourceHeight <= 0) return source;

    const targetAspect = 1.35;
    var cropWidth = math.min(sourceWidth, sourceHeight * targetAspect) / zoom;
    var cropHeight = cropWidth / targetAspect;
    if (cropHeight > sourceHeight) {
      cropHeight = sourceHeight / zoom;
      cropWidth = cropHeight * targetAspect;
    }
    final left = (sourceWidth - cropWidth) / 2;
    final top = (sourceHeight - cropHeight) / 2;
    const outputWidth = 900;
    final outputHeight = (outputWidth / targetAspect).round();
    final canvas = html.CanvasElement(width: outputWidth, height: outputHeight);
    canvas.context2D.drawImageScaledFromSource(
      image,
      left,
      top,
      cropWidth,
      cropHeight,
      0,
      0,
      outputWidth,
      outputHeight,
    );
    return canvas.toDataUrl('image/jpeg', 0.84);
  }
}
