import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/security/user_role.dart';
import '../../../core/services/logistics_api_service.dart';
import '../../../core/utils/dio_error_message.dart';

class LogisticsHubScreen extends ConsumerStatefulWidget {
  const LogisticsHubScreen({super.key});

  @override
  ConsumerState<LogisticsHubScreen> createState() => _LogisticsHubScreenState();
}

class _LogisticsHubScreenState extends ConsumerState<LogisticsHubScreen> {
  bool _loading = true;
  String? _error;
  String _tab = 'stocks';
  List<dynamic> _rows = [];
  List<dynamic> _catalog = [];

  bool _has(String role, List<String> roles) => roles.contains(role);

  String _code(UserRole? role) => switch (role) {
        UserRole.admin => 'ADMIN',
        UserRole.founder => 'FOUNDER',
        UserRole.director => 'DIRECTOR',
        UserRole.secretary => 'SECRETARY',
        UserRole.accountant => 'ACCOUNTANT',
        UserRole.teacher => 'TEACHER',
        UserRole.surveillant => 'SURVEILLANT',
        UserRole.educator => 'EDUCATOR',
        UserRole.rh => 'RH',
        _ => '',
      };

  List<String> _tabsFor(String role) {
    const all = {
      'achats': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT'],
      'stocks': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY'],
      'demandes': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'TEACHER', 'SURVEILLANT', 'EDUCATOR'],
      'patrimoine': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'RH'],
      'maintenance': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'SURVEILLANT', 'EDUCATOR'],
      'flotte': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY'],
      'cantine': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY'],
    };
    return all.entries.where((e) => e.value.contains(role)).map((e) => e.key).toList();
  }

  Future<void> _load(String tab) async {
    setState(() {
      _loading = true;
      _error = null;
      _tab = tab;
    });
    try {
      final map = {
        'achats': LogisticsApiService.purchases,
        'stocks': LogisticsApiService.stock,
        'demandes': LogisticsApiService.requests,
        'patrimoine': LogisticsApiService.assets,
        'maintenance': LogisticsApiService.maintenance,
        'flotte': LogisticsApiService.fleet,
        'cantine': LogisticsApiService.canteen,
      };
      _rows = await map[tab]!();
      if (tab == 'demandes') {
        try {
          _catalog = await LogisticsApiService.stock();
        } catch (_) {
          _catalog = [];
        }
      } else if (tab == 'maintenance') {
        try {
          _catalog = await LogisticsApiService.assets();
        } catch (_) {
          _catalog = [];
        }
      } else {
        _catalog = [];
      }
    } catch (e) {
      _rows = [];
      _error = e is DioException ? dioErrorMessage(e, fallback: 'Chargement impossible') : '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function() fn) async {
    try {
      await fn();
      await _load(_tab);
    } catch (e) {
      if (!mounted) return;
      final msg = e is DioException ? dioErrorMessage(e, fallback: 'Action refusée') : '$e';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<int?> _askQty(String title) async {
    final ctrl = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: const InputDecoration(labelText: 'Quantité'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text) ?? 0),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (qty == null || qty < 1) return null;
    return qty;
  }

  Future<Map<String, String>?> _form(
    String title,
    List<({String key, String label, bool number})> fields, [
    Map<String, String>? initial,
  ]) async {
    final ctrls = {
      for (final field in fields) field.key: TextEditingController(text: initial?[field.key] ?? ''),
    };
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final field in fields)
                TextField(
                  controller: ctrls[field.key],
                  keyboardType: field.number ? TextInputType.number : TextInputType.text,
                  inputFormatters: field.number ? [FilteringTextInputFormatter.digitsOnly] : null,
                  decoration: InputDecoration(labelText: field.label),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    final values = {for (final field in fields) field.key: ctrls[field.key]!.text.trim()};
    for (final ctrl in ctrls.values) {
      ctrl.dispose();
    }
    if (ok != true) return null;
    return values;
  }

  Future<void> _openPurchase() async {
    List<dynamic> suppliers = [];
    try {
      suppliers = await LogisticsApiService.suppliers();
    } catch (_) {
      suppliers = [];
    }
    if (!mounted) return;
    final lines = <_Line>[
      _Line(),
    ];
    String? supplierId;
    final note = TextEditingController();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom, left: 16, right: 16, top: 16),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Bon de commande', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: '',
                  decoration: const InputDecoration(labelText: 'Fournisseur'),
                  items: [
                    const DropdownMenuItem(value: '', child: Text('Sans fournisseur')),
                    ...suppliers.map((s) {
                      final m = Map<String, dynamic>.from(s as Map);
                      return DropdownMenuItem(value: '${m['id']}', child: Text('${m['name']}'));
                    }),
                  ],
                  onChanged: (v) => setLocal(() => supplierId = (v == null || v.isEmpty) ? null : v),
                ),
                const SizedBox(height: 8),
                TextField(controller: note, decoration: const InputDecoration(labelText: 'Note')),
                const SizedBox(height: 12),
                ...lines.map((line) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Expanded(flex: 3, child: TextField(controller: line.label, decoration: const InputDecoration(labelText: 'Article'))),
                        const SizedBox(width: 8),
                        Expanded(child: TextField(controller: line.qty, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Qté'))),
                        const SizedBox(width: 8),
                        Expanded(flex: 2, child: TextField(controller: line.cost, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Prix'))),
                      ]),
                    )),
                TextButton(
                  onPressed: () => setLocal(() => lines.add(_Line())),
                  child: const Text('Ajouter une ligne'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Créer le bon'),
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok == true) {
      final payload = lines
          .where((l) => l.label.text.trim().isNotEmpty)
          .map((l) => {
                'label': l.label.text.trim(),
                'qty': int.tryParse(l.qty.text) ?? 1,
                'unitCostXof': int.tryParse(l.cost.text) ?? 0,
              })
          .toList();
      if (payload.isEmpty) return;
      await _run(() => LogisticsApiService.createPurchase(
            lines: payload,
            supplierId: supplierId,
            note: note.text.trim(),
          ));
    }
    note.dispose();
    for (final line in lines) {
      line.dispose();
    }
  }

  @override
  void initState() {
    super.initState();
    final role = _code(ref.read(authProvider).role);
    final tabs = _tabsFor(role);
    _load(tabs.isEmpty ? 'demandes' : tabs.first);
  }

  @override
  Widget build(BuildContext context) {
    final role = _code(ref.watch(authProvider).role);
    final tabs = _tabsFor(role);
    final canCreatePurchase = ['ADMIN', 'FOUNDER', 'ACCOUNTANT'].contains(role);
    return Scaffold(
      appBar: AppBar(title: const Text('Logistique')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(8),
            child: Row(
              children: tabs
                  .map((t) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(_tabLabel(t)),
                          selected: _tab == t,
                          onSelected: (_) => _load(t),
                        ),
                      ))
                  .toList(),
            ),
          ),
          if (_error != null)
            Padding(padding: const EdgeInsets.all(8), child: Text(_error!, style: const TextStyle(color: Colors.red))),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : ListView.separated(
                    itemCount: _rows.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final row = Map<String, dynamic>.from(_rows[i] as Map);
                      return ListTile(
                        title: Text(_title(row)),
                        subtitle: Text(_subtitle(row)),
                        trailing: _actions(role, row),
                      );
                    },
                  ),
          ),
          _composer(role, canCreatePurchase),
        ],
      ),
    );
  }

  String _tabLabel(String id) => switch (id) {
        'achats' => 'Achats',
        'stocks' => 'Stocks',
        'demandes' => 'Demandes',
        'patrimoine' => 'Patrimoine',
        'maintenance' => 'Maintenance',
        'flotte' => 'Flotte',
        'cantine' => 'Cantine',
        _ => id,
      };

  String _title(Map<String, dynamic> row) {
    final lines = row['lines'];
    if (lines is List && lines.isNotEmpty) {
      final first = Map<String, dynamic>.from(lines.first as Map);
      final more = lines.length > 1 ? ' +${lines.length - 1}' : '';
      return '${first['label'] ?? 'Bon'}$more';
    }
    return '${row['name'] ?? row['title'] ?? row['kind'] ?? '—'}';
  }

  String _subtitle(Map<String, dynamic> row) {
    final parts = <String>[];
    if (row['status'] != null) parts.add('${row['status']}');
    final supplier = row['supplier'];
    if (supplier is Map && supplier['name'] != null) parts.add('${supplier['name']}');
    if (row['kind'] != null) parts.add(_fleetLabel('${row['kind']}'));
    if (row['category'] != null) parts.add('${row['category']}');
    if (row['qty'] != null) {
      parts.add('qté ${row['qty']}${row['unit'] != null ? ' ${row['unit']}' : ''}');
      if (row['minQty'] != null) parts.add('seuil ${row['minQty']}');
      final min = (row['minQty'] as num?)?.toInt() ?? 0;
      final qty = (row['qty'] as num?)?.toInt() ?? 0;
      if (min > 0 && qty <= min) parts.add('sous le seuil');
    }
    if (row['serial'] != null) parts.add('série ${row['serial']}');
    if (row['holderName'] != null) parts.add('détenteur ${row['holderName']}');
    if (row['location'] != null) parts.add('lieu ${row['location']}');
    if (row['purchaseValueXof'] != null) parts.add('valeur ${row['purchaseValueXof']} F');
    final maintenance = (row['maintenanceCostXof'] as num?)?.toInt() ?? 0;
    if (maintenance > 0) parts.add('maintenance $maintenance F');
    final cost = (row['costXof'] as num?)?.toInt() ?? 0;
    if (row['status'] == 'CLOSED' || cost > 0) {
      if (row['costXof'] != null) parts.add('coût $cost F');
    }
    if (row['odometer'] != null) parts.add('${row['odometer']} km');
    final asset = row['asset'];
    if (asset is Map && asset['name'] != null) parts.add('${asset['name']}');
    if (row['totalXof'] != null) parts.add('${row['totalXof']} F');
    final lines = row['lines'];
    if (lines is List) {
      for (final raw in lines.take(3)) {
        final line = Map<String, dynamic>.from(raw as Map);
        parts.add('${line['qty']} × ${line['label']}');
      }
    }
    return parts.join(' · ');
  }

  String _fleetLabel(String kind) => switch (kind) {
        'FUEL' => 'Carburant',
        'SERVICE' => 'Entretien',
        'PAPER' => 'Péage',
        _ => kind,
      };

  bool _low(Map<String, dynamic> row) {
    final min = (row['minQty'] as num?)?.toInt() ?? 0;
    final qty = (row['qty'] as num?)?.toInt() ?? 0;
    return min > 0 && qty <= min;
  }

  bool _recentFleet(Map<String, dynamic> row) {
    final raw = row['createdAt'];
    if (raw == null) return false;
    final at = DateTime.tryParse('$raw');
    if (at == null) return false;
    return DateTime.now().difference(at) < const Duration(hours: 48);
  }

  Widget _composer(String role, bool canCreatePurchase) {
    String? label;
    VoidCallback? onPressed;
    if (_tab == 'achats' && canCreatePurchase) {
      label = 'Nouveau bon';
      onPressed = _openPurchase;
    } else if (_tab == 'stocks' && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT', 'SECRETARY'])) {
      label = 'Ajouter un article';
      onPressed = () => _addStock();
    } else if (_tab == 'demandes' && _has(role, ['ADMIN', 'FOUNDER', 'SECRETARY', 'TEACHER', 'SURVEILLANT', 'EDUCATOR'])) {
      label = 'Nouvelle demande';
      onPressed = () => _addRequest();
    } else if (_tab == 'patrimoine' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR'])) {
      label = 'Ajouter un bien';
      onPressed = () => _editAsset(null);
    } else if (_tab == 'maintenance' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR', 'SECRETARY', 'SURVEILLANT', 'EDUCATOR'])) {
      label = 'Ouvrir un ticket';
      onPressed = () => _addTicket();
    } else if (_tab == 'flotte' && _has(role, ['ADMIN', 'FOUNDER', 'SECRETARY'])) {
      label = 'Noter une dépense';
      onPressed = () => _editFleet(null);
    } else if (_tab == 'cantine' && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT', 'SECRETARY'])) {
      label = 'Ajouter un ingrédient';
      onPressed = () => _addCanteen();
    }
    if (label == null || onPressed == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(width: double.infinity, child: FilledButton(onPressed: onPressed, child: Text(label))),
    );
  }

  Future<void> _addStock() async {
    final values = await _form('Article', [
      (key: 'name', label: 'Nom', number: false),
      (key: 'unit', label: 'Unité', number: false),
      (key: 'minQty', label: 'Seuil d’alerte', number: true),
    ]);
    if (values == null || values['name']!.isEmpty) return;
    await _run(() => LogisticsApiService.createStock(
          values['name']!,
          int.tryParse(values['minQty'] ?? '') ?? 0,
          unit: values['unit'],
        ));
  }

  Future<void> _addRequest() async {
    final values = await _form('Demande', [
      (key: 'title', label: 'Titre', number: false),
      (key: 'note', label: 'Note', number: false),
    ]);
    if (values == null || values['title']!.isEmpty) return;
    await _run(() => LogisticsApiService.createRequest(values['title']!, note: values['note']));
  }

  Future<void> _addCanteen() async {
    final values = await _form('Ingrédient', [
      (key: 'name', label: 'Nom', number: false),
      (key: 'unit', label: 'Unité', number: false),
      (key: 'minQty', label: 'Seuil d’alerte', number: true),
    ]);
    if (values == null || values['name']!.isEmpty) return;
    await _run(() => LogisticsApiService.createIngredient(
          values['name']!,
          int.tryParse(values['minQty'] ?? '') ?? 0,
          values['unit'],
        ));
  }

  Future<void> _editAsset(Map<String, dynamic>? row) async {
    final values = await _form(
      row == null ? 'Nouveau bien' : 'Modifier le bien',
      [
        (key: 'name', label: 'Nom', number: false),
        (key: 'category', label: 'Catégorie', number: false),
        (key: 'location', label: 'Lieu', number: false),
        (key: 'holderName', label: 'Détenteur', number: false),
        (key: 'serial', label: 'N° de série', number: false),
        (key: 'purchaseValueXof', label: 'Valeur (FCFA)', number: true),
      ],
      row == null
          ? null
          : {
              'name': '${row['name'] ?? ''}',
              'category': '${row['category'] ?? ''}',
              'location': '${row['location'] ?? ''}',
              'holderName': '${row['holderName'] ?? ''}',
              'serial': '${row['serial'] ?? ''}',
              'purchaseValueXof': '${row['purchaseValueXof'] ?? ''}',
            },
    );
    if (values == null || (row == null && values['name']!.isEmpty)) return;
    final owner = _has(_code(ref.read(authProvider).role), ['ADMIN', 'FOUNDER', 'DIRECTOR']);
    final data = {
      if (owner) 'name': values['name'],
      'category': values['category'],
      'location': values['location'],
      'holderName': values['holderName'],
      'serial': values['serial'],
      if (owner) 'purchaseValueXof': int.tryParse(values['purchaseValueXof'] ?? '') ?? 0,
    };
    if (row == null) {
      await _run(() => LogisticsApiService.createAsset(
            name: values['name']!,
            category: values['category'],
            location: values['location'],
            holderName: values['holderName'],
            serial: values['serial'],
            purchaseValueXof: int.tryParse(values['purchaseValueXof'] ?? '') ?? 0,
          ));
    } else {
      await _run(() => LogisticsApiService.updateAsset('${row['id']}', data));
    }
  }

  Future<void> _addTicket([Map<String, dynamic>? asset]) async {
    final values = await _form('Ticket', [
      (key: 'title', label: 'Panne ou travail', number: false),
      (key: 'note', label: 'Description de la panne', number: false),
    ], asset == null ? null : {'title': 'Panne : ${asset['name']}', 'note': ''});
    if (values == null || values['title']!.isEmpty) return;
    if ((values['note'] ?? '').trim().length < 5) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Décrivez la panne')));
      return;
    }
    String? assetId = asset == null ? null : '${asset['id']}';
    if (asset == null && _catalog.isNotEmpty && mounted) {
      assetId = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Bien concerné'),
          children: [
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Aucun')),
            ..._catalog.map((raw) {
              final item = Map<String, dynamic>.from(raw as Map);
              return SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, '${item['id']}'),
                child: Text('${item['name']}'),
              );
            }),
          ],
        ),
      );
    }
    await _run(() => LogisticsApiService.createTicket(
          title: values['title']!,
          note: values['note'],
          assetId: assetId,
        ));
  }

  Future<void> _editFleet(Map<String, dynamic>? row) async {
    var kind = '${row?['kind'] ?? 'FUEL'}';
    final values = await _form(
      row == null ? 'Dépense flotte' : 'Corriger',
      [
        (key: 'amountXof', label: 'Montant (FCFA)', number: true),
        (key: 'odometer', label: 'Kilométrage', number: true),
        (key: 'note', label: 'Note', number: false),
      ],
      row == null
          ? null
          : {
              'amountXof': '${row['amountXof'] ?? ''}',
              'odometer': '${row['odometer'] ?? ''}',
              'note': '${row['note'] ?? ''}',
            },
    );
    if (values == null) return;
    if (!mounted) return;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Type'),
        children: [
          for (final entry in const {'FUEL': 'Carburant', 'SERVICE': 'Entretien', 'PAPER': 'Péage'}.entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, entry.key), child: Text(entry.value)),
        ],
      ),
    );
    kind = picked ?? kind;
    final data = {
      'kind': kind,
      'amountXof': int.tryParse(values['amountXof'] ?? '') ?? 0,
      'odometer': int.tryParse(values['odometer'] ?? ''),
      'note': values['note'],
    };
    if (row == null) {
      await _run(() => LogisticsApiService.createFleet(
            kind: kind,
            note: values['note'],
            amountXof: int.tryParse(values['amountXof'] ?? '') ?? 0,
            odometer: int.tryParse(values['odometer'] ?? ''),
          ));
    } else {
      await _run(() => LogisticsApiService.updateFleet('${row['id']}', data));
    }
  }

  Future<void> _proposePurchase(Map<String, dynamic> row) async {
    final min = (row['minQty'] as num?)?.toInt() ?? 0;
    final qty = (row['qty'] as num?)?.toInt() ?? 0;
    final suggestion = row['suggestion'];
    final recommended = suggestion is Map
        ? (suggestion['recommendedQty'] as num?)?.toInt() ?? 1
        : (min * 2 - qty).clamp(1, 100000);
    final supplierId = suggestion is Map ? suggestion['supplierId'] as String? : null;
    await _run(() => LogisticsApiService.createPurchase(
          supplierId: supplierId,
          note: 'Proposition automatique — stock sous le seuil',
          lines: [
            {
              'label': '${row['name']}',
              'qty': recommended,
              'unitCostXof': (row['unitCostXof'] as num?)?.toInt() ?? 0,
            },
          ],
        ));
  }

  Widget? _actions(String role, Map<String, dynamic> row) {
    final id = '${row['id']}';
    final status = '${row['status'] ?? ''}';
    final entries = <PopupMenuEntry<String>>[];
    void add(String value, String label) => entries.add(PopupMenuItem(value: value, child: Text(label)));

    if (_tab == 'achats' && status == 'SUBMITTED' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR'])) {
      add('approve', 'Valider');
      add('reject', 'Rejeter');
    }
    if (_tab == 'achats' && status == 'APPROVED' && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT'])) {
      add('receive', 'Réceptionner');
    }
    if (_tab == 'stocks' && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT', 'SECRETARY'])) {
      add('in', 'Entrée');
      add('out', 'Sortie');
      add('edit-stock', 'Modifier');
      add('retire-stock', 'Retirer');
    }
    if (_tab == 'stocks' && _low(row) && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT'])) {
      add('po', 'Créer le bon proposé');
    }
    if (_tab == 'demandes' && status == 'OPEN' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT'])) {
      add('accept', 'Accepter');
      add('refuse', 'Refuser');
    }
    if (_tab == 'demandes' && status == 'APPROVED' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT'])) {
      add('serve', 'Servie');
    }
    if (_tab == 'patrimoine' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR', 'SECRETARY'])) {
      add('edit-asset', 'Modifier');
    }
    if (_tab == 'patrimoine' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR', 'SECRETARY', 'SURVEILLANT', 'EDUCATOR'])) {
      add('fault', 'Signaler une panne');
    }
    if (_tab == 'patrimoine' && _has(role, ['ADMIN', 'FOUNDER', 'DIRECTOR'])) {
      add('retire-asset', 'Retirer');
    }
    if (_tab == 'maintenance' && status != 'CLOSED' && _has(role, ['ADMIN', 'FOUNDER'])) {
      add('close', 'Clôturer');
    }
    if (_tab == 'flotte' && _recentFleet(row) && _has(role, ['ADMIN', 'FOUNDER', 'SECRETARY'])) {
      add('correct', 'Corriger');
    }
    if (_tab == 'cantine' && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT', 'SECRETARY'])) {
      add('restock', 'Entrée');
      add('use', 'Utiliser');
      add('edit-canteen', 'Modifier');
    }
    if (_tab == 'cantine' && _low(row) && _has(role, ['ADMIN', 'FOUNDER', 'ACCOUNTANT'])) {
      add('po', 'Créer le bon proposé');
    }
    if (entries.isEmpty) return null;
    return PopupMenuButton<String>(
      onSelected: (action) => _onAction(action, row, id),
      itemBuilder: (_) => entries,
    );
  }

  Future<void> _onAction(String action, Map<String, dynamic> row, String id) async {
    switch (action) {
      case 'approve':
        await _run(() => LogisticsApiService.setPurchase(id, 'APPROVED'));
      case 'reject':
        await _run(() => LogisticsApiService.setPurchase(id, 'REJECTED'));
      case 'receive':
        await _run(() => LogisticsApiService.setPurchase(id, 'RECEIVED'));
      case 'in':
        final qty = await _askQty('Entrée de stock');
        if (qty == null) return;
        await _run(() => LogisticsApiService.moveStock(id, 'IN', qty));
      case 'out':
        final qty = await _askQty('Sortie de stock');
        if (qty == null) return;
        await _run(() => LogisticsApiService.moveStock(id, 'OUT', qty));
      case 'edit-stock':
        final values = await _form('Modifier l’article', [
          (key: 'name', label: 'Nom', number: false),
          (key: 'unit', label: 'Unité', number: false),
          (key: 'minQty', label: 'Seuil', number: true),
        ], {
          'name': '${row['name'] ?? ''}',
          'unit': '${row['unit'] ?? ''}',
          'minQty': '${row['minQty'] ?? ''}',
        });
        if (values == null || values['name']!.isEmpty) return;
        await _run(() => LogisticsApiService.updateStock(id, {
              'name': values['name'],
              'unit': values['unit'],
              'minQty': int.tryParse(values['minQty'] ?? '') ?? 0,
            }));
      case 'retire-stock':
        final ok = await _confirm('Retirer « ${row['name']} » du stock ?');
        if (ok != true) return;
        await _run(() => LogisticsApiService.updateStock(id, {'isActive': false}));
      case 'po':
        await _proposePurchase(row);
      case 'accept':
        await _run(() => LogisticsApiService.setRequest(id, 'APPROVED'));
      case 'refuse':
        await _run(() => LogisticsApiService.setRequest(id, 'REJECTED'));
      case 'serve':
        final qty = await _askQty('Quantité à sortir');
        if (qty == null) return;
        String? stockId;
        if (_catalog.isNotEmpty && mounted) {
          stockId = await showDialog<String>(
            context: context,
            builder: (ctx) => SimpleDialog(
              title: const Text('Article à sortir'),
              children: [
                SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Aucun')),
                ..._catalog.map((raw) {
                  final item = Map<String, dynamic>.from(raw as Map);
                  return SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, '${item['id']}'),
                    child: Text('${item['name']}'),
                  );
                }),
              ],
            ),
          );
        }
        await _run(() => LogisticsApiService.setRequest(
              id,
              'FULFILLED',
              stockItemId: (stockId == null || stockId.isEmpty) ? null : stockId,
              qty: (stockId == null || stockId.isEmpty) ? null : qty,
            ));
      case 'edit-asset':
        await _editAsset(row);
      case 'fault':
        await _addTicket(row);
      case 'retire-asset':
        final ok = await _confirm('Retirer « ${row['name']} » du parc ?');
        if (ok != true) return;
        await _run(() => LogisticsApiService.updateAsset(id, {'isActive': false}));
      case 'close':
        final values = await _form('Clôturer', [
          (key: 'note', label: 'Résolution (optionnel)', number: false),
          (key: 'costXof', label: 'Coût (FCFA)', number: true),
        ]);
        if (values == null) return;
        await _run(() => LogisticsApiService.closeTicket(
              id,
              note: values['note'],
              costXof: int.tryParse(values['costXof'] ?? '') ?? 0,
            ));
      case 'correct':
        await _editFleet(row);
      case 'restock':
        final qty = await _askQty('Entrée cantine');
        if (qty == null) return;
        await _run(() => LogisticsApiService.restockIngredient(id, qty: qty));
      case 'use':
        final qty = await _askQty('Utiliser');
        if (qty == null) return;
        await _run(() => LogisticsApiService.useIngredient(id, qty: qty));
      case 'edit-canteen':
        final values = await _form('Modifier', [
          (key: 'name', label: 'Nom', number: false),
          (key: 'unit', label: 'Unité', number: false),
          (key: 'minQty', label: 'Seuil', number: true),
        ], {
          'name': '${row['name'] ?? ''}',
          'unit': '${row['unit'] ?? ''}',
          'minQty': '${row['minQty'] ?? ''}',
        });
        if (values == null || values['name']!.isEmpty) return;
        await _run(() => LogisticsApiService.updateIngredient(id, {
              'name': values['name'],
              'unit': values['unit'],
              'minQty': int.tryParse(values['minQty'] ?? '') ?? 0,
            }));
    }
  }

  Future<bool?> _confirm(String message) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Retirer')),
        ],
      ),
    );
  }
}

class _Line {
  final label = TextEditingController();
  final qty = TextEditingController(text: '1');
  final cost = TextEditingController(text: '0');
  void dispose() {
    label.dispose();
    qty.dispose();
    cost.dispose();
  }
}
