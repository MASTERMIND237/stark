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
        style: _cancelButtonStyle,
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
  final _amountPaidController = TextEditingController();
  String? _amountGroupId;
  String paymentMethod = 'cash';
  String? paymentError;
  bool closing = false;
  int _currentTotal = 0;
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
  void dispose() {
    _amountPaidController.dispose();
    super.dispose();
  }

  Future<void> _changeGroupStatus() async {
    final reopening = isClosed == true;
    final amountPaid = int.tryParse(_amountPaidController.text);
    if (!reopening && (amountPaid == null || amountPaid < _currentTotal)) {
      setState(() {
        paymentError = amountPaid == null
            ? 'Saisissez le montant reçu.'
            : 'Montant insuffisant : il manque ${_currentTotal - amountPaid} F.';
      });
      return;
    }
    setState(() {
      closing = true;
      paymentError = null;
    });
    try {
      if (reopening) {
        await widget.api.reopenGroup(widget.groupId);
      } else {
        await widget.api.closeGroup(
          widget.groupId,
          paymentMethod: paymentMethod,
        );
      }
      widget.onChanged?.call();
      if (mounted) {
        Navigator.pop(context);
        _showNotice(
          context,
          reopening ? 'Commande réouverte.' : 'Commande clôturée.',
          kind: _NoticeKind.success,
        );
      }
    } catch (error, stack) {
      FrontendLog.error('Changement état commande impossible', error, stack);
      if (mounted) {
        setState(() => closing = false);
        _showNotice(
          context,
          'Opération impossible : $error',
          kind: _NoticeKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => BackdropFilter(
    filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
    child: AlertDialog(
      title: const Text('Détail de la commande'),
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
          _currentTotal = group['totalAmount'] as int? ?? 0;
          if (_amountGroupId != widget.groupId) {
            _amountGroupId = widget.groupId;
            _amountPaidController.clear();
          }
          final amountPaid = int.tryParse(_amountPaidController.text);
          final insufficient = amountPaid != null && amountPaid < _currentTotal;
          final balance = amountPaid == null
              ? null
              : (amountPaid - _currentTotal).abs();
          return SizedBox(
            width: 650,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Commande #${_formatCommandNumber(group['displayNumber'])} · ${isClosed! ? 'clôturée' : 'active'}',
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
                  if (!isClosed!) ...[
                    const Divider(height: 24),
                    const Text(
                      'Encaissement',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Total à payer : $_currentTotal F',
                      style: const TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _amountPaidController,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                      onChanged: (_) => setState(() => paymentError = null),
                      onSubmitted: (_) {
                        if (!closing &&
                            amountPaid != null &&
                            amountPaid >= _currentTotal) {
                          _changeGroupStatus();
                        }
                      },
                      decoration: InputDecoration(
                        labelText: 'Montant payé par le client (F)',
                        hintText: 'Saisir le montant reçu',
                        labelStyle: const TextStyle(fontSize: 15),
                        hintStyle: const TextStyle(fontSize: 14, color: muted),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 18,
                        ),
                        prefixIcon: const Icon(
                          Icons.payments_outlined,
                          size: 24,
                        ),
                        errorText: paymentError,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: insufficient ? dangerTint : successTint,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: insufficient
                              ? const Color(0xFFEBC6C6)
                              : const Color(0xFFB9D8C5),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            insufficient
                                ? 'Montant manquant'
                                : 'Monnaie à rendre',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            balance == null ? '—' : '$balance F',
                            style: TextStyle(
                              color: insufficient ? danger : success,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: () =>
                              setState(() => paymentMethod = 'cash'),
                          icon: Icon(
                            paymentMethod == 'cash'
                                ? Icons.check_circle_outline
                                : Icons.point_of_sale_outlined,
                          ),
                          label: const Text('Caisse'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(120, 48),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: () =>
                              setState(() => paymentMethod = 'mobile_money'),
                          icon: Icon(
                            paymentMethod == 'mobile_money'
                                ? Icons.check_circle_outline
                                : Icons.phone_android_outlined,
                          ),
                          label: const Text('Mobile Money'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(170, 48),
                            textStyle: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                            foregroundColor: ink,
                            side: BorderSide(
                              color: paymentMethod == 'mobile_money'
                                  ? ink
                                  : border,
                              width: paymentMethod == 'mobile_money' ? 1.5 : 1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
      actions: [
        if (isClosed == true)
          TextButton(
            onPressed: closing ? null : _changeGroupStatus,
            child: Text(closing ? 'Réouverture…' : 'Réouvrir la commande'),
          ),
        if (isClosed != true)
          FilledButton(
            onPressed: closing ? null : _changeGroupStatus,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFF1DEDE),
              foregroundColor: const Color(0xFF895858),
              side: const BorderSide(color: Color(0xFFDC2626), width: 1),
              minimumSize: const Size(120, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (closing) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 8),
                ] else ...[
                  const Icon(Icons.lock_outline, size: 18),
                  const SizedBox(width: 8),
                ],
                Text(closing ? 'Clôture…' : 'Clôturer'),
              ],
            ),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
      ],
    ),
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
                            child: Text(
                              'Commande #${_formatCommandNumber(group['displayNumber'])}',
                            ),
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
        style: _cancelButtonStyle,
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
