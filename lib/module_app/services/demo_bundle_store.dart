/// Retired compatibility API. Device-local demo records are never read or published.
class DemoBundleStore {
  const DemoBundleStore(this.sellerId);
  final int sellerId;
  String get storageKey => 'campushub_demo_bundles_v1_seller_$sellerId';
  static bool validPair(Map pair) => false;
  static String identity(Map pair) => '';
  Future<List<Map<String, dynamic>>> list() async => [];
  Future<Map<String, dynamic>?> find(Map pair) async => null;
  Future<Map<String, dynamic>> save({
    required Map<String, dynamic> pair,
    required String name,
    required List<int> quantities,
    required String price,
    bool editing = false,
  }) async => throw UnsupportedError(
    'Research bundles are not available in the seller app.',
  );
  Future<void> delete(String id) async {}
}
