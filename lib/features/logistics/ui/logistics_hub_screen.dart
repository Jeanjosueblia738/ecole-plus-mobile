import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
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

  @override
  void dispose() {
    _input.dispose();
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
        UserRole.rh => 'RH',
        _ => '',
      };

  List<String> _tabsFor(String role) {
    const all = {
      'achats': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT'],
      'stocks': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY'],
      'demandes': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'TEACHER', 'SURVEILLANT'],
      'patrimoine': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'RH'],
      'maintenance': ['ADMIN', 'FOUNDER', 'DIRECTOR', 'ACCOUNTANT', 'SECRETARY', 'SURVEILLANT'],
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
                          label: Text(t),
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
                      final title = '${row['name'] ?? row['title'] ?? row['kind'] ?? '—'}';
                      final status = '${row['status'] ?? ''}';
                      final qty = row['qty'];
                      return ListTile(
                        title: Text(title),
                        subtitle: Text([status, if (qty != null) 'qté $qty'].where((s) => s.isNotEmpty).join(' · ')),
                        trailing: _actions(role, row),
                      );
                    },
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: TextField(controller: _input, decoration: const InputDecoration(hintText: 'Libellé', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () async {
                    final name = _input.text.trim();
                    if (name.isEmpty) return;
                    await _run(() async {
                      switch (_tab) {
                        case 'achats':
                          await LogisticsApiService.createPurchase(name, 0);
                        case 'stocks':
                          await LogisticsApiService.createStock(name, 0);
                        case 'demandes':
                          await LogisticsApiService.createRequest(name);
                        case 'patrimoine':
                          await LogisticsApiService.createAsset(name);
                        case 'maintenance':
                          await LogisticsApiService.createTicket(name);
                        case 'flotte':
                          await LogisticsApiService.createFleet(name, 0);
                        default:
                          await LogisticsApiService.createIngredient(name);
                      }
                    });
                    _input.clear();
                  },
                  child: const Text('Ajouter'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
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
        IconButton(icon: const Icon(Icons.add), onPressed: () => _run(() => LogisticsApiService.moveStock(id, 'IN'))),
        IconButton(icon: const Icon(Icons.remove), onPressed: () => _run(() => LogisticsApiService.moveStock(id, 'OUT'))),
      ]);
    }
    if (_tab == 'cantine' && move) {
      return IconButton(icon: const Icon(Icons.remove), onPressed: () => _run(() => LogisticsApiService.useIngredient(id)));
    }
    if (_tab == 'maintenance' && status != 'CLOSED' && ['ADMIN', 'FOUNDER'].contains(role)) {
      return IconButton(icon: const Icon(Icons.task_alt), onPressed: () => _run(() => LogisticsApiService.closeTicket(id)));
    }
    return null;
  }
}
