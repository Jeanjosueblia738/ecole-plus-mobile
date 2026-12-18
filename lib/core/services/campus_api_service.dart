import '../network/api_client.dart';

class CampusApiService {
  static Future<Map<String, dynamic>> overview() async {
    final response = await ApiClient.instance.get('/campus/overview');
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> listBooks() async {
    final response = await ApiClient.instance.get('/campus/library');
    final data = response.data;
    if (data is List) return data;
    return [];
  }

  static Future<Map<String, dynamic>> createBook(Map<String, dynamic> data) async {
    final response =
        await ApiClient.instance.post('/campus/library', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> listRoutes() async {
    final response = await ApiClient.instance.get('/campus/transport');
    final data = response.data;
    if (data is List) return data;
    return [];
  }

  static Future<Map<String, dynamic>> createRoute(Map<String, dynamic> data) async {
    final response =
        await ApiClient.instance.post('/campus/transport', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> listPlans() async {
    final response = await ApiClient.instance.get('/campus/canteen');
    final data = response.data;
    if (data is List) return data;
    return [];
  }

  static Future<Map<String, dynamic>> createPlan(Map<String, dynamic> data) async {
    final response =
        await ApiClient.instance.post('/campus/canteen', data: data);
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<void> updateBook(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/campus/library/$id', data: data);
  }

  static Future<void> loan(Map<String, dynamic> data) async {
    await ApiClient.instance.post('/campus/library/loans', data: data);
  }

  static Future<List<dynamic>> loans() async {
    final response = await ApiClient.instance.get('/campus/library/loans');
    final data = response.data;
    return data is List ? data : [];
  }

  static Future<void> returnLoan(String id) async {
    await ApiClient.instance.patch('/campus/library/loans/$id/return');
  }

  static Future<void> updateRoute(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/campus/transport/$id', data: data);
  }

  static Future<List<dynamic>> assignments(String id) async {
    final response = await ApiClient.instance.get('/campus/transport/$id/assignments');
    final data = response.data;
    return data is List ? data : [];
  }

  static Future<void> assign(Map<String, dynamic> data) async {
    await ApiClient.instance.post('/campus/transport/assign', data: data);
  }

  static Future<void> unassign(String id) async {
    await ApiClient.instance.delete('/campus/transport/assignments/$id');
  }

  static Future<void> updatePlan(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/campus/canteen/$id', data: data);
  }

  static Future<List<dynamic>> subscriptions(String id) async {
    final response = await ApiClient.instance.get('/campus/canteen/$id/subscriptions');
    final data = response.data;
    return data is List ? data : [];
  }

  static Future<void> subscribe(Map<String, dynamic> data) async {
    await ApiClient.instance.post('/campus/canteen/subscribe', data: data);
  }

  static Future<void> cancelSubscription(String id) async {
    await ApiClient.instance.patch('/campus/canteen/subscriptions/$id/cancel');
  }
}
