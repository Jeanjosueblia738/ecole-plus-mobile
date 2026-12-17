import '../network/api_client.dart';

class BillingApiService {
  static Future<Map<String, dynamic>> mySubscription() async {
    final response = await ApiClient.instance.get('/subscription/my');
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> plans() async {
    final response = await ApiClient.instance.get('/subscription/plans');
    final data = response.data;
    if (data is List) return data;
    if (data is Map && data['plans'] is List) return data['plans'] as List;
    return [];
  }

  static Future<Map<String, dynamic>> paySubscription({
    required String plan,
    required String phone,
    String provider = 'WAVE',
  }) async {
    final response = await ApiClient.instance.post('/subscription/pay', data: {
      'plan': plan,
      'paymentMethod': provider,
      'phoneNumber': phone,
      'provider': provider,
      'billingPeriod': 'MONTH',
    });
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> merchants() async {
    final response = await ApiClient.instance.get('/finance/merchants');
    final data = response.data;
    if (data is List) return data;
    return [];
  }

  static Future<void> saveMerchant({
    required String provider,
    required String merchantPhone,
    required bool isEnabled,
  }) async {
    await ApiClient.instance.put('/finance/merchants', data: {
      'provider': provider,
      'merchantPhone': merchantPhone,
      'isEnabled': isEnabled,
    });
  }
}
