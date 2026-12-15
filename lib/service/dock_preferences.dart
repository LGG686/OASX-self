import 'package:get_storage/get_storage.dart';

class DockPreferences {
  DockPreferences(this.store);
  final GetStorage store;
  static const key = 'windowsDockLayout';
  bool get enabled => store.read(key) is Map;
  double? read(String name) {
    final data = store.read(key);
    final v = data is Map ? data[name] : null;
    return v is num && v.isFinite && v >= 0 ? v.toDouble() : null;
  }

  Future<void> toggle(bool value) =>
      value ? store.write(key, <String, dynamic>{}) : store.remove(key);
  void save(double width, double? instances, double logs) {
    if (enabled) {
      store.write(key, {'width': width, 'instances': instances, 'logs': logs});
    }
  }
}
