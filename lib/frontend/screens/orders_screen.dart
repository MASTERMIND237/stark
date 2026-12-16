part of '../app.dart';

class _Orders extends StatefulWidget {
  const _Orders({required this.api, required this.onTab});
  final StarkApiClient api;
  final ValueChanged<int> onTab;
  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  String groupFilter = 'active';
  String categoryFilter = 'Toutes';
  final quantities = <String, int>{};
  bool _dropBusy = false;
  late Future<List<dynamic>> _screenFuture;
  Timer? _undoTimer;
  int _undoGeneration = 0;

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _screenFuture = _loadData();
  }

  Future<List<dynamic>> _loadData() => Future.wait<dynamic>([
    widget.api.groups(status: groupFilter == 'closed' ? 'closed' : 'active'),
    widget.api.products(availableOnly: true),
  ]);

  Future<void> _createOrder({String? groupId}) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => _OrderDialog(api: widget.api, initialGroupId: groupId),
    );
    if (result == true && mounted) setState(() => _screenFuture = _loadData());
  }

  Future<void> _submitOrder() async {
    final lines = quantities.entries
        .where((entry) => entry.value > 0)
        .map((entry) => {'productId': entry.key, 'quantity': entry.value})
        .toList();
    if (lines.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ajoutez au moins un produit.')),
      );
      return;
    }
    try {
      FrontendLog.info('Validation nouvelle commande', lines);
      final command = await widget.api.createGroup();
      final order = await widget.api.createOrder(
        command['id'] as String,
        lines,
      );
      if (mounted) {
        setState(() {
          quantities.clear();
          _screenFuture = _loadData();
        });
        _showUndoOrder(order['id'] as String, 'Commande enregistrée.');
      }
    } catch (error, stack) {
      FrontendLog.error('Création commande impossible', error, stack);
      if (mounted)
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Commande impossible : $error')));
    }
  }

  Future<void> _dropProductOnCommand(
    String commandId,
    Map<String, dynamic> product,
  ) async {
    if (_dropBusy || !mounted) return;
    FrontendLog.info('Drop produit vers commande', {
      'commandId': commandId,
      'productId': product['id'],
      'product': product['name'],
    });
    _dropBusy = true;
    try {
      final quantity = await showDialog<int>(
        context: context,
        builder: (_) => _QuantityDialog(
          productName: '${product['name']}',
          maxStock: product['stockQuantity'] as int?,
        ),
      );
      if (quantity == null || quantity <= 0 || !mounted) return;
      FrontendLog.info('Quantité confirmée après drop', quantity);
      final order = await widget.api.createOrder(commandId, [
        {'productId': product['id'], 'quantity': quantity},
      ]);
      if (mounted) {
        final refreshed = _loadData();
        if (!mounted) return;
        setState(() {
          _screenFuture = refreshed;
        });
        _showUndoOrder(order['id'] as String, 'Produit ajouté à la commande.');
      }
    } catch (error, stack) {
      FrontendLog.error('Ajout produit par drop impossible', error, stack);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Ajout impossible : $error')));
      }
    } finally {
      _dropBusy = false;
    }
  }

  void _showUndoOrder(String orderId, String message) {
    _undoTimer?.cancel();
    final generation = ++_undoGeneration;
    FrontendLog.info('Opération annulable pendant 6 secondes', orderId);
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 15),
        action: SnackBarAction(
          label: 'ANNULER',
          onPressed: () => _undoOrder(orderId),
        ),
      ),
    );
    _undoTimer = Timer(const Duration(seconds: 15), () {
      if (generation == _undoGeneration && mounted) {
        FrontendLog.info('Fenêtre d’annulation expirée', orderId);
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
      }
    });
  }

  Future<void> _undoOrder(String orderId) async {
    _undoTimer?.cancel();
    _undoGeneration++;
    FrontendLog.info('Annulation utilisateur de la commande', orderId);
    try {
      await widget.api.undoOrder(orderId);
      if (!mounted) return;
      final refreshed = _loadData();
      setState(() {
        _screenFuture = refreshed;
      });
      FrontendLog.info('Commande annulée avec succès', orderId);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Opération annulée.')));
    } catch (error, stack) {
      FrontendLog.error('Annulation de commande impossible', error, stack);
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Annulation impossible : $error')),
        );
    }
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: <ShortcutActivator, VoidCallback>{
      SingleActivator(LogicalKeyboardKey.enter): _submitOrder,
    },
    child: Focus(
      autofocus: true,
      child: FutureBuilder<List<dynamic>>(
        future: _screenFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const _Loading();
          if (snapshot.hasError)
            return _Error(message: snapshot.error.toString());
          final groups = (snapshot.data![0] as List)
              .cast<Map<String, dynamic>>();
          final products = (snapshot.data![1] as List)
              .cast<Map<String, dynamic>>()
              .where(
                (product) =>
                    categoryFilter == 'Toutes' ||
                    product['category'] == categoryFilter,
              )
              .toList();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Commandes',
                style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 8),
              const Text(
                'Sélectionnez un groupe, ajoutez les produits et validez la commande.',
                style: TextStyle(color: muted),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final narrow = constraints.maxWidth < 850;
                  final productsArea = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in const [
                            ('active', 'Actives'),
                            ('closed', 'Clôturées'),
                          ])
                            ChoiceChip(
                              label: Text(option.$2),
                              selected: groupFilter == option.$1,
                              selectedColor: const Color(0xFFFFE5D6),
                              onSelected: (_) => setState(() {
                                groupFilter = option.$1;
                                _screenFuture = _loadData();
                              }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final category in [
                              'Toutes',
                              ...productCategories,
                            ])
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
                      const SizedBox(height: 14),
                      if (products.isEmpty)
                        const _Empty(
                          message:
                              'Aucun produit disponible dans cette catégorie.',
                        )
                      else
                        LayoutBuilder(
                          builder: (_, grid) {
                            final columns = grid.maxWidth >= 780
                                ? 4
                                : grid.maxWidth >= 520
                                ? 3
                                : 2;
                            return GridView.count(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              crossAxisCount: columns,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 1,
                              children: [
                                for (final product in products)
                                  _OrderProductCard(
                                    product: product,
                                    quantity: quantities[product['id']] ?? 0,
                                    onTap: () => setState(
                                      () => quantities[product['id']] =
                                          (quantities[product['id']] ?? 0) + 1,
                                    ),
                                    onDecrease: () => setState(
                                      () => quantities[product['id']] =
                                          ((quantities[product['id']] ?? 0) - 1)
                                              .clamp(0, 999),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed:
                            quantities.values.any((quantity) => quantity > 0)
                            ? _submitOrder
                            : null,
                        icon: const Icon(Icons.check),
                        label: const Text('Valider la commande'),
                      ),
                    ],
                  );
                  final groupsArea = _OrderGroupsSidebar(
                    groups: groups,
                    onDropProduct: _dropProductOnCommand,
                    onDetails: (id) => showDialog(
                      context: context,
                      builder: (_) => _GroupDetailsDialogLive(
                        api: widget.api,
                        groupId: id,
                        onChanged: () =>
                            setState(() => _screenFuture = _loadData()),
                      ),
                    ),
                  );
                  if (narrow)
                    return Column(
                      children: [
                        productsArea,
                        const SizedBox(height: 24),
                        groupsArea,
                      ],
                    );
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: productsArea),
                      const SizedBox(width: 20),
                      SizedBox(
                        width: constraints.maxWidth * .38,
                        child: groupsArea,
                      ),
                    ],
                  );
                },
              ),
            ],
          );
        },
      ),
    ),
  );
}

class _OrderProductCard extends StatelessWidget {
  const _OrderProductCard({
    required this.product,
    required this.quantity,
    required this.onTap,
    required this.onDecrease,
  });
  final Map<String, dynamic> product;
  final int quantity;
  final VoidCallback onTap;
  final VoidCallback onDecrease;
  @override
  Widget build(BuildContext context) => Draggable<Map<String, dynamic>>(
    data: product,
    feedback: SizedBox(
      width: 150,
      height: 150,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(cardRadius),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            '${product['name']}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ),
    child: Card(
      margin: EdgeInsets.zero,
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(cardRadius),
        side: cardBorder,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEFE8),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(Icons.local_drink_outlined, color: orange),
              ),
              const Spacer(),
              Text(
                '${product['name']}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                '${product['category']}',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: muted, fontSize: 11),
              ),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${product['salePrice']} F',
                    style: const TextStyle(fontWeight: FontWeight.w900),
                  ),
                  if (quantity > 0)
                    Row(
                      children: [
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 30,
                            minHeight: 30,
                          ),
                          onPressed: onDecrease,
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 20,
                          ),
                        ),
                        Text(
                          '$quantity',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(width: 4),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _OrderGroupsSidebar extends StatelessWidget {
  const _OrderGroupsSidebar({
    required this.groups,
    required this.onDropProduct,
    required this.onDetails,
  });
  final List<Map<String, dynamic>> groups;
  final Future<void> Function(String, Map<String, dynamic>) onDropProduct;
  final ValueChanged<String> onDetails;
  @override
  Widget build(BuildContext context) => _Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Commandes',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (groups.isEmpty)
          const Text('Aucune commande.', style: TextStyle(color: muted)),
        for (final group in groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DragTarget<Map<String, dynamic>>(
              onWillAccept: (_) => group['status'] == 'active',
              onAccept: (product) =>
                  onDropProduct(group['id'] as String, product),
              builder: (context, candidates, rejected) => Material(
                color: candidates.isNotEmpty
                    ? const Color(0xFFFFEFE8)
                    : Colors.white,
                borderRadius: BorderRadius.circular(cardRadius),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Icon(
                        group['status'] == 'closed'
                            ? Icons.lock_outline
                            : Icons.people_alt_outlined,
                        color: group['status'] == 'closed' ? muted : orange,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Commande #${group['displayNumber']}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              group['status'] == 'closed'
                                  ? 'Clôturé'
                                  : '${group['totalAmount']} F · actif',
                              style: const TextStyle(
                                color: muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Voir le détail',
                        onPressed: () => onDetails(group['id'] as String),
                        icon: const Icon(Icons.chevron_right, size: 20),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _QuantityDialog extends StatefulWidget {
  const _QuantityDialog({required this.productName, this.maxStock});
  final String productName;
  final int? maxStock;
  @override
  State<_QuantityDialog> createState() => _QuantityDialogState();
}

class _QuantityDialogState extends State<_QuantityDialog> {
  final controller = TextEditingController();
  String? error;

  void _submit() {
    final quantity = int.tryParse(controller.text);
    if (quantity == null || quantity <= 0) {
      setState(() => error = 'Saisissez une quantité valide.');
      return;
    }
    if (widget.maxStock != null && quantity > widget.maxStock!) {
      setState(() => error = 'Stock disponible : ${widget.maxStock}.');
      return;
    }
    Navigator.pop(context, quantity);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Ajouter à la commande'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.productName,
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: controller,
          autofocus: true,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: 'Quantité',
            hintText: 'Ex. 4',
            errorText: error,
          ),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Ajouter')),
    ],
  );
}
