import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/security/user_role.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/finance_api_service.dart';
import '../../../core/services/students_api_service.dart';
import '../../../core/utils/school_year.dart';
import '../../finance/ui/cash_session_screen.dart';
import '../../finance/ui/finance_dashboard_screen.dart';
import '../../finance/ui/finance_ops_hub_screen.dart';
import '../../finance/ui/payment_history_screen.dart';
import '../../finance/ui/payment_screen.dart';
import '../../finance/ui/unpaid_students_screen.dart';
import '../../settings/ui/settings_screen.dart';
import '../../../shared/widgets/workspace_hero.dart';
import '../../absence/ui/absence_auth_screen.dart';
import '../../staff/ui/campus_qr_scan_screen.dart';
import '../../staff/ui/presence_alerts_screen.dart';
import '../../staff/ui/staff_presence_today_screen.dart';
import '../../campus/ui/campus_hub_screen.dart';
import '../../logistics/ui/logistics_hub_screen.dart';
import '../../sms/ui/sms_credits_screen.dart';
import '../../messaging/ui/messaging_screen.dart';

class AccountantDashboard extends ConsumerStatefulWidget {
  const AccountantDashboard({super.key});
  @override
  ConsumerState<AccountantDashboard> createState() =>
      _AccountantDashboardState();
}

class _AccountantDashboardState extends ConsumerState<AccountantDashboard> {
  int _unpaidCount = 0;
  int _operationsToday = 0;
  double _totalDu = 0, _totalPaye = 0, _todayEncaisse = 0;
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
      final year = currentSchoolYear();
      final finance = await FinanceApiService.getStats(year: year);
      Map<String, dynamic> students = {};
      var studentsOk = false;
      try {
        students = await StudentsApiService.getStats();
        studentsOk = true;
      } catch (_) {
        studentsOk = false;
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _unpaidCount =
            studentsOk ? (students['unpaidCount'] as num?)?.toInt() ?? 0 : -1;
        _totalDu = (finance['totalAttenduXof'] as num?)?.toDouble() ??
            (finance['totalDu'] as num?)?.toDouble() ??
            0;
        _totalPaye = (finance['totalRecouvertXof'] as num?)?.toDouble() ??
            (finance['totalPaye'] as num?)?.toDouble() ??
            0;
        _todayEncaisse =
            (finance['encaissementsAujourdhuiXof'] as num?)?.toDouble() ?? 0;
        _operationsToday =
            (finance['operationsAujourdhui'] as num?)?.toInt() ?? 0;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error =
              'Impossible de charger les statistiques. Vérifiez votre connexion.';
        });
      }
    }
  }

  String _fmt(double n) {
    final val = n.toInt();
    return '${val.toString().replaceAllMapped(RegExp(r"(\d{1,3})(?=(\d{3})+(?!\d))"), (m) => "${m[1]} ")} FCFA';
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final isCashier = auth.role == UserRole.cashier;
    final solde = (_totalDu > 0 ? _totalDu : 0) - _totalPaye;
    final taux = _totalDu > 0 ? (_totalPaye / _totalDu * 100).round() : 0;
    final accent = isCashier ? const Color(0xFF059669) : successGreen;

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFF),
      appBar: AppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(isCashier ? 'Caisse' : 'Finance',
              style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white)),
          if (auth.tenantName != null)
            Text(auth.tenantName!,
                style: const TextStyle(fontSize: 11, color: Colors.white70)),
        ]),
        backgroundColor: accent,
        foregroundColor: Colors.white,
        actions: [
          if (_loading)
            const Padding(
                padding: EdgeInsets.all(14),
                child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))),
          IconButton(
              icon: const Icon(Icons.refresh_outlined, size: 20),
              onPressed: _loadStats),
          IconButton(
              icon: const Icon(Icons.settings_outlined, size: 20),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()))),
          IconButton(
              icon: const Icon(Icons.logout, size: 20),
              onPressed: () => ref.read(authProvider.notifier).logout()),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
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
                child: Row(
                  children: [
                    Icon(Icons.error_outline,
                        color: Colors.red.shade700, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(_error!,
                          style: TextStyle(
                              color: Colors.red.shade800, fontSize: 13)),
                    ),
                    TextButton(
                        onPressed: _loadStats, child: const Text('Réessayer')),
                  ],
                ),
              ),
            WorkspaceHero(
              eyebrow: isCashier ? 'Caissier' : 'Comptable',
              title: isCashier ? 'Poste de caisse' : 'Pilotage financier',
              subtitle: isCashier
                  ? 'Encaissements du jour et session de caisse'
                  : 'Recouvrement, trésorerie et contrôle',
              color: accent,
              loading: _loading,
              metrics: isCashier
                  ? [
                      WorkspaceHeroMetric(
                          label: 'Encaissé aujourd\'hui',
                          value: _fmt(_todayEncaisse)),
                      WorkspaceHeroMetric(
                          label: 'Opérations',
                          value: _operationsToday.toString()),
                      WorkspaceHeroMetric(
                          label: 'Impayés',
                          value: _unpaidCount < 0
                              ? '—'
                              : _unpaidCount.toString()),
                    ]
                  : [
                      WorkspaceHeroMetric(label: 'Taux', value: '$taux%'),
                      WorkspaceHeroMetric(
                          label: 'Encaissé', value: _fmt(_totalPaye)),
                      WorkspaceHeroMetric(
                          label: 'Reste',
                          value: _fmt(solde < 0 ? 0 : solde)),
                      WorkspaceHeroMetric(
                          label: 'Impayés',
                          value: _unpaidCount < 0
                              ? '—'
                              : _unpaidCount.toString()),
                    ],
            ),
            const SizedBox(height: 20),
            Text(isCashier ? 'Poste de caisse' : 'Opérations',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: textGrey)),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.add_card_outlined,
                title: 'Encaisser un paiement',
                subtitle: 'Espèces, Mobile Money ou chèque',
                color: successGreen,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PaymentScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.point_of_sale_outlined,
                title: 'Session de caisse',
                subtitle: 'Ouverture, clôture, versement banque',
                color: const Color(0xFFD97706),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const CashSessionScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.receipt_long_outlined,
                title: 'Historique des paiements',
                subtitle: 'Journal des encaissements',
                color: primaryBlue,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PaymentHistoryScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.event_busy_outlined,
                title: 'Autorisation d’absence',
                subtitle: 'Courte ≤3 j · Congé RH ≤90 j',
                color: const Color(0xFFBE123C),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const AbsenceAuthScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.badge_outlined,
                title: 'Pointage entrée',
                subtitle: 'QR campus · entrée / sortie',
                color: const Color(0xFF0F766E),
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const CampusQrScanScreen()))),
            const SizedBox(height: 10),
            if (!isCashier) ...[
            _ActionTile(
                icon: Icons.groups_outlined,
                title: 'Présence personnel',
                subtitle: 'Liste des pointages du jour',
                color: primaryBlue,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const StaffPresenceTodayScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.warning_amber_outlined,
                title: 'Alertes jour J',
                subtitle: 'Cours non pointés · non assurés',
                color: Colors.orange.shade800,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const PresenceAlertsScreen()))),
            const SizedBox(height: 10),
            ],
            _ActionTile(
                icon: Icons.chat_outlined,
                title: 'Messagerie',
                subtitle: 'Communication interne',
                color: primaryBlue,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const MessagingScreen()))),
            const SizedBox(height: 10),
            _ActionTile(
                icon: Icons.warning_amber_outlined,
                title: 'Liste des impayés',
                subtitle: _unpaidCount < 0
                    ? 'Chargement indisponible'
                    : '$_unpaidCount élève(s) non à jour',
                color: dangerRed,
                onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const UnpaidStudentsScreen()))),
            if (!isCashier) ...[
              const SizedBox(height: 22),
              const Text('PILOTAGE & CONTRÔLE',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                      color: textGrey)),
              const SizedBox(height: 10),
              _ActionTile(
                  icon: Icons.account_balance_wallet_outlined,
                  title: 'Espace finance',
                  subtitle: 'Frais, synthèse, Mobile Money',
                  color: const Color(0xFF0D9488),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const FinanceDashboardScreen()))),
              const SizedBox(height: 10),
              _ActionTile(
                  icon: Icons.analytics_outlined,
                  title: 'Modules de trésorerie',
                  subtitle: 'Dépenses, fournisseurs, paie, budget, banque',
                  color: const Color(0xFF4F46E5),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const FinanceOpsHubScreen()))),
              const SizedBox(height: 10),
              _ActionTile(
                  icon: Icons.sms_outlined,
                  title: 'SMS & crédits',
                  subtitle: 'Solde, forfaits et historique',
                  color: primaryBlue,
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const SmsCreditsScreen()))),
              const SizedBox(height: 10),
              _ActionTile(
                  icon: Icons.apartment_outlined,
                  title: 'Campus',
                  subtitle: 'Cantine, transport et bibliothèque',
                  color: const Color(0xFF0D9488),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const CampusHubScreen()))),
              const SizedBox(height: 10),
              _ActionTile(
                  icon: Icons.warehouse_outlined,
                  title: 'Logistique',
                  subtitle: 'Achats, stocks, flotte et cantine',
                  color: const Color(0xFF92400E),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => const LogisticsHubScreen()))),
            ],
            if (isCashier) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Text(
                  'Profil caissier : encaissements et dossiers élèves uniquement. '
                  'Configuration des frais et pilotage financier réservés au comptable.',
                  style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color color;
  final VoidCallback onTap;
  const _ActionTile(
      {required this.icon,
      required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.2))),
        child: Row(children: [
          Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10)),
              child: Icon(icon, color: color, size: 22)),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14)),
                Text(subtitle,
                    style: const TextStyle(color: textGrey, fontSize: 12)),
              ])),
          Icon(Icons.chevron_right, color: color.withValues(alpha: 0.5)),
        ]),
      ),
    );
  }
}
