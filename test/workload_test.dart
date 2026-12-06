import 'dart:ui' show CheckedState, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wasm_compare/src/metrics/benchmark_storage.dart';
import 'package:wasm_compare/src/scene/adaptive_stress_scene.dart';
import 'package:wasm_compare/src/scene/bouncy_layout_matrix.dart';
import 'package:wasm_compare/src/scene/morphing_layout_matrix.dart';
import 'package:wasm_compare/src/scene/polymorphic_widgets.dart';
import 'package:wasm_compare/src/scene/stress_controller.dart';
import 'package:wasm_compare/src/scene/stress_workload.dart';

void main() {
  group('StressWorkload calibration & resolution', () {
    test('resolveWorkload resolves bouncy and grid by id', () {
      expect(resolveWorkload('bouncy'), isA<BouncyLayoutWorkload>());
      expect(resolveWorkload('grid'), isA<PolymorphicGridWorkload>());
      expect(resolveWorkload('unknown'), isA<BouncyLayoutWorkload>());
      expect(resolveWorkload(null), isA<BouncyLayoutWorkload>());
    });

    test('BouncyLayoutWorkload calibrates presets appropriately', () {
      const bouncy = BouncyLayoutWorkload();
      expect(bouncy.nodeCountForPreset(StressPreset.none), equals(0));
      expect(bouncy.nodeCountForPreset(StressPreset.light), equals(32));
      expect(bouncy.nodeCountForPreset(StressPreset.medium), equals(64));
      expect(bouncy.nodeCountForPreset(StressPreset.heavy), equals(128));
      expect(bouncy.nodeCountForPreset(StressPreset.extreme), equals(256));
    });

    test('PolymorphicGridWorkload retains original card presets', () {
      const grid = PolymorphicGridWorkload();
      expect(grid.nodeCountForPreset(StressPreset.none), equals(0));
      expect(grid.nodeCountForPreset(StressPreset.light), equals(100));
      expect(grid.nodeCountForPreset(StressPreset.medium), equals(500));
      expect(grid.nodeCountForPreset(StressPreset.heavy), equals(1500));
      expect(grid.nodeCountForPreset(StressPreset.extreme), equals(4000));
    });
  });

  group('BouncyLayoutMatrix arbitrary-N layout stress', () {
    testWidgets('renders idle state when nodeCount is 0', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: BouncyLayoutMatrix(nodeCount: 0)),
        ),
      );
      expect(find.text('Zero Stress (Idle)'), findsOneWidget);
    });

    testWidgets(
      'renders non-power-of-two node counts (N = 17, N = 64, N = 100) '
      'and animates flex layout without overflow errors',
      (tester) async {
        for (final count in [1, 17, 64, 100]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 800,
                  height: 600,
                  child: BouncyLayoutMatrix(nodeCount: count),
                ),
              ),
            ),
          );
          await tester.pump();
          // Advance animation to trigger Flexible.flex oscillation and
          // relayout.
          await tester.pump(const Duration(milliseconds: 250));
          await tester.pump(const Duration(milliseconds: 500));

          expect(tester.takeException(), isNull);
        }
      },
    );
  });

  group('MorphingLayoutMatrix grid@5000 cell bounds', () {
    testWidgets(
      'keeps FittedBox cells >= 4x4 px across spacing cycle at 800x600 and '
      '1280x720',
      (tester) async {
        for (final size in [const Size(800, 600), const Size(1280, 720)]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: size.width,
                  height: size.height,
                  child: const MorphingLayoutMatrix(nodeCount: 5000),
                ),
              ),
            ),
          );
          await tester.pump();
          // 4-second period: 1000ms is animationValue = 0.25 (sin(pi/2) = 1.0,
          // peak spacing).
          for (final stepMs in [250, 500, 250, 1000]) {
            await tester.pump(Duration(milliseconds: stepMs));
            expect(tester.takeException(), isNull);
            final fittedBoxes = tester.widgetList<FittedBox>(
              find.byType(FittedBox),
            );
            expect(fittedBoxes, isNotEmpty);
            for (final element in find.byType(FittedBox).evaluate()) {
              final box = element.renderObject! as RenderBox;
              expect(
                box.size.width,
                greaterThanOrEqualTo(4.0),
                reason: 'FittedBox width collapsed at viewport $size',
              );
              expect(
                box.size.height,
                greaterThanOrEqualTo(4.0),
                reason: 'FittedBox height collapsed at viewport $size',
              );
            }
          }
        }
      },
    );
  });

  group('StressController query parameter parsing & per-workload storage', () {
    StressController parseCtrl(String query) =>
        StressController(initialUri: Uri.parse('https://example.com/?$query'));

    void expectBouncyCtrl(
      String query,
      StressMode mode,
      int nodes, [
      StressPreset? preset,
    ]) {
      final ctrl = parseCtrl(query);
      expect(ctrl.workload.id, equals('bouncy'));
      expect(ctrl.mode, equals(mode));
      if (preset != null) expect(ctrl.preset, equals(preset));
      expect(ctrl.nodeCount, equals(nodes));
    }

    test('honors ?nodes=<N> query parameter without stress=manual', () {
      expectBouncyCtrl('workload=bouncy&nodes=120', StressMode.manual, 120);
    });

    test('matches preset when ?nodes=<N> matches workload preset', () {
      expectBouncyCtrl(
        'workload=bouncy&nodes=128',
        StressMode.preset,
        128,
        StressPreset.heavy,
      );
    });

    test('clamps manual node count to activeLadder.last', () {
      expectBouncyCtrl(
        'workload=bouncy&nodes=99999',
        StressMode.manual,
        const BouncyLayoutWorkload().ladder.last,
      );
    });

    test('BenchmarkStorage isolates runs per workloadId', () {
      void saveWorkloadRun({
        required double fps,
        required double buildTimeMs,
        required double rasterTimeMs,
        required double totalFrameTimeMs,
        required int nodeCount,
        required String workloadId,
      }) {
        BenchmarkStorage.saveRun(
          mode: 'wasm',
          fps: fps,
          buildTimeMs: buildTimeMs,
          rasterTimeMs: rasterTimeMs,
          totalFrameTimeMs: totalFrameTimeMs,
          stressLevel: 'MEDIUM',
          nodeCount: nodeCount,
          workloadId: workloadId,
          isPipelined: true,
        );
      }

      BenchmarkStorage.clearRuns();
      saveWorkloadRun(
        fps: 58.0,
        buildTimeMs: 11.5,
        rasterTimeMs: 2.1,
        totalFrameTimeMs: 13.6,
        nodeCount: 64,
        workloadId: 'bouncy',
      );

      // Switching to grid at 500 nodes should not wipe bouncy's saved run
      BenchmarkStorage.invalidateIfNodeCountChanged(500, workloadId: 'grid');
      saveWorkloadRun(
        fps: 42.0,
        buildTimeMs: 18.0,
        rasterTimeMs: 4.5,
        totalFrameTimeMs: 22.5,
        nodeCount: 500,
        workloadId: 'grid',
      );

      final bouncyRun = BenchmarkStorage.getRunForMode(
        mode: 'wasm',
        nodeCount: 64,
        workloadId: 'bouncy',
      );
      expect(bouncyRun, isNotNull);
      expect(bouncyRun!.fps, equals(58.0));
      expect(bouncyRun.workloadId, equals('bouncy'));

      final gridRun = BenchmarkStorage.getRunForMode(
        mode: 'wasm',
        nodeCount: 500,
        workloadId: 'grid',
      );
      expect(gridRun, isNotNull);
      expect(gridRun!.fps, equals(42.0));
      expect(gridRun.workloadId, equals('grid'));
    });
  });

  group('AdaptiveStressScene accessibility and focus isolation', () {
    List<SemanticsNode> collectSemanticsNodes(WidgetTester tester) {
      final nodes = <SemanticsNode>[];
      void visit(SemanticsNode node) {
        nodes.add(node);
        node.visitChildren((child) {
          visit(child);
          return true;
        });
      }

      for (final view in tester.binding.renderViews) {
        final root = view.owner?.semanticsOwner?.rootSemanticsNode;
        if (root != null) {
          visit(root);
        }
      }
      return nodes;
    }

    testWidgets(
      'excludes active bouncy workload controls from semantics and focus '
      'traversal while keeping workload widgets intact',
      (tester) async {
        final semantics = tester.ensureSemantics();
        final beforeFocus = FocusNode(debugLabel: 'before');
        final afterFocus = FocusNode(debugLabel: 'after');
        addTearDown(beforeFocus.dispose);
        addTearDown(afterFocus.dispose);

        try {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      focusNode: beforeFocus,
                      onPressed: () {},
                      child: const Text('Before Scene'),
                    ),
                    const Expanded(
                      child: SizedBox(
                        width: 800,
                        height: 600,
                        child: AdaptiveStressScene(
                          workload: BouncyLayoutWorkload(),
                          nodeCount: 21,
                        ),
                      ),
                    ),
                    TextButton(
                      focusNode: afterFocus,
                      onPressed: () {},
                      child: const Text('After Scene'),
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 250));

          // Underlying synthetic workload widgets remain intact for layout
          // churn.
          expect(find.byType(BouncyLayoutMatrix), findsOneWidget);
          expect(find.byType(Slider), findsWidgets);
          expect(find.byType(Checkbox), findsWidgets);
          expect(
            find.descendant(
              of: find.byType(AdaptiveStressScene),
              matching: find.byType(TextButton),
            ),
            findsWidgets,
          );

          // Semantics tree contains only the real chrome controls.
          final nodes = collectSemanticsNodes(tester);
          expect(nodes, isNotEmpty);
          expect(nodes.where((n) => n.flagsCollection.isSlider), isEmpty);
          expect(
            nodes.where(
              (n) => n.flagsCollection.isChecked != CheckedState.none,
            ),
            isEmpty,
          );
          final buttonLabels = nodes
              .where((n) => n.flagsCollection.isButton)
              .map((n) => n.label)
              .toList();
          expect(buttonLabels, equals(['Before Scene', 'After Scene']));

          // Tab traversal jumps straight over the oscillating stress grid.
          beforeFocus.requestFocus();
          await tester.pump();
          expect(beforeFocus.hasPrimaryFocus, isTrue);

          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          expect(afterFocus.hasPrimaryFocus, isTrue);

          // Descendant focus nodes inside the workload cannot request focus.
          final workloadFocusNodes = FocusManager.instance.rootScope.descendants
              .where((node) {
                final ctx = node.context;
                if (ctx == null) return false;
                var inWorkload = false;
                ctx.visitAncestorElements((ancestor) {
                  if (ancestor.widget is BouncyLayoutMatrix) {
                    inWorkload = true;
                    return false;
                  }
                  return true;
                });
                return inWorkload;
              })
              .toList();
          expect(workloadFocusNodes, isNotEmpty);
          for (final node in workloadFocusNodes) {
            expect(node.canRequestFocus, isFalse);
          }
          workloadFocusNodes.first.requestFocus();
          await tester.pump();
          expect(afterFocus.hasPrimaryFocus, isTrue);
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets(
      'excludes active polymorphic grid workload from semantics while keeping '
      'cards intact',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            const MaterialApp(
              home: Scaffold(
                body: SizedBox(
                  width: 800,
                  height: 600,
                  child: AdaptiveStressScene(
                    workload: PolymorphicGridWorkload(),
                    nodeCount: 18,
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(find.byType(MorphingLayoutMatrix), findsOneWidget);
          expect(find.byType(PolymorphicCard), findsWidgets);

          final nodes = collectSemanticsNodes(tester);
          expect(nodes, isNotEmpty);
          expect(
            nodes.where((n) => n.flagsCollection.hasImplicitScrolling),
            isEmpty,
          );
          expect(
            nodes.where((n) => n.flagsCollection.isFocused != Tristate.none),
            isEmpty,
          );
          expect(
            nodes.where((n) => n.label.isNotEmpty).map((n) => n.label),
            isEmpty,
          );
        } finally {
          semantics.dispose();
        }
      },
    );

    testWidgets('preserves idle status semantics when nodeCount is 0', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AdaptiveStressScene(
                workload: BouncyLayoutWorkload(),
                nodeCount: 0,
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Zero Stress (Idle)'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    });
  });
}
