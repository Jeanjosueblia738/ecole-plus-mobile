import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../../../core/services/billing_api_service.dart';
import '../../../core/utils/dio_error_message.dart';

class MerchantsScreen extends StatefulWidget {
  const MerchantsScreen({super.key});

  @override
  State<MerchantsScreen> createState() => _MerchantsScreenState();
}

class _MerchantsScreenState extends State<MerchantsScreen> {
  bool _loading = true;
  String? _error;
  List<dynamic> _rows = [];
  String _provider = 'WAVE';
  final _phone = TextEditingController();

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
      _rows = await BillingApiService.merchants();
    } catch (e) {
      _error = e is DioException ? dioErrorMessage(e, fallback: 'Comptes indisponibles') : '$e';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Comptes Mobile Money')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_error != null) Text(_error!, style: const TextStyle(color: Colors.red)),
                ..._rows.map((raw) {
                  final row = Map<String, dynamic>.from(raw as Map);
                  return ListTile(
                    title: Text('${row['provider'] ?? ''}'),
                    subtitle: Text('${row['merchantPhone'] ?? ''} · ${row['isEnabled'] == true ? 'actif' : 'inactif'}'),
                  );
                }),
                const Divider(),
                DropdownButton<String>(
                  value: _provider,
                  items: const [
                    DropdownMenuItem(value: 'WAVE', child: Text('Wave')),
                    DropdownMenuItem(value: 'ORANGE', child: Text('Orange Money')),
                    DropdownMenuItem(value: 'MTN', child: Text('MTN')),
                    DropdownMenuItem(value: 'MOOV', child: Text('Moov')),
                  ],
                  onChanged: (v) => setState(() => _provider = v ?? 'WAVE'),
                ),
                TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Téléphone marchand')),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    try {
                      await BillingApiService.saveMerchant(
                        provider: _provider,
                        merchantPhone: _phone.text.trim(),
                        isEnabled: true,
                      );
                      await _load();
                    } catch (e) {
                      final msg = e is DioException ? dioErrorMessage(e, fallback: 'Enregistrement refusé') : '$e';
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
                    }
                  },
                  child: const Text('Enregistrer'),
                ),
              ],
            ),
    );
  }
}
