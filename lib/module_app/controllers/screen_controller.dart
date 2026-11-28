import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

/// Owns a view's typed presentation state for its mounted lifetime.
///
/// Keep animations, focus and platform handles in the Flutter State. A change
/// batches related assignments into one GetBuilder notification. Network rules
/// and authorization continue to be enforced by the existing Django endpoints.
abstract class CampusScreenController extends GetxController {
  void change(VoidCallback mutation) {
    if (isClosed) return;
    mutation();
    update();
  }
}
