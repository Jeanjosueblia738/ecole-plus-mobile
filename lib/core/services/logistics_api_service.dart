import '../network/api_client.dart';

class LogisticsApiService {
  static Future<Map<String, dynamic>> overview() async {
    final response = await ApiClient.instance.get('/logistics/overview');
    return Map<String, dynamic>.from(response.data as Map);
  }

  static Future<List<dynamic>> _list(String path) async {
    final response = await ApiClient.instance.get(path);
    final data = response.data;
    if (data is List) return data;
    return [];
  }

  static Future<List<dynamic>> purchases() => _list('/logistics/purchases');
  static Future<List<dynamic>> stock() => _list('/logistics/stock');
  static Future<List<dynamic>> requests() => _list('/logistics/requests');
  static Future<List<dynamic>> assets() => _list('/logistics/assets');
  static Future<List<dynamic>> maintenance() => _list('/logistics/maintenance');
  static Future<List<dynamic>> fleet() => _list('/logistics/fleet');
  static Future<List<dynamic>> canteen() => _list('/logistics/canteen');

  static Future<List<dynamic>> suppliers() => _list('/logistics/suppliers');

  static Future<void> createPurchase({
    required List<Map<String, dynamic>> lines,
    String? supplierId,
    String? note,
  }) async {
    await ApiClient.instance.post('/logistics/purchases', data: {
      'lines': lines,
      if (supplierId != null && supplierId.isNotEmpty) 'supplierId': supplierId,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  static Future<void> setPurchase(String id, String status) async {
    await ApiClient.instance.patch('/logistics/purchases/$id', data: {'status': status});
  }

  static Future<void> createStock(String name, int minQty) async {
    await ApiClient.instance.post('/logistics/stock', data: {'name': name, 'minQty': minQty});
  }

  static Future<void> moveStock(String id, String type, int qty) async {
    await ApiClient.instance.post('/logistics/stock/$id/move', data: {'type': type, 'qty': qty});
  }

  static Future<void> createRequest(String title) async {
    await ApiClient.instance.post('/logistics/requests', data: {'title': title});
  }

  static Future<void> setRequest(String id, String status) async {
    await ApiClient.instance.patch('/logistics/requests/$id', data: {'status': status});
  }

  static Future<void> createAsset(String name) async {
    await ApiClient.instance.post('/logistics/assets', data: {'name': name});
  }

  static Future<void> createTicket(String title) async {
    await ApiClient.instance.post('/logistics/maintenance', data: {'title': title});
  }

  static Future<void> closeTicket(String id) async {
    await ApiClient.instance.patch('/logistics/maintenance/$id/close', data: {});
  }

  static Future<void> createFleet(String note, int amount) async {
    await ApiClient.instance.post('/logistics/fleet', data: {
      'kind': 'FUEL',
      'note': note,
      'amountXof': amount,
    });
  }

  static Future<void> createIngredient(String name, [int minQty = 0]) async {
    await ApiClient.instance.post('/logistics/canteen', data: {'name': name, 'minQty': minQty});
  }

  static Future<void> useIngredient(String id, {int qty = 1}) async {
    await ApiClient.instance.post('/logistics/canteen/$id/use', data: {'qty': qty});
  }
}
