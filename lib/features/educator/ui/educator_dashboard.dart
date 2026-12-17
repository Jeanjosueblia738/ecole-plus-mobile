import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/student_provider.dart';
import '../../../core/services/attendance_api_service.dart';
import '../../../core/services/students_api_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/workspace_hero.dart';
import '../../absence/ui/absence_auth_screen.dart';
import '../../discipline/ui/discipline_screen.dart';
import '../../logistics/ui/logistics_hub_screen.dart';
import '../../messaging/ui/messaging_screen.dart';
import '../../settings/ui/settings_screen.dart';
import '../../student/ui/student_list_screen.dart';
import '../../teacher/ui/attendance_input_screen.dart';

/// Accueil éducateur : accompagnement des élèves, distinct du surveillant.
class EducatorDashboard extends ConsumerStatefulWidget {
  const EducatorDashboard({super.key});

  @override
  ConsumerState<EducatorDashboard> createState() => _EducatorDashboardState();
}

class _EducatorDashboardState extends ConsumerState<EducatorDashboard> {
  static const _color = Color(0xFFDB2777);
  int _totalStudents = 0;
  int _totalAbsences = 0;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var partialFailure = false;
      final results = await Future.wait([
        StudentsApiService.getStats().catchError((_) async {
          partialFailure = true;
          return <String, dynamic>{};
        }),
        AttendanceApiService.getStats().catchError((_) async {
          partialFailure = true;
          return <String, dynamic>{};
        }),
      ]);
      if (!mounted) return;
      setState(() {
        _totalStudents = (results[0]['total'] as num?)?.toInt() ?? 0;
        _totalAbsences = (results[1]['totalAbsences'] as num?)?.toInt() ?? 0;
        _loading = false;
        if (partialFailure) {
          _error = 'Impossible de charger toutes les statistiques. Tirez pour actualiser.';
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible de charger les statistiques. Vérifiez votre connexion.';
        });
      }
    }
  }

  Future<void> _openAppel() async {
    final classes = ref.read(classNamesProvider).where((c) => c != 'Toutes').toList();
    String className = '';
    if (classes.isNotEmpty) {
      final selected = await showDialog<String>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: const Text('Choisir une classe'),
          children: classes
              .map((c) => SimpleDialogOption(
                    onPressed: () => Navigator.pop(ctx, c),
                    child: Text(c),
                  ))
              .toList(),
        ),
      );
      if (selected == null) return;
      className = selected;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AttendanceInputScreen(
          className: className,
          subject: 'Appel',
          duration: '55',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFF),
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Éducateur',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
          if (auth.tenantName != null)
            Text(auth.tenantName!, style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
        backgroundColor: _color,
        foregroundColor: Colors.white,
        actions: [
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(14),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
              ),
            ),
          IconButton(icon: const Icon(Icons.refresh_outlined, size: 20), onPressed: _loadStats),
          IconButton(
            icon: const Icon(Icons.settings_outlined, size: 20),
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.logout, size: 20),
            onPressed: () => ref.read(authProvider.notifier).logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(_error!, style: TextStyle(color: Colors.red.shade800, fontSize: 13)),
              ),
            WorkspaceHero(
              eyebrow: 'Accompagnement',
              title: 'Suivi des élèves',
              subtitle: 'Appel, discipline, absences et demandes de matériel',
              color: _color,
              loading: _loading,
              metrics: [
                WorkspaceHeroMetric(label: 'Élèves', value: _totalStudents.toString()),
                WorkspaceHeroMetric(label: 'Absences', value: _totalAbsences.toString()),
              ],
            ),
            const SizedBox(height: 20),
            const WorkspaceSectionTitle('Actions principales'),
            _Tile(
              icon: Icons.how_to_reg_outlined,
              title: 'Faire l\'appel',
              subtitle: 'Présences de la classe suivie',
              color: _color,
              onTap: _openAppel,
            ),
            _Tile(
              icon: Icons.gavel_outlined,
              title: 'Discipline',
              subtitle: 'Sanctions et suivi comportemental',
              color: const Color(0xFFBE123C),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DisciplineScreen())),
            ),
            _Tile(
              icon: Icons.event_busy_outlined,
              title: 'Autorisations d\'absence',
              subtitle: 'Valider les demandes des élèves',
              color: warningYellow,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AbsenceAuthScreen())),
            ),
            _Tile(
              icon: Icons.warehouse_outlined,
              title: 'Logistique',
              subtitle: 'Demandes de matériel et tickets de maintenance',
              color: const Color(0xFF92400E),
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LogisticsHubScreen())),
            ),
            _Tile(
              icon: Icons.people_alt_outlined,
              title: 'Liste des élèves',
              subtitle: 'Consulter les dossiers',
              color: primaryBlue,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StudentListScreen())),
            ),
            _Tile(
              icon: Icons.chat_outlined,
              title: 'Messagerie',
              subtitle: 'Échanges avec l\'équipe et les familles',
              color: primaryBlue,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MessagingScreen())),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _Tile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2)),
          ),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                Text(subtitle, style: const TextStyle(color: textGrey, fontSize: 12)),
              ]),
            ),
            Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5)),
          ]),
        ),
      ),
    );
  }
}
