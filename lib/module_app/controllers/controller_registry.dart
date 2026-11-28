import 'package:get/get.dart';

/// One application-scoped instance, including screens mounted in test harnesses.
T permanentController<T extends GetxController>(T Function() create) {
  if (Get.isRegistered<T>()) return Get.find<T>();
  return Get.put<T>(create(), permanent: true);
}
