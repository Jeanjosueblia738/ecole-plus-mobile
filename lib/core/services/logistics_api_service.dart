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

  static Future<void> createStock(String name, int minQty, {String? unit}) async {
    await ApiClient.instance.post('/logistics/stock', data: {
      'name': name,
      'minQty': minQty,
      if (unit != null && unit.isNotEmpty) 'unit': unit,
    });
  }

  static Future<void> updateStock(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/logistics/stock/$id', data: data);
  }

  static Future<void> moveStock(String id, String type, int qty) async {
    await ApiClient.instance.post('/logistics/stock/$id/move', data: {'type': type, 'qty': qty});
  }

  static Future<void> createRequest(String title, {String? note}) async {
    await ApiClient.instance.post('/logistics/requests', data: {
      'title': title,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  static Future<void> setRequest(String id, String status, {String? stockItemId, int? qty}) async {
    await ApiClient.instance.patch('/logistics/requests/$id', data: {
      'status': status,
      if (stockItemId != null && stockItemId.isNotEmpty) 'stockItemId': stockItemId,
      if (qty != null) 'qty': qty,
    });
  }

  static Future<void> createAsset({
    required String name,
    String? category,
    String? location,
    String? holderName,
    String? serial,
    int? purchaseValueXof,
  }) async {
    await ApiClient.instance.post('/logistics/assets', data: {
      'name': name,
      if (category != null && category.isNotEmpty) 'category': category,
      if (location != null && location.isNotEmpty) 'location': location,
      if (holderName != null && holderName.isNotEmpty) 'holderName': holderName,
      if (serial != null && serial.isNotEmpty) 'serial': serial,
      if (purchaseValueXof != null) 'purchaseValueXof': purchaseValueXof,
    });
  }

  static Future<void> updateAsset(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/logistics/assets/$id', data: data);
  }

  static Future<void> createTicket({required String title, String? assetId, String? note}) async {
    await ApiClient.instance.post('/logistics/maintenance', data: {
      'title': title,
      if (assetId != null && assetId.isNotEmpty) 'assetId': assetId,
      if (note != null && note.isNotEmpty) 'note': note,
    });
  }

  static Future<void> closeTicket(String id, {String? note, int? costXof}) async {
    await ApiClient.instance.patch('/logistics/maintenance/$id/close', data: {
      if (note != null && note.isNotEmpty) 'note': note,
      if (costXof != null) 'costXof': costXof,
    });
  }

  static Future<void> createFleet({
    required String kind,
    String? note,
    int amountXof = 0,
    int? odometer,
  }) async {
    await ApiClient.instance.post('/logistics/fleet', data: {
      'kind': kind,
      if (note != null && note.isNotEmpty) 'note': note,
      'amountXof': amountXof,
      if (odometer != null) 'odometer': odometer,
    });
  }

  static Future<void> updateFleet(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/logistics/fleet/$id', data: data);
  }

  static Future<void> createIngredient(String name, [int minQty = 0, String? unit]) async {
    await ApiClient.instance.post('/logistics/canteen', data: {
      'name': name,
      'minQty': minQty,
      if (unit != null && unit.isNotEmpty) 'unit': unit,
    });
  }

  static Future<void> updateIngredient(String id, Map<String, dynamic> data) async {
    await ApiClient.instance.patch('/logistics/canteen/$id', data: data);
  }

  static Future<void> useIngredient(String id, {int qty = 1}) async {
    await ApiClient.instance.post('/logistics/canteen/$id/use', data: {'qty': qty});
  }

  static Future<void> restockIngredient(String id, {int qty = 1}) async {
    await ApiClient.instance.post('/logistics/canteen/$id/restock', data: {'qty': qty});
  }
}
