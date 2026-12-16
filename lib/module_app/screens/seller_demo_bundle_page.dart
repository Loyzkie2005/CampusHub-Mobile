import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import '../services/demo_bundle_store.dart';

// DotLottie puts manifest.json first; select the animation rather than metadata.
Future<LottieComposition?> decodeBundleCheck(List<int> bytes) =>
    LottieComposition.decodeZip(
      bytes,
      filePicker: (files) => files.firstWhere(
        (file) =>
            file.name.startsWith('animations/') && file.name.endsWith('.json'),
      ),
    );

/// Retired compatibility route: research examples belong to web administration.
class SellerDemoBundlePage extends StatelessWidget {
  const SellerDemoBundlePage({
    super.key,
    required this.pair,
    required this.store,
    this.saved,
  });
  final Map<String, dynamic> pair;
  final DemoBundleStore store;
  final Map<String, dynamic>? saved;
  @override
  Widget build(BuildContext context) => const _RetiredDemoPage();
}

class SellerDemoBundleList extends StatelessWidget {
  const SellerDemoBundleList({super.key, required this.store});
  final DemoBundleStore store;
  @override
  Widget build(BuildContext context) => const _RetiredDemoPage();
}

class _RetiredDemoPage extends StatelessWidget {
  const _RetiredDemoPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bundle Suggestions')),
    body: const Center(
      child: Text('Only real-order suggestions are available.'),
    ),
  );
}
