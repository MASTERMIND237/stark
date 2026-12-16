part of '../app.dart';

class _CreateGroupDialog extends StatefulWidget {
  const _CreateGroupDialog({required this.api});
  final StarkApiClient api;
  @override
  State<_CreateGroupDialog> createState() => _CreateGroupDialogState();
}

class _CreateGroupDialogState extends State<_CreateGroupDialog> {
  final name = TextEditingController();
  final people = TextEditingController();
  bool saving = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    people.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nouvelle commande'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: name,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nom ou indication (facultatif)',
          ),
        ),
        TextField(
          controller: people,
          keyboardType: TextInputType.number,
          onSubmitted: saving ? null : (_) => _save(),
          decoration: const InputDecoration(
            labelText: 'Nombre de personnes (facultatif)',
          ),
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(error!, style: const TextStyle(color: Colors.red)),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: saving ? null : _save,
        child: Text(saving ? 'Création…' : 'Créer'),
      ),
    ],
  );
  Future<void> _save() async {
    setState(() {
      saving = true;
      error = null;
    });
    try {
      final group = await widget.api.createGroup(
        name: name.text.trim().isEmpty ? null : name.text.trim(),
        peopleCount: int.tryParse(people.text),
      );
      if (mounted) Navigator.pop(context, group['id'] as String);
    } catch (e, stack) {
      FrontendLog.error('Création commande impossible', e, stack);
      if (mounted)
        setState(() {
          saving = false;
          error = e.toString();
        });
    }
  }
}

class _GroupDetailsDialogLive extends StatefulWidget {
  const _GroupDetailsDialogLive({
    required this.api,
    required this.groupId,
    this.onChanged,
  });
  final StarkApiClient api;
  final String groupId;
  final VoidCallback? onChanged;
  @override
  State<_GroupDetailsDialogLive> createState() =>
      _GroupDetailsDialogLiveState();
}

class _GroupDetailsDialogLiveState extends State<_GroupDetailsDialogLive> {
  late Future<Map<String, dynamic>> details;
  bool? isClosed;
  @override
  void initState() {
    super.initState();
    details = widget.api.group(widget.groupId);
  }

  void _reload() {
    final refreshed = widget.api.group(widget.groupId);
    setState(() {
      details = refreshed;
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Détail du groupe'),
    content: FutureBuilder<Map<String, dynamic>>(
      future: details,
      builder: (_, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting)
          return const SizedBox(
            width: 460,
            height: 140,
            child: Center(child: CircularProgressIndicator()),
          );
        if (snapshot.hasError) return Text(snapshot.error.toString());
        final group = snapshot.data!;
        final orders = (group['orders'] as List).cast<Map>();
        isClosed = group['status'] == 'closed';
        return SizedBox(
          width: 500,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Commande #${group['displayNumber']} · ${isClosed! ? 'clôturée' : 'active'}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                Text(
                  'Total : ${group['totalAmount']} F',
                  style: const TextStyle(color: muted),
                ),
                const Divider(),
                if (orders.isEmpty)
                  const Text(
                    'Aucune commande enregistrée.',
                    style: TextStyle(color: muted),
                  ),
                for (final order in orders)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${order['totalAmount']} F · ${order['status'] == 'cancelled' ? 'annulée' : 'validée'}',
                    ),
                    subtitle: Text(
                      (order['items'] as List)
                          .map(
                            (item) =>
                                '${item['quantity']} × ${item['productName']}',
                          )
                          .join('\n'),
                    ),
                    trailing: order['status'] == 'validated'
                        ? IconButton(
                            tooltip: 'Annuler la commande',
                            icon: const Icon(
                              Icons.cancel_outlined,
                              color: Colors.red,
                            ),
                            onPressed: () async {
                              await widget.api.cancelOrder(
                                order['id'] as String,
                              );
                              _reload();
                            },
                          )
                        : null,
                  ),
              ],
            ),
          ),
        );
      },
    ),
    actions: [
      TextButton(
        onPressed: () async {
          final reopening = isClosed == true;
          try {
            if (reopening) {
              await widget.api.reopenGroup(widget.groupId);
            } else {
              final paymentMethod = await showDialog<String>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Mode de paiement'),
                  content: const Text(
                    'Choisissez le mode de paiement de cette commande.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, 'cash'),
                      child: const Text('Caisse'),
                    ),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(dialogContext, 'mobile_money'),
                      child: const Text('Mobile Money'),
                    ),
                  ],
                ),
              );
              if (paymentMethod == null || !context.mounted) return;
              await widget.api.closeGroup(
                widget.groupId,
                paymentMethod: paymentMethod,
              );
            }
            widget.onChanged?.call();
            if (context.mounted) {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    reopening ? 'Commande réouverte.' : 'Commande clôturée.',
                  ),
                ),
              );
            }
          } catch (error, stack) {
            FrontendLog.error(
              'Changement état commande impossible',
              error,
              stack,
            );
            if (context.mounted)
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Opération impossible : $error')),
              );
          }
        },
        child: Text(
          isClosed == true ? 'Réouvrir le groupe' : 'Clôturer le groupe',
        ),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Fermer'),
      ),
    ],
  );
}

class _OrderDialog extends StatefulWidget {
  const _OrderDialog({required this.api, this.initialGroupId});
  final StarkApiClient api;
  final String? initialGroupId;
  @override
  State<_OrderDialog> createState() => _OrderDialogState();
}

class _OrderDialogState extends State<_OrderDialog> {
  List<Map<String, dynamic>> groups = [];
  List<Map<String, dynamic>> products = [];
  String? groupId;
  final quantities = <String, int>{};
  bool loading = true;
  bool saving = false;
  String? error;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      groups = await widget.api.groups();
      products = await widget.api.products(availableOnly: true);
      groupId =
          widget.initialGroupId ??
          (groups.isNotEmpty ? groups.first['id'] as String : null);
    } catch (e, stack) {
      FrontendLog.error('Chargement formulaire commande impossible', e, stack);
      error = e.toString();
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Nouvelle commande'),
    content: SizedBox(
      width: 480,
      child: loading
          ? const Center(child: CircularProgressIndicator())
          : error != null
          ? Text(error!)
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 430),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: groupId,
                      decoration: const InputDecoration(labelText: 'Commande'),
                      items: [
                        for (final group in groups)
                          DropdownMenuItem(
                            value: group['id'] as String,
                            child: Text('Commande #${group['displayNumber']}'),
                          ),
                      ],
                      onChanged: (v) => setState(() => groupId = v),
                    ),
                    const SizedBox(height: 14),
                    for (final product in products)
                      Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        color: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(cardRadius),
                          side: cardBorder,
                        ),
                        child: ListTile(
                          title: Text('${product['name']}'),
                          subtitle: Text(
                            '${product['category']} · ${product['salePrice']} F · stock ${product['stockQuantity']}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                onPressed: () => setState(
                                  () => quantities[product['id']] =
                                      ((quantities[product['id']] ?? 0) - 1)
                                          .clamp(0, 999),
                                ),
                                icon: const Icon(Icons.remove),
                              ),
                              Text('${quantities[product['id']] ?? 0}'),
                              IconButton(
                                onPressed: () => setState(
                                  () => quantities[product['id']] =
                                      (quantities[product['id']] ?? 0) + 1,
                                ),
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    ),
    actions: [
      TextButton(
        onPressed: saving ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: saving ? null : _submit,
        child: Text(saving ? 'Validation…' : 'Valider'),
      ),
    ],
  );
  Future<void> _submit() async {
    final lines = quantities.entries
        .where((e) => e.value > 0)
        .map((e) => {'productId': e.key, 'quantity': e.value})
        .toList();
    if (groupId == null || lines.isEmpty) {
      setState(() => error = 'Choisis un groupe et au moins un produit.');
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await widget.api.createOrder(groupId!, lines);
      if (mounted) Navigator.pop(context, true);
    } catch (e, stack) {
      FrontendLog.error('Validation commande impossible', e, stack);
      if (mounted)
        setState(() {
          saving = false;
          error = e.toString();
        });
    }
  }
}
