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
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _pageFocus = FocusNode();
  String _searchQuery = '';
  String? _focusedProductId;
  String? _pinnedProductId;
  List<Map<String, dynamic>> _visibleProducts = const [];
  bool _submitting = false;
  bool _dropBusy = false;
  late Future<List<dynamic>> _screenFuture;
  Timer? _undoTimer;
  int _undoGeneration = 0;
  late final bool Function(KeyEvent) _keyboardHandler = _handleGlobalOrdersKey;

  @override
  void dispose() {
    _undoTimer?.cancel();
    _searchController.dispose();
    _searchFocus.dispose();
    _pageFocus.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_keyboardHandler);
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
    if (result == true && mounted) {
      setState(() {
        _screenFuture = _loadData();
      });
    }
  }

  Future<void> _submitOrder({Map<String, dynamic>? includeProduct}) async {
    if (_submitting) return;
    final selected = Map<String, int>.from(quantities);
    if (includeProduct != null) {
      final id = includeProduct['id'] as String;
      selected[id] = (selected[id] ?? 0) + 1;
    }
    final lines = selected.entries
        .where((entry) => entry.value > 0)
        .map((entry) => {'productId': entry.key, 'quantity': entry.value})
        .toList();
    if (lines.isEmpty) {
      _showNotice(
        context,
        'Ajoutez au moins un produit.',
        kind: _NoticeKind.warning,
      );
      return;
    }
    _submitting = true;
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
          categoryFilter = 'Toutes';
          _searchQuery = '';
          _pinnedProductId = null;
          _searchController.clear();
          _screenFuture = _loadData();
        });
        _showUndoOrder(order['id'] as String, 'Commande enregistrée.');
      }
    } catch (error, stack) {
      FrontendLog.error('Création commande impossible', error, stack);
      if (mounted)
        _showNotice(
          context,
          'Commande impossible : $error',
          kind: _NoticeKind.error,
        );
    } finally {
      _submitting = false;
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
        _showNotice(
          context,
          'Ajout impossible : $error',
          kind: _NoticeKind.error,
        );
      }
    } finally {
      _dropBusy = false;
    }
  }

  void _showUndoOrder(String orderId, String message) {
    _undoTimer?.cancel();
    HardwareKeyboard.instance.removeHandler(_keyboardHandler);
    final generation = ++_undoGeneration;
    FrontendLog.info('Opération annulable pendant 6 secondes', orderId);
    _showNotice(
      context,
      message,
      kind: _NoticeKind.success,
      duration: const Duration(seconds: 15),
      action: SnackBarAction(
        label: 'ANNULER',
        onPressed: () => _undoOrder(orderId),
      ),
    );
    _undoTimer = Timer(const Duration(seconds: 15), () {
      if (generation == _undoGeneration && mounted) {
        FrontendLog.info('Fenêtre d’annulation expirée', orderId);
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
      _showNotice(context, 'Opération annulée.', kind: _NoticeKind.success);
    } catch (error, stack) {
      FrontendLog.error('Annulation de commande impossible', error, stack);
      if (mounted)
        _showNotice(
          context,
          'Annulation impossible : $error',
          kind: _NoticeKind.error,
        );
    }
  }

  void _addTopSearchResult(List<Map<String, dynamic>> products) {
    if (_normalizeSearch(_searchQuery).isEmpty) {
      _submitOrder();
    } else if (products.isNotEmpty) {
      _submitOrder(includeProduct: products.first);
    }
  }

  void _addProductToDraft(Map<String, dynamic> product) {
    final id = product['id'] as String;
    final cameFromSearch = _normalizeSearch(_searchQuery).isNotEmpty;
    setState(() {
      quantities[id] = (quantities[id] ?? 0) + 1;
      categoryFilter = 'Toutes';
      if (cameFromSearch) _pinnedProductId = id;
      _searchQuery = '';
      _searchController.clear();
    });
    _searchFocus.requestFocus();
    FrontendLog.info(
      'Produit ajouté au brouillon de commande',
      product['name'],
    );
  }

  KeyEventResult _handlePageKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter) {
      _addTopSearchResult(_visibleProducts);
      return KeyEventResult.handled;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        _searchFocus.hasFocus) {
      return KeyEventResult.ignored;
    }
    final character = event.character;
    if (event.logicalKey == LogicalKeyboardKey.backspace) {
      _searchFocus.requestFocus();
      if (_searchController.text.isNotEmpty) {
        _searchController.text = _searchController.text.substring(
          0,
          _searchController.text.length - 1,
        );
        _searchController.selection = TextSelection.collapsed(
          offset: _searchController.text.length,
        );
        setState(() => _searchQuery = _searchController.text);
      }
      return KeyEventResult.handled;
    }
    if (character == null || character.isEmpty || character.runes.length != 1) {
      return KeyEventResult.ignored;
    }
    _searchFocus.requestFocus();
    final updatedText = '${_searchController.text}$character';
    _searchController.value = TextEditingValue(
      text: updatedText,
      selection: TextSelection.collapsed(offset: updatedText.length),
    );
    setState(() => _searchQuery = updatedText);
    // Le navigateur peut appliquer sa sélection initiale après requestFocus.
    // Replacer le curseur à la fin évite d’écraser la première lettre.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_searchFocus.hasFocus) return;
      final text = _searchController.text;
      _searchController.selection = TextSelection.collapsed(
        offset: text.length,
      );
    });
    return KeyEventResult.handled;
  }

  bool _handleGlobalOrdersKey(KeyEvent event) {
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
    return _handlePageKey(_pageFocus, event) == KeyEventResult.handled;
  }

  String _normalizeSearch(String value) => value
      .toLowerCase()
      .replaceAll('é', 'e')
      .replaceAll('è', 'e')
      .replaceAll('ê', 'e')
      .replaceAll('ë', 'e')
      .replaceAll('à', 'a')
      .replaceAll('â', 'a')
      .replaceAll('î', 'i')
      .replaceAll('ï', 'i')
      .replaceAll('ô', 'o')
      .replaceAll('ö', 'o')
      .replaceAll('ù', 'u')
      .replaceAll('û', 'u')
      .replaceAll('ü', 'u')
      .replaceAll('ç', 'c')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();

  int _searchRank(Map<String, dynamic> product, String query) {
    final name = _normalizeSearch('${product['name']}');
    final category = _normalizeSearch('${product['category']}');
    if (name == query) return 0;
    if (name.startsWith(query)) return 1;
    if (name.contains(query)) return 2;
    if (category.startsWith(query) || category.contains(query)) return 3;
    final words = name.split(' ');
    if (query
        .split(' ')
        .every((part) => words.any((word) => word.startsWith(part)))) {
      return 4;
    }
    // Tolère une lettre manquante ou inversée pour les saisies rapides.
    if (query.length >= 3 &&
        words.any((word) => _editDistanceAtMostOne(word, query))) {
      return 5;
    }
    return 99;
  }

  bool _editDistanceAtMostOne(String left, String right) {
    if ((left.length - right.length).abs() > 1) return false;
    var i = 0;
    var j = 0;
    var edits = 0;
    while (i < left.length && j < right.length) {
      if (left[i] == right[j]) {
        i++;
        j++;
      } else {
        if (++edits > 1) return false;
        if (left.length > right.length) {
          i++;
        } else if (right.length > left.length) {
          j++;
        } else {
          i++;
          j++;
        }
      }
    }
    return edits + ((i < left.length || j < right.length) ? 1 : 0) <= 1;
  }

  void _submitOrderShortcut() {
    _addTopSearchResult(_visibleProducts);
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: <ShortcutActivator, VoidCallback>{
      SingleActivator(LogicalKeyboardKey.enter): _submitOrderShortcut,
    },
    child: Focus(
      focusNode: _pageFocus,
      autofocus: true,
      onKeyEvent: _handlePageKey,
      child: FutureBuilder<List<dynamic>>(
        future: _screenFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting)
            return const _Loading();
          if (snapshot.hasError)
            return _Error(message: snapshot.error.toString());
          final groups = (snapshot.data![0] as List)
              .cast<Map<String, dynamic>>();
          final allProducts = (snapshot.data![1] as List)
              .cast<Map<String, dynamic>>();
          final query = _normalizeSearch(_searchQuery);
          final products = allProducts.where((product) {
            if (query.isNotEmpty) return _searchRank(product, query) < 99;
            return categoryFilter == 'Toutes' ||
                product['category'] == categoryFilter;
          }).toList();
          if (query.isNotEmpty) {
            products.sort(
              (a, b) => _searchRank(a, query).compareTo(_searchRank(b, query)),
            );
          } else if (categoryFilter == 'Toutes' && _pinnedProductId != null) {
            final pinnedIndex = products.indexWhere(
              (product) => product['id'] == _pinnedProductId,
            );
            if (pinnedIndex > 0) {
              products.insert(0, products.removeAt(pinnedIndex));
            }
          }
          _visibleProducts = products;
          _focusedProductId = products.isEmpty
              ? null
              : products.first['id'] as String;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (_, header) {
                  final search = _ProductSearchField(
                    controller: _searchController,
                    focusNode: _searchFocus,
                    query: _searchQuery,
                    onChanged: (value) => setState(() => _searchQuery = value),
                    onClear: () => setState(() {
                      _searchQuery = '';
                      _searchController.clear();
                    }),
                    onSubmitted: () => _addTopSearchResult(products),
                  );
                  final validate = FilledButton.icon(
                    onPressed: _submitting
                        ? null
                        : () => _addTopSearchResult(products),
                    icon: const Icon(Icons.check),
                    label: Text(
                      header.maxWidth < 500 ? 'Valider' : 'Valider la commande',
                    ),
                  );
                  final title = const Text(
                    'Commandes',
                    style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
                  );
                  if (header.maxWidth < 700) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title,
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: search),
                            const SizedBox(width: 8),
                            validate,
                          ],
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: title),
                      search,
                      const SizedBox(width: 10),
                      validate,
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isEmpty
                    ? 'Sélectionnez les produits, puis validez la commande.'
                    : '${products.length} résultat${products.length == 1 ? '' : 's'} · Entrée valide la commande',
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
                            final columns = grid.maxWidth >= 1100
                                ? 4
                                : grid.maxWidth >= 720
                                ? 3
                                : grid.maxWidth >= 460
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
                                  _OrderProductCard(
                                    product: product,
                                    quantity: quantities[product['id']] ?? 0,
                                    highlighted:
                                        product['id'] == _focusedProductId &&
                                        query.isNotEmpty,
                                    onTap: () => _addProductToDraft(product),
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
                    ],
                  );
                  final groupsArea = _OrderGroupsSidebar(
                    api: widget.api,
                    groups: groups,
                    onDropProduct: _dropProductOnCommand,
                    onDetails: (id) => showDialog(
                      context: context,
                      barrierColor: Colors.transparent,
                      builder: (_) => _GroupDetailsDialogLive(
                        api: widget.api,
                        groupId: id,
                        onChanged: () => setState(() {
                          _screenFuture = _loadData();
                        }),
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

class _ProductSearchField extends StatelessWidget {
  const _ProductSearchField({
    required this.controller,
    required this.focusNode,
    required this.query,
    required this.onChanged,
    required this.onClear,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, constraints) {
      final desiredWidth = (220.0 + query.runes.length * 9).clamp(180.0, 460.0);
      final width = constraints.maxWidth.isFinite
          ? desiredWidth.clamp(160.0, constraints.maxWidth)
          : desiredWidth;
      return AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        width: width,
        height: 44,
        child: TextField(
          controller: controller,
          focusNode: focusNode,
          onChanged: onChanged,
          onSubmitted: (_) => onSubmitted(),
          textInputAction: TextInputAction.search,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: 'Rechercher un produit',
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 12,
            ),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (query.isNotEmpty)
                  IconButton(
                    tooltip: 'Effacer la recherche',
                    onPressed: onClear,
                    icon: const Icon(Icons.close, size: 18),
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Icon(Icons.search, size: 20),
                ),
              ],
            ),
            filled: true,
            fillColor: Colors.white,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: ink, width: 1.5),
            ),
          ),
        ),
      );
    },
  );
}

class _OrderProductCard extends StatelessWidget {
  const _OrderProductCard({
    required this.product,
    required this.quantity,
    this.highlighted = false,
    required this.onTap,
    required this.onDecrease,
  });
  final Map<String, dynamic> product;
  final int quantity;
  final bool highlighted;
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
        side: highlighted ? const BorderSide(color: ink, width: 2) : cardBorder,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.expand(
                    child: _ProductImage(data: product['imageData'] as String?),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                '${product['name']}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              Text(
                '${product['category']}',
                maxLines: 1,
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
                          tooltip: 'Diminuer la quantité',
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 44,
                            minHeight: 44,
                          ),
                          style: IconButton.styleFrom(
                            foregroundColor: ink,
                            backgroundColor: surfaceSecondary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: onDecrease,
                          icon: const Icon(
                            Icons.remove_circle_outline,
                            size: 24,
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

class _OrderGroupsSidebar extends StatefulWidget {
  const _OrderGroupsSidebar({
    required this.api,
    required this.groups,
    required this.onDropProduct,
    required this.onDetails,
  });
  final StarkApiClient api;
  final List<Map<String, dynamic>> groups;
  final Future<void> Function(String, Map<String, dynamic>) onDropProduct;
  final ValueChanged<String> onDetails;

  @override
  State<_OrderGroupsSidebar> createState() => _OrderGroupsSidebarState();
}

class _OrderGroupsSidebarState extends State<_OrderGroupsSidebar> {
  final _expanded = <String>{};
  final _details = <String, Future<Map<String, dynamic>>>{};

  void _toggleProducts(String id) {
    setState(() {
      if (!_expanded.add(id)) {
        _expanded.remove(id);
      } else {
        _details.putIfAbsent(id, () => widget.api.group(id));
      }
    });
  }

  List<Map<String, dynamic>> _items(Map<String, dynamic> details) {
    final grouped = <String, Map<String, dynamic>>{};
    for (final order in (details['orders'] as List? ?? const [])) {
      for (final item in (order['items'] as List? ?? const [])) {
        final productId = '${item['productId'] ?? item['productName']}';
        final product = grouped.putIfAbsent(
          productId,
          () => {
            'name': item['productName'] ?? 'Produit',
            'category': item['category'] ?? 'Autres',
            'quantity': 0,
          },
        );
        product['quantity'] =
            (product['quantity'] as int) + (item['quantity'] as int? ?? 0);
      }
    }
    return grouped.values.toList();
  }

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
        if (widget.groups.isEmpty)
          const Text('Aucune commande.', style: TextStyle(color: muted)),
        for (final group in widget.groups)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: DragTarget<Map<String, dynamic>>(
              onWillAccept: (_) => group['status'] == 'active',
              onAccept: (product) =>
                  widget.onDropProduct(group['id'] as String, product),
              builder: (context, candidates, rejected) => Material(
                color: candidates.isNotEmpty
                    ? const Color(0xFFFFEFE8)
                    : Colors.white,
                borderRadius: BorderRadius.circular(cardRadius),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    InkWell(
                      onTap: () => widget.onDetails(group['id'] as String),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 6, 4, 6),
                        child: Row(
                          children: [
                            Icon(
                              group['status'] == 'closed'
                                  ? Icons.lock_outline
                                  : Icons.people_alt_outlined,
                              color: group['status'] == 'closed'
                                  ? muted
                                  : orange,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Commande #${_formatCommandNumber(group['displayNumber'])}',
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
                              tooltip: _expanded.contains(group['id'])
                                  ? 'Masquer les produits'
                                  : 'Afficher les produits',
                              onPressed: () =>
                                  _toggleProducts(group['id'] as String),
                              icon: Icon(
                                _expanded.contains(group['id'])
                                    ? Icons.expand_less
                                    : Icons.expand_more,
                                size: 22,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_expanded.contains(group['id']))
                      _buildProductSublist(group['id'] as String),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );
  Widget _buildProductSublist(String groupId) =>
      FutureBuilder<Map<String, dynamic>>(
        future: _details[groupId],
        builder: (context, snapshot) {
          Widget content;
          if (snapshot.connectionState == ConnectionState.waiting) {
            content = const Padding(
              padding: EdgeInsets.all(12),
              child: LinearProgressIndicator(minHeight: 2),
            );
          } else if (snapshot.hasError) {
            content = Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Produits indisponibles : ${snapshot.error}',
                style: const TextStyle(color: danger, fontSize: 12),
              ),
            );
          } else {
            final items = _items(snapshot.data!);
            content = items.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Aucun produit dans cette commande.',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  )
                : Column(
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                            child: InkWell(
                              onTap: () => widget.onDetails(groupId),
                              borderRadius: BorderRadius.circular(10),
                              hoverColor: surfaceSecondary,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.local_drink_outlined,
                                      size: 18,
                                      color: orange,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '${item['name']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${item['category']}',
                                            style: const TextStyle(
                                              color: muted,
                                              fontSize: 10,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: surfaceSecondary,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        '×${item['quantity']}',
                                        style: const TextStyle(
                                          color: ink,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
          }
          return Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: border)),
              color: Colors.white,
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CommandSublistRailPainter(color: border),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                  child: content,
                ),
              ],
            ),
          );
        },
      );
}

class _CommandSublistRailPainter extends CustomPainter {
  const _CommandSublistRailPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height < 12) return;
    final path = Path()
      ..moveTo(1, 1)
      ..lineTo(1, size.height - 10)
      ..quadraticBezierTo(1, size.height - 2, 9, size.height - 2);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_CommandSublistRailPainter oldDelegate) =>
      oldDelegate.color != color;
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
        style: _cancelButtonStyle,
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Ajouter')),
    ],
  );
}
