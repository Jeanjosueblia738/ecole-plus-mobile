import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/services/billing_api_service.dart';
import '../../../core/utils/dio_error_message.dart';

class SubscriptionScreen extends StatefulWidget {
  const SubscriptionScreen({super.key});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic> _sub = {};
  final _phone = TextEditingController();
  String _plan = 'PRO';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _sub = await BillingApiService.mySubscription();
    } catch (e) {
      _error = e is DioException ? dioErrorMessage(e, fallback: 'Abonnement indisponible') : '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenant = _sub['tenant'] is Map ? Map<String, dynamic>.from(_sub['tenant'] as Map) : <String, dynamic>{};
    final plan = '${tenant['plan'] ?? '—'}';
    final days = _sub['subDaysLeft'] ?? _sub['trialDaysLeft'];
    return Scaffold(
      appBar: AppBar(title: const Text('Abonnement')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
                Text('Forfait actuel : $plan', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(days == null ? 'Durée non communiquée' : 'Jours restants : $days'),
                const SizedBox(height: 24),
                const Text('Payer un forfait', style: TextStyle(fontWeight: FontWeight.w600)),
                DropdownButton<String>(
                  value: _plan,
                  items: const [
                    DropdownMenuItem(value: 'STARTER', child: Text('Starter — 15 000 F')),
                    DropdownMenuItem(value: 'PRO', child: Text('Pro — 50 000 F')),
                    DropdownMenuItem(value: 'GROUP', child: Text('Groupe — 125 000 F')),
                  ],
                  onChanged: (v) => setState(() => _plan = v ?? 'PRO'),
                ),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Téléphone Wave / Orange'),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    try {
                      await BillingApiService.paySubscription(plan: _plan, phone: _phone.text.trim());
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Paiement lancé')));
                    } catch (e) {
                      final msg = e is DioException ? dioErrorMessage(e, fallback: 'Paiement refusé') : '$e';
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  child: const Text('Payer'),
                ),
              ],
            ),
    );
  }
}
