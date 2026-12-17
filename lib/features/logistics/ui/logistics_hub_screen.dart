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
  final _input = TextEditingController();
  final _extra = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    _extra.dispose();
    super.dispose();
  }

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
          if (_tab != 'achats')
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(child: TextField(controller: _input, decoration: const InputDecoration(hintText: 'Libellé', border: OutlineInputBorder()))),
                  if (_tab == 'stocks' || _tab == 'cantine') ...[
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _extra,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(hintText: 'Seuil', border: OutlineInputBorder()),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      final name = _input.text.trim();
                      if (name.isEmpty) return;
                      final extra = int.tryParse(_extra.text) ?? 0;
                      await _run(() async {
                        switch (_tab) {
                          case 'stocks':
                            await LogisticsApiService.createStock(name, extra);
                          case 'demandes':
                            await LogisticsApiService.createRequest(name);
                          case 'patrimoine':
                            await LogisticsApiService.createAsset(name);
                          case 'maintenance':
                            await LogisticsApiService.createTicket(name);
                          case 'flotte':
                            await LogisticsApiService.createFleet(name, extra);
                          default:
                            await LogisticsApiService.createIngredient(name, extra);
                        }
                      });
                      _input.clear();
                      _extra.clear();
                    },
                    child: const Text('Ajouter'),
                  ),
                ],
              ),
            )
          else if (canCreatePurchase)
            Padding(
              padding: const EdgeInsets.all(12),
              child: FilledButton(onPressed: _openPurchase, child: const Text('Nouveau bon')),
            ),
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
    if (row['qty'] != null) {
      parts.add('qté ${row['qty']}');
      if (row['minQty'] != null) parts.add('seuil ${row['minQty']}');
      final min = (row['minQty'] as num?)?.toInt() ?? 0;
      final qty = (row['qty'] as num?)?.toInt() ?? 0;
      if (min > 0 && qty <= min) parts.add('sous le seuil');
    }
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

  Widget? _actions(String role, Map<String, dynamic> row) {
    final id = '${row['id']}';
    final status = '${row['status'] ?? ''}';
    final approve = ['ADMIN', 'FOUNDER', 'DIRECTOR'].contains(role);
    final receive = ['ADMIN', 'FOUNDER', 'ACCOUNTANT'].contains(role);
    final move = ['ADMIN', 'FOUNDER', 'ACCOUNTANT', 'SECRETARY'].contains(role);
    if (_tab == 'achats' && status == 'SUBMITTED' && approve) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.check, color: Colors.green), onPressed: () => _run(() => LogisticsApiService.setPurchase(id, 'APPROVED'))),
        IconButton(icon: const Icon(Icons.close, color: Colors.red), onPressed: () => _run(() => LogisticsApiService.setPurchase(id, 'REJECTED'))),
      ]);
    }
    if (_tab == 'achats' && status == 'APPROVED' && receive) {
      return IconButton(icon: const Icon(Icons.inventory), onPressed: () => _run(() => LogisticsApiService.setPurchase(id, 'RECEIVED')));
    }
    if (_tab == 'stocks' && move) {
      return Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
          icon: const Icon(Icons.add),
          onPressed: () async {
            final qty = await _askQty('Entrée de stock');
            if (qty == null) return;
            await _run(() => LogisticsApiService.moveStock(id, 'IN', qty));
          },
        ),
        IconButton(
          icon: const Icon(Icons.remove),
          onPressed: () async {
            final qty = await _askQty('Sortie de stock');
            if (qty == null) return;
            await _run(() => LogisticsApiService.moveStock(id, 'OUT', qty));
          },
        ),
      ]);
    }
    if (_tab == 'cantine' && move) {
      return IconButton(
        icon: const Icon(Icons.remove),
        onPressed: () async {
          final qty = await _askQty('Sortie cantine');
          if (qty == null) return;
          await _run(() => LogisticsApiService.useIngredient(id, qty: qty));
        },
      );
    }
    if (_tab == 'maintenance' && status != 'CLOSED' && ['ADMIN', 'FOUNDER'].contains(role)) {
      return IconButton(icon: const Icon(Icons.task_alt), onPressed: () => _run(() => LogisticsApiService.closeTicket(id)));
    }
    return null;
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
