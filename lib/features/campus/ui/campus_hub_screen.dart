import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/services/campus_api_service.dart';
import '../../../core/services/students_api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dio_error_message.dart';

/// Hub campus : bibliothèque, transport, cantine.
class CampusHubScreen extends ConsumerStatefulWidget {
  const CampusHubScreen({super.key});

  @override
  ConsumerState<CampusHubScreen> createState() => _CampusHubScreenState();
}

class _CampusHubScreenState extends ConsumerState<CampusHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _overview;
  List<dynamic> _books = [];
  List<dynamic> _loans = [];
  List<dynamic> _routes = [];
  List<dynamic> _plans = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() {
      if (!_tabs.indexIsChanging && mounted) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String _errMsg(Object e, {String fallback = 'Erreur'}) {
    if (e is DioException) {
      return dioErrorMessage(e, fallback: fallback);
    }
    return e.toString().replaceFirst('Exception: ', '');
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        CampusApiService.overview(),
        CampusApiService.listBooks(),
        CampusApiService.listRoutes(),
        CampusApiService.listPlans(),
        CampusApiService.loans(),
      ]);
      _overview = Map<String, dynamic>.from(results[0] as Map);
      _books = results[1] as List<dynamic>;
      _routes = results[2] as List<dynamic>;
      _plans = results[3] as List<dynamic>;
      _loans = results[4] as List<dynamic>;
    } catch (e) {
      _overview = null;
      _books = [];
      _loans = [];
      _routes = [];
      _plans = [];
      _error = _errMsg(e, fallback: 'Chargement campus impossible');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _fmtXof(dynamic v) {
    final n = (v is num) ? v.toInt() : int.tryParse('$v') ?? 0;
    final s = n.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]} ',
    );
    return '$s FCFA';
  }

  Future<void> _showCreateBook() async {
    final titleCtrl = TextEditingController();
    final authorCtrl = TextEditingController();
    final qtyCtrl = TextEditingController(text: '1');
    final spotCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvel ouvrage'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Titre *'),
                textCapitalization: TextCapitalization.sentences,
              ),
              TextField(
                controller: authorCtrl,
                decoration:
                    const InputDecoration(labelText: 'Auteur (optionnel)'),
              ),
              TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Exemplaires'),
              ),
              TextField(
                controller: spotCtrl,
                decoration: const InputDecoration(labelText: 'Rayon (optionnel)'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final title = titleCtrl.text.trim();
    if (title.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le titre est obligatoire'),
          backgroundColor: dangerRed,
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final payload = <String, dynamic>{
        'title': title,
        'quantity': int.tryParse(qtyCtrl.text.trim()) ?? 1,
      };
      final author = authorCtrl.text.trim();
      if (author.isNotEmpty) payload['author'] = author;
      final spot = spotCtrl.text.trim();
      if (spot.isNotEmpty) payload['location'] = spot;
      await CampusApiService.createBook(payload);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errMsg(e, fallback: 'Création impossible')),
          backgroundColor: dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCreateRoute() async {
    final nameCtrl = TextEditingController();
    final vehicleCtrl = TextEditingController();
    final driverCtrl = TextEditingController();
    final capacityCtrl = TextEditingController(text: '30');
    final feeCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouveau circuit'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nom *',
                  hintText: 'ex: Riviera → École',
                ),
              ),
              TextField(
                controller: vehicleCtrl,
                decoration: const InputDecoration(labelText: 'Véhicule'),
              ),
              TextField(
                controller: driverCtrl,
                decoration: const InputDecoration(labelText: 'Chauffeur'),
              ),
              TextField(
                controller: capacityCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Places'),
              ),
              TextField(
                controller: feeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tarif FCFA (optionnel)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le nom du circuit est obligatoire'),
          backgroundColor: dangerRed,
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final payload = <String, dynamic>{'name': name};
      final cap = int.tryParse(capacityCtrl.text.trim());
      if (cap != null) payload['capacity'] = cap;
      final fee = int.tryParse(feeCtrl.text.trim());
      if (fee != null) payload['feeXof'] = fee;
      final vehicle = vehicleCtrl.text.trim();
      if (vehicle.isNotEmpty) payload['vehicle'] = vehicle;
      final driver = driverCtrl.text.trim();
      if (driver.isNotEmpty) payload['driver'] = driver;
      await CampusApiService.createRoute(payload);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errMsg(e, fallback: 'Création impossible')),
          backgroundColor: dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showCreatePlan() async {
    final nameCtrl = TextEditingController();
    final feeCtrl = TextEditingController(text: '15000');
    final mealsCtrl = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle formule cantine'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Libellé *',
                  hintText: 'ex: Demi-pension',
                ),
              ),
              TextField(
                controller: feeCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Tarif FCFA / mois *',
                ),
              ),
              TextField(
                controller: mealsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Repas / semaine'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ajouter'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le libellé est obligatoire'),
          backgroundColor: dangerRed,
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      await CampusApiService.createPlan({
        'name': name,
        'feeXof': int.tryParse(feeCtrl.text.trim()) ?? 0,
        'mealsPerWeek': int.tryParse(mealsCtrl.text.trim()) ?? 5,
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_errMsg(e, fallback: 'Création impossible')),
          backgroundColor: dangerRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, dynamic>?> _pickStudent() async {
    List<dynamic> students = [];
    try {
      students = await StudentsApiService.getAll();
    } catch (e) {
      if (!mounted) return null;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errMsg(e)), backgroundColor: dangerRed),
      );
      return null;
    }
    if (!mounted) return null;
    return showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Élève'),
        children: [
          for (final raw in students)
            Builder(builder: (context) {
              final student = Map<String, dynamic>.from(raw as Map);
              return SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, student),
                child: Text('${student['lastName']} ${student['firstName']}'),
              );
            }),
        ],
      ),
    );
  }

  String _schoolYear() {
    final now = DateTime.now();
    final y = now.month >= 9 ? now.year : now.year - 1;
    return '$y-${y + 1}';
  }

  Future<void> _guard(Future<void> Function() work) async {
    try {
      await work();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errMsg(e)), backgroundColor: dangerRed),
      );
    }
  }

  Future<Map<String, String>?> _form(
    String title,
    List<List<String>> fields,
  ) async {
    final ctrls = [
      for (final field in fields)
        TextEditingController(text: field.length > 2 ? field[2] : ''),
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < fields.length; i++)
                TextField(
                  controller: ctrls[i],
                  keyboardType: fields[i][0] == 'title' ||
                          fields[i][0] == 'name' ||
                          fields[i][0] == 'author' ||
                          fields[i][0] == 'location' ||
                          fields[i][0] == 'vehicle' ||
                          fields[i][0] == 'driver' ||
                          fields[i][0] == 'dueAt'
                      ? TextInputType.text
                      : TextInputType.number,
                  decoration: InputDecoration(labelText: fields[i][1]),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (ok != true) return null;
    return {
      for (var i = 0; i < fields.length; i++) fields[i][0]: ctrls[i].text.trim(),
    };
  }

  Future<void> _bookAction(String action, Map<String, dynamic> book) async {
    final id = '${book['id']}';
    if (action == 'retire') {
      await _guard(() async {
        await CampusApiService.updateBook(id, {'isActive': false});
        await _load();
      });
      return;
    }
    if (action == 'edit') {
      final values = await _form('Modifier l’ouvrage', [
        ['title', 'Titre', '${book['title'] ?? ''}'],
        ['author', 'Auteur', '${book['author'] ?? ''}'],
        ['quantity', 'Exemplaires', '${book['quantity'] ?? 1}'],
        ['location', 'Rayon', '${book['location'] ?? ''}'],
      ]);
      if (values == null || (values['title'] ?? '').isEmpty) return;
      await _guard(() async {
        await CampusApiService.updateBook(id, {
          'title': values['title'],
          'author': values['author'],
          'quantity': int.tryParse(values['quantity'] ?? '') ?? 1,
          'location': values['location'],
        });
        await _load();
      });
      return;
    }
    final student = await _pickStudent();
    if (student == null) return;
    final due = await _form('Date de retour', [
      ['dueAt', 'AAAA-MM-JJ (optionnel)', ''],
    ]);
    if (due == null) return;
    await _guard(() async {
      final payload = <String, dynamic>{
        'itemId': id,
        'studentId': student['id'],
      };
      if ((due['dueAt'] ?? '').isNotEmpty) payload['dueAt'] = due['dueAt'];
      await CampusApiService.loan(payload);
      await _load();
    });
  }

  Future<void> _showMembers(String kind, String id) async {
    List<dynamic> rows = [];
    await _guard(() async {
      rows = kind == 'route'
          ? await CampusApiService.assignments(id)
          : await CampusApiService.subscriptions(id);
    });
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(kind == 'route' ? 'Élèves inscrits' : 'Abonnés'),
        content: SizedBox(
          width: double.maxFinite,
          child: rows.isEmpty
              ? const Text('Aucun élève')
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final raw in rows)
                      Builder(builder: (context) {
                        final row = Map<String, dynamic>.from(raw as Map);
                        final student = row['student'] is Map
                            ? Map<String, dynamic>.from(row['student'] as Map)
                            : null;
                        final label = student == null
                            ? 'Élève'
                            : '${student['lastName']} ${student['firstName']}';
                        return ListTile(
                          title: Text(label),
                          trailing: TextButton(
                            onPressed: () async {
                              Navigator.pop(ctx);
                              await _guard(() async {
                                if (kind == 'route') {
                                  await CampusApiService.unassign('${row['id']}');
                                } else {
                                  await CampusApiService.cancelSubscription(
                                    '${row['id']}',
                                  );
                                }
                                await _load();
                              });
                            },
                            child: Text(kind == 'route' ? 'Retirer' : 'Résilier'),
                          ),
                        );
                      }),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
  }

  Future<void> _routeAction(String action, Map<String, dynamic> route) async {
    final id = '${route['id']}';
    if (action == 'members') {
      await _showMembers('route', id);
      return;
    }
    if (action == 'retire') {
      await _guard(() async {
        await CampusApiService.updateRoute(id, {'isActive': false});
        await _load();
      });
      return;
    }
    if (action == 'edit') {
      final values = await _form('Modifier le circuit', [
        ['name', 'Nom', '${route['name'] ?? ''}'],
        ['vehicle', 'Véhicule', '${route['vehicle'] ?? ''}'],
        ['driver', 'Chauffeur', '${route['driver'] ?? ''}'],
        ['capacity', 'Places', '${route['capacity'] ?? 30}'],
        ['feeXof', 'Tarif FCFA', '${route['feeXof'] ?? 0}'],
      ]);
      if (values == null || (values['name'] ?? '').isEmpty) return;
      await _guard(() async {
        await CampusApiService.updateRoute(id, {
          'name': values['name'],
          'vehicle': values['vehicle'],
          'driver': values['driver'],
          'capacity': int.tryParse(values['capacity'] ?? '') ?? 30,
          'feeXof': int.tryParse(values['feeXof'] ?? '') ?? 0,
        });
        await _load();
      });
      return;
    }
    final student = await _pickStudent();
    if (student == null) return;
    await _guard(() async {
      await CampusApiService.assign({
        'routeId': id,
        'studentId': student['id'],
        'year': _schoolYear(),
      });
      await _load();
    });
  }

  Future<void> _planAction(String action, Map<String, dynamic> plan) async {
    final id = '${plan['id']}';
    if (action == 'members') {
      await _showMembers('plan', id);
      return;
    }
    if (action == 'retire') {
      await _guard(() async {
        await CampusApiService.updatePlan(id, {'isActive': false});
        await _load();
      });
      return;
    }
    if (action == 'edit') {
      final values = await _form('Modifier la formule', [
        ['name', 'Libellé', '${plan['name'] ?? ''}'],
        ['feeXof', 'Tarif FCFA', '${plan['feeXof'] ?? 0}'],
        ['mealsPerWeek', 'Repas / semaine', '${plan['mealsPerWeek'] ?? 5}'],
      ]);
      if (values == null || (values['name'] ?? '').isEmpty) return;
      await _guard(() async {
        await CampusApiService.updatePlan(id, {
          'name': values['name'],
          'feeXof': int.tryParse(values['feeXof'] ?? '') ?? 0,
          'mealsPerWeek': int.tryParse(values['mealsPerWeek'] ?? '') ?? 5,
        });
        await _load();
      });
      return;
    }
    final student = await _pickStudent();
    if (student == null) return;
    await _guard(() async {
      await CampusApiService.subscribe({
        'planId': id,
        'studentId': student['id'],
        'year': _schoolYear(),
      });
      await _load();
    });
  }

  Future<void> _returnLoan(String id) async {
    await _guard(() async {
      await CampusApiService.returnLoan(id);
      await _load();
    });
  }

  Widget _errorBanner(String msg) {
    return Card(
      color: dangerLight,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Text(msg, style: const TextStyle(color: dangerRed)),
      ),
    );
  }

  Widget _overviewChips() {
    final o = _overview;
    final chips = [
      ('Ouvrages', o?['books']),
      ('Prêts ouverts', o?['openLoans']),
      ('Circuits', o?['routes']),
      ('Formules', o?['plans']),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips.map((c) {
        return Chip(
          avatar: CircleAvatar(
            backgroundColor: primaryBlue.withValues(alpha: 0.12),
            child: const Icon(Icons.circle, size: 8, color: primaryBlue),
          ),
          label: Text(
            '${c.$1} · ${c.$2 ?? '—'}',
            style: const TextStyle(fontSize: 12),
          ),
          backgroundColor: surfaceWhite,
          side: const BorderSide(color: border),
        );
      }).toList(),
    );
  }

  Widget _empty(String msg) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(msg, style: const TextStyle(color: textGrey)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final canWrite =
        auth.isOwner || auth.isDirector || auth.isSecretary;
    final canWriteCanteen = canWrite || auth.isAccountant;
    final canOperate = canWrite ||
        auth.isCensor ||
        auth.isSurveillant ||
        auth.isEducator;
    final canOperateCanteen = canOperate || auth.isAccountant;

    VoidCallback? fabAction;
    if (!_loading && !_busy) {
      switch (_tabs.index) {
        case 0:
          if (canWrite) fabAction = _showCreateBook;
          break;
        case 1:
          if (canWrite) fabAction = _showCreateRoute;
          break;
        case 2:
          if (canWriteCanteen) fabAction = _showCreatePlan;
          break;
      }
    }

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        title: const Text('Campus'),
        backgroundColor: primaryBlue,
        foregroundColor: Colors.white,
        bottom: TabBar(
          controller: _tabs,
          indicatorColor: Colors.white,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white60,
          tabs: const [
            Tab(text: 'Bibliothèque'),
            Tab(text: 'Transport'),
            Tab(text: 'Cantine'),
          ],
        ),
      ),
      floatingActionButton: fabAction == null
          ? null
          : FloatingActionButton(
              backgroundColor: primaryBlue,
              foregroundColor: Colors.white,
              onPressed: fabAction,
              child: const Icon(Icons.add),
            ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: NestedScrollView(
                headerSliverBuilder: (context, _) => [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_error != null) ...[
                            _errorBanner(_error!),
                            const SizedBox(height: 12),
                          ],
                          if (_overview != null) ...[
                            _overviewChips(),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
                body: TabBarView(
                  controller: _tabs,
                  children: [
                    _booksList(canWrite, canOperate),
                    _routesList(canWrite, canOperate),
                    _plansList(canWriteCanteen, canOperateCanteen),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _booksList(bool canWrite, bool canOperate) {
    if (_books.isEmpty && _loans.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _empty('Aucun ouvrage'),
          if (canWrite)
            Center(
              child: TextButton.icon(
                onPressed: _busy ? null : _showCreateBook,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un ouvrage'),
              ),
            ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final raw in _books)
          Builder(builder: (context) {
            final b = Map<String, dynamic>.from(raw as Map);
            final author = b['author']?.toString();
            final spot = b['location']?.toString();
            return Card(
              child: ListTile(
                leading: const Icon(Icons.menu_book_outlined, color: primaryBlue),
                title: Text(
                  b['title']?.toString() ?? '—',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    if (author != null && author.isNotEmpty) author,
                    'Dispo ${b['available'] ?? '—'}/${b['quantity'] ?? '—'}',
                    if (spot != null && spot.isNotEmpty) spot,
                  ].join(' · '),
                ),
                trailing: (canOperate || canWrite)
                    ? PopupMenuButton<String>(
                        onSelected: (action) => _bookAction(action, b),
                        itemBuilder: (_) => [
                          if (canOperate)
                            const PopupMenuItem(
                                value: 'loan', child: Text('Prêter')),
                          if (canWrite) ...const [
                            PopupMenuItem(
                                value: 'edit', child: Text('Modifier')),
                            PopupMenuItem(
                                value: 'retire', child: Text('Retirer')),
                          ],
                        ],
                      )
                    : null,
              ),
            );
          }),
        if (_loans.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 12, 4, 8),
            child: Text(
              'Prêts ouverts',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          for (final raw in _loans)
            Builder(builder: (context) {
              final loan = Map<String, dynamic>.from(raw as Map);
              final item = loan['item'] is Map
                  ? Map<String, dynamic>.from(loan['item'] as Map)
                  : null;
              final student = loan['student'] is Map
                  ? Map<String, dynamic>.from(loan['student'] as Map)
                  : null;
              final due = loan['dueAt']?.toString();
              final late = due != null &&
                  DateTime.tryParse(due)?.isBefore(DateTime.now()) == true;
              return Card(
                child: ListTile(
                  title: Text(item?['title']?.toString() ?? 'Ouvrage'),
                  subtitle: Text(
                    [
                      if (student != null)
                        '${student['lastName']} ${student['firstName']}',
                      if (late) 'en retard',
                    ].join(' · '),
                  ),
                  trailing: canOperate
                      ? TextButton(
                          onPressed: () => _returnLoan('${loan['id']}'),
                          child: const Text('Retour'),
                        )
                      : null,
                ),
              );
            }),
        ],
      ],
    );
  }

  Widget _routesList(bool canWrite, bool canOperate) {
    if (_routes.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _empty('Aucun circuit'),
          if (canWrite)
            Center(
              child: TextButton.icon(
                onPressed: _busy ? null : _showCreateRoute,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un circuit'),
              ),
            ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _routes.length,
      itemBuilder: (_, i) {
        final r = Map<String, dynamic>.from(_routes[i] as Map);
        final count = r['_count'] is Map
            ? (r['_count'] as Map)['assignments']
            : null;
        return Card(
          child: ListTile(
            leading: const Icon(Icons.directions_bus_outlined,
                color: primaryBlue),
            title: Text(
              r['name']?.toString() ?? '—',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              [
                if (count != null) '$count élève(s)',
                if (r['capacity'] != null) 'Cap. ${r['capacity']}',
                _fmtXof(r['feeXof'] ?? 0),
              ].join(' · '),
            ),
            trailing: (canOperate || canWrite)
                ? PopupMenuButton<String>(
                    onSelected: (action) => _routeAction(action, r),
                    itemBuilder: (_) => [
                      if (canOperate) ...const [
                        PopupMenuItem(
                            value: 'assign', child: Text('Inscrire un élève')),
                        PopupMenuItem(
                            value: 'members', child: Text('Retirer un élève')),
                      ],
                      if (canWrite) ...const [
                        PopupMenuItem(value: 'edit', child: Text('Modifier')),
                        PopupMenuItem(value: 'retire', child: Text('Retirer')),
                      ],
                    ],
                  )
                : null,
          ),
        );
      },
    );
  }

  Widget _plansList(bool canWrite, bool canOperate) {
    if (_plans.isEmpty) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _empty('Aucune formule'),
          if (canWrite)
            Center(
              child: TextButton.icon(
                onPressed: _busy ? null : _showCreatePlan,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter une formule'),
              ),
            ),
        ],
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _plans.length,
      itemBuilder: (_, i) {
        final p = Map<String, dynamic>.from(_plans[i] as Map);
        return Card(
          child: ListTile(
            leading:
                const Icon(Icons.restaurant_outlined, color: primaryBlue),
            title: Text(
              p['name']?.toString() ?? '—',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              [
                _fmtXof(p['feeXof'] ?? 0),
                if (p['mealsPerWeek'] != null)
                  '${p['mealsPerWeek']} repas/sem',
              ].join(' · '),
            ),
            trailing: (canOperate || canWrite)
                ? PopupMenuButton<String>(
                    onSelected: (action) => _planAction(action, p),
                    itemBuilder: (_) => [
                      if (canOperate) ...const [
                        PopupMenuItem(
                            value: 'subscribe',
                            child: Text('Abonner un élève')),
                        PopupMenuItem(value: 'members', child: Text('Résilier')),
                      ],
                      if (canWrite) ...const [
                        PopupMenuItem(value: 'edit', child: Text('Modifier')),
                        PopupMenuItem(value: 'retire', child: Text('Retirer')),
                      ],
                    ],
                  )
                : null,
          ),
        );
      },
    );
  }
}
