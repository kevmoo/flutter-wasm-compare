import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../metrics/benchmark_storage.dart';
import '../metrics/frame_timing_service.dart';
import '../scene/stress_controller.dart';
import 'renderer_detect.dart';
import 'url_helper.dart';

export 'renderer_detect.dart';

bool isCurrentlyWasm() => kIsWeb && kIsWasm;

final bool _isWimp = isCurrentlyWasm() && isWimpActive;

bool isCurrentlyWimp() => _isWimp;

final bool _isWebParagraph = !isCurrentlyWasm() && isWebParagraphActive;

bool isCurrentlyWebParagraph() => _isWebParagraph;

bool isCurrentlySingleThreaded() =>
    isCurrentlyWasm() && !(skwasmIsMultiThreaded ?? !isSingleThreaded());

bool isCurrentlyPipelined() =>
    isCurrentlyWasm() && !isCurrentlySingleThreaded();

String currentEngineMode() {
  if (!isCurrentlyWasm()) {
    return isCurrentlyWebParagraph() ? 'webparagraph' : 'js';
  }
  return isCurrentlyWimp() ? 'wimp' : 'wasm';
}

void toggleSingleThreadedMode(BuildContext context) {
  final currentSt = isCurrentlyWasm()
      ? isCurrentlySingleThreaded()
      : isSingleThreaded();
  final newSt = !currentSt;
  savePersistedSingleThreaded(newSt);

  if (isCurrentlyWasm()) {
    final metrics = context.read<FrameTimingService>().metrics;
    final stressCtrl = context.read<StressController>();

    BenchmarkStorage.saveMetrics(
      mode: currentEngineMode(),
      metrics: metrics,
      stressLevel: stressCtrl.currentLabel,
      nodeCount: stressCtrl.nodeCount,
      workloadId: stressCtrl.workload.id,
      isPipelined: !currentSt,
    );

    reloadWithQueryParams({'st': newSt ? '1' : '0'});
  } else {
    updateUrlQueryParam('st', newSt ? '1' : '0');
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Row(
          children: [
            const Icon(Icons.bolt, size: 18, color: Colors.lightBlueAccent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                newSt
                    ? 'Wasm single-threaded mode enabled (will apply on Wasm)'
                    : 'Wasm multi-threaded mode enabled (will apply on Wasm)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void switchEngineMode(BuildContext context, {required String mode}) {
  final currentMode = currentEngineMode();
  if (currentMode == mode) return;

  final metrics = context.read<FrameTimingService>().metrics;
  final stressCtrl = context.read<StressController>();

  BenchmarkStorage.saveMetrics(
    mode: currentMode,
    metrics: metrics,
    stressLevel: stressCtrl.currentLabel,
    nodeCount: stressCtrl.nodeCount,
    workloadId: stressCtrl.workload.id,
    isPipelined: isCurrentlyPipelined(),
  );

  reloadWithQueryParams({'mode': mode});
}
