part of '../app.dart';

class _SettingsScreen extends StatefulWidget {
  const _SettingsScreen({required this.api, required this.onSaved});

  final StarkApiClient api;
  final ValueChanged<Map<String, dynamic>> onSaved;

  @override
  State<_SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<_SettingsScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _threshold = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String _frequency = 'never';
  String _themeMode = 'light';
  double _fontScale = 1;
  String? _lastBackup;
  String? _error;
  Map<String, dynamic> _persistedSettings = const {};
  int _appearanceRequest = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _threshold.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final settings = await widget.api.settings();
      if (!mounted) return;
      setState(() {
        _persistedSettings = settings;
        _name.text = '${settings['barName'] ?? ''}';
        _address.text = '${settings['barAddress'] ?? ''}';
        _phone.text = '${settings['barPhone'] ?? ''}';
        _threshold.text = '${settings['criticalStockThreshold'] ?? 5}';
        _frequency = '${settings['backupFrequency'] ?? 'never'}';
        _themeMode = '${settings['themeMode'] ?? 'light'}';
        _fontScale = (settings['fontScale'] as num?)?.toDouble() ?? 1;
        _lastBackup = settings['lastAutomaticBackupAt'] as String?;
        _loading = false;
      });
    } catch (error, stack) {
      FrontendLog.error('Lecture des paramètres impossible', error, stack);
      if (mounted)
        setState(() {
          _loading = false;
          _error = '$error';
        });
    }
  }

  Future<void> _save() async {
    final threshold = int.tryParse(_threshold.text.trim());
    if (threshold == null || threshold < 0) {
      setState(() => _error = 'Entre un seuil de stock entier positif.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final settings = await widget.api.updateSettings({
        'barName': _name.text.trim(),
        'barAddress': _address.text.trim(),
        'barPhone': _phone.text.trim(),
        'criticalStockThreshold': threshold,
        'backupFrequency': _frequency,
        'themeMode': _themeMode,
        'fontScale': _fontScale,
      });
      _persistedSettings = settings;
      widget.onSaved(settings);
      if (!mounted) return;
      setState(() {
        _lastBackup = settings['lastAutomaticBackupAt'] as String?;
        _saving = false;
      });
      _showNotice(
        context,
        'Paramètres enregistrés.',
        kind: _NoticeKind.success,
      );
    } catch (error, stack) {
      FrontendLog.error(
        'Enregistrement des paramètres impossible',
        error,
        stack,
      );
      if (mounted)
        setState(() {
          _saving = false;
          _error = '$error';
        });
    }
  }

  Future<void> _changeTheme(String value) async {
    if (value == _themeMode) return;
    final previous = _themeMode;
    final request = ++_appearanceRequest;
    setState(() {
      _themeMode = value;
      _error = null;
    });
    widget.onSaved({..._persistedSettings, 'themeMode': value});
    try {
      final settings = await widget.api.updateSettings({'themeMode': value});
      if (!mounted || request != _appearanceRequest) return;
      _persistedSettings = settings;
      widget.onSaved(settings);
    } catch (error, stack) {
      FrontendLog.error('Changement de thème impossible', error, stack);
      if (!mounted || request != _appearanceRequest) return;
      setState(() {
        _themeMode = previous;
        _error = 'Le thème n’a pas pu être enregistré : $error';
      });
      widget.onSaved(_persistedSettings);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const _Loading();
    if (_error != null && _name.text.isEmpty && _threshold.text.isEmpty) {
      return _Error(message: _error!);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Paramètres',
          style: TextStyle(fontSize: 27, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 8),
        Text(
          'Identité, alertes, sauvegarde et apparence de Stark.',
          style: TextStyle(color: muted),
        ),
        const SizedBox(height: 20),
        _settingsCard(
          icon: Icons.storefront_outlined,
          title: 'Identité du bar',
          description:
              'Ces informations serviront à identifier le bar dans les rapports.',
          child: Column(
            children: [
              _field(_name, 'Nom commercial', Icons.badge_outlined),
              const SizedBox(height: 12),
              _field(_address, 'Adresse', Icons.location_on_outlined),
              const SizedBox(height: 12),
              _field(
                _phone,
                'Numéro de téléphone',
                Icons.phone_outlined,
                type: TextInputType.phone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _settingsCard(
          icon: Icons.inventory_2_outlined,
          title: 'Alertes de stock',
          description:
              'Seuil global utilisé quand un produit ne définit pas son propre seuil.',
          child: SizedBox(
            width: 280,
            child: _field(
              _threshold,
              'Seuil critique (unités)',
              Icons.notifications_active_outlined,
              type: TextInputType.number,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _settingsCard(
          icon: Icons.backup_outlined,
          title: 'Sauvegarde des données',
          description:
              'Les sauvegardes JSON sont créées localement, à côté de la base Stark.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _frequency,
                decoration: const InputDecoration(
                  labelText: 'Fréquence automatique',
                ),
                items: const [
                  DropdownMenuItem(value: 'never', child: Text('Désactivée')),
                  DropdownMenuItem(value: 'daily', child: Text('Chaque jour')),
                  DropdownMenuItem(
                    value: 'weekly',
                    child: Text('Chaque semaine'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _frequency = value);
                },
              ),
              const SizedBox(height: 8),
              Text(
                _lastBackup == null || _lastBackup!.isEmpty
                    ? 'Aucune sauvegarde automatique effectuée pour le moment.'
                    : 'Dernière sauvegarde : ${_lastBackup!.replaceFirst('T', ' ').split('.').first} UTC',
                style: TextStyle(color: muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _settingsCard(
          icon: Icons.palette_outlined,
          title: 'Apparence',
          description:
              'Le thème sombre garde les accents orange et les contours du design Stark.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'light',
                    icon: Icon(Icons.light_mode_outlined),
                    label: Text('Clair'),
                  ),
                  ButtonSegment(
                    value: 'dark',
                    icon: Icon(Icons.dark_mode_outlined),
                    label: Text('Sombre'),
                  ),
                ],
                selected: {_themeMode},
                onSelectionChanged: (values) => _changeTheme(values.first),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.text_fields),
                  const SizedBox(width: 10),
                  const Text('Taille de la police'),
                  const Spacer(),
                  Text(
                    '${(_fontScale * 100).round()} %',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Slider(
                value: _fontScale,
                min: .9,
                max: 1.3,
                divisions: 4,
                label: '${(_fontScale * 100).round()} %',
                onChanged: (value) => setState(() => _fontScale = value),
              ),
            ],
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dangerTint,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: danger.withValues(alpha: .45)),
            ),
            child: Text(_error!, style: TextStyle(color: danger)),
          ),
        ],
        const SizedBox(height: 18),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: _saving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save_outlined),
            label: Text(
              _saving ? 'Enregistrement…' : 'Enregistrer les paramètres',
            ),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? type,
  }) => TextField(
    controller: controller,
    keyboardType: type,
    decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
  );

  Widget _settingsCard({
    required IconData icon,
    required String title,
    required String description,
    required Widget child,
  }) => Card(
    color: surface,
    elevation: 0,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: cardBorder,
    ),
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: orange),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  color: ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Padding(
            padding: const EdgeInsets.only(left: 34),
            child: Text(
              description,
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    ),
  );
}
