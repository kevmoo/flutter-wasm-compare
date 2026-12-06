import 'dart:ui' show SemanticsAction, Tristate;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wasm_compare/main.dart';
import 'package:wasm_compare/src/scene/adaptive_stress_scene.dart';
import 'package:wasm_compare/src/scene/bouncy_layout_matrix.dart';
import 'package:wasm_compare/src/scene/morphing_layout_matrix.dart';
import 'package:wasm_compare/src/shell/build_info.dart';
import 'package:wasm_compare/src/shell/focus_style.dart';
import 'package:wasm_compare/src/shell/performance_hud.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  Size size = const Size(1200, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(const WasmCompareApp());
  await tester.pump();
}

Future<void> _pumpBuildInfoDialog(
  WidgetTester tester, {
  bool isWasm = true,
  bool isWimp = false,
  bool isSingleThreaded = false,
  bool isWebParagraph = false,
  bool hasGitInfo = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: BuildInfoDialog(
          isWasmOverride: isWasm,
          isWimpOverride: isWimp,
          isSingleThreadedOverride: isSingleThreaded,
          isWebParagraphOverride: isWebParagraph,
          hasGitInfoOverride: hasGitInfo,
        ),
      ),
    ),
  );
  await tester.pump();
}

void _expectTexts(List<String> texts) {
  for (final text in texts) {
    expect(find.text(text), findsOneWidget);
  }
}

Future<void> _tapAndExpectTexts(
  WidgetTester tester,
  Finder trigger,
  List<String> texts,
) async {
  expect(trigger, findsOneWidget);
  await tester.tap(trigger);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  _expectTexts(texts);
}

Future<void> _tapTextAndPump(
  WidgetTester tester,
  String text, [
  int ms = 300,
]) async {
  await tester.tap(find.text(text));
  await tester.pump();
  await tester.pump(Duration(milliseconds: ms));
}

void _expectDefaultBouncyScene({
  required String expectedTitle,
  required IconData hudToggleIcon,
}) {
  expect(find.text(expectedTitle), findsOneWidget);
  expect(find.byType(AdaptiveStressScene), findsOneWidget);
  expect(find.byType(BouncyLayoutMatrix), findsOneWidget);
  expect(find.byType(PerformanceHud), findsOneWidget);
  expect(find.byIcon(hudToggleIcon), findsOneWidget);
}

Future<void> _selectWorkload(WidgetTester tester, String workloadTitle) async {
  final workloadSelector = find.byTooltip(
    'Select Benchmark Workload (Layout Churn / Card Grid)',
  );
  expect(workloadSelector, findsOneWidget);
  await tester.tap(workloadSelector);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  expect(find.text(workloadTitle), findsOneWidget);
  await tester.tap(find.text(workloadTitle));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  testWidgets('App smoke test on default window size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const WasmCompareApp());
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.byType(DemoDashboard), findsOneWidget);
  });

  testWidgets('Renders adaptive mobile layout on small viewports (< 600px)', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester, size: const Size(400, 800));

    _expectDefaultBouncyScene(
      expectedTitle: 'Wasm vs JS',
      hudToggleIcon: Icons.expand_more,
    );
    _expectTexts(['Wasm', 'JS']);
    expect(find.byIcon(Icons.bolt), findsWidgets);
    expect(find.byIcon(Icons.javascript), findsWidgets);
    expect(find.byTooltip('Expand Performance HUD'), findsOneWidget);

    // Expand HUD
    await tester.tap(find.byIcon(Icons.expand_more));
    await tester.pump();
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    expect(find.byTooltip('Collapse Performance HUD'), findsOneWidget);

    // Verify compact preset dropdown displays calibrated Bouncy label
    expect(find.text('Medium (64)'), findsOneWidget);

    // Verify compact workload selector button exists and switches workloads
    await _selectWorkload(tester, 'Polymorphic Card Grid');
    expect(find.text('Medium (500)'), findsOneWidget);
  });

  testWidgets('Renders adaptive desktop layout on large viewports (>= 720px)', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);

    _expectDefaultBouncyScene(
      expectedTitle: 'Wasm vs JS Performance',
      hudToggleIcon: Icons.expand_less,
    );
  });

  testWidgets(
    'Switches between Bouncy Layout Churn and Polymorphic Card Grid workloads',
    (WidgetTester tester) async {
      await _pumpApp(tester);

      // Starts on BouncyLayoutMatrix with calibrated medium preset (64 Widgets)
      expect(find.byType(BouncyLayoutMatrix), findsOneWidget);
      expect(find.text('64 Widgets'), findsOneWidget);

      // Switch to Polymorphic Card Grid
      await _selectWorkload(tester, 'Polymorphic Card Grid');

      expect(find.byType(MorphingLayoutMatrix), findsOneWidget);
      expect(find.text('500 Cards'), findsOneWidget);
    },
  );

  testWidgets('Opens BuildInfoDialog when info button is tapped', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const WasmCompareApp());
    await tester.pump();

    await _tapAndExpectTexts(tester, find.byIcon(Icons.info_outline), [
      'About & Build Info',
      'Flutter Wasm vs JS Performance Comparison Benchmark',
      'Commit',
      'Active Engine',
    ]);

    // Dismiss dialog
    await _tapTextAndPump(tester, 'Close');

    expect(find.text('About & Build Info'), findsNothing);
  });

  testWidgets('PerformanceHud mini-cards and prompt badge are interactive', (
    WidgetTester tester,
  ) async {
    await _pumpApp(tester);

    // Verify WASM and JS mini-cards are rendered in expanded HUD
    expect(find.textContaining('WASM'), findsOneWidget);
    expect(find.text('JS'), findsWidgets);

    // In non-wasm context, WASM card has an interactive InkWell
    final wasmCard = find.textContaining('WASM');
    expect(wasmCard, findsOneWidget);
    await tester.tap(wasmCard);
    await tester.pump();

    // Verify prompt badge or card tooltips exist
    expect(find.byType(Tooltip), findsWidgets);
  });

  testWidgets('Responds to Ctrl+Shift+S / Cmd+Shift+S keyboard shortcut', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const WasmCompareApp());
    await tester.pump();

    // Simulate pressing Ctrl+Shift+S
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    // Verify app handles the shortcut without error
    expect(find.byType(DemoDashboard), findsOneWidget);
  });

  testWidgets('Renders _EngineSelectorButton on desktop, opens popup menu, '
      'and handles selection', (WidgetTester tester) async {
    await _pumpApp(tester);

    await _tapAndExpectTexts(
      tester,
      find.byTooltip('Select Rendering Engine (Impeller [Exp] / Skia / JS)'),
      [
        'Wasm (Impeller) [Exp]',
        'Wasm (Skia)',
        'JavaScript (CanvasKit)',
        'JS (WebParagraph) [Exp]',
      ],
    );

    // Tap Wasm Impeller: test stub (non-Chromium) should show SnackBar
    await _tapTextAndPump(tester, 'Wasm (Impeller) [Exp]', 500);
    expect(find.textContaining('requires Chromium'), findsOneWidget);
  });

  testWidgets('BuildInfoDialog renders Wasm + Skia MT and Git info', (
    WidgetTester tester,
  ) async {
    await _pumpBuildInfoDialog(tester, hasGitInfo: true);
    _expectTexts([
      'WASM + Skia',
      'Skia (skwasm.wasm)',
      'Multi-threaded (Toggle)',
      'Commit',
    ]);
  });

  testWidgets('BuildInfoDialog renders Wasm + Skia ST and handles toggle', (
    WidgetTester tester,
  ) async {
    await _pumpBuildInfoDialog(tester, isSingleThreaded: true);

    expect(find.text('WASM + Skia (ST)'), findsOneWidget);
    final chip = find.text('Single-threaded (Toggle)');
    expect(chip, findsOneWidget);

    await tester.tap(chip);
    await tester.pump();
  });

  testWidgets('BuildInfoDialog renders Wasm + Impeller (Exp) MT and ST', (
    WidgetTester tester,
  ) async {
    await _pumpBuildInfoDialog(tester, isWimp: true);
    _expectTexts([
      'WASM + Impeller (Exp)',
      'Impeller (wimp.wasm) • Experimental',
      'Multi-threaded (Toggle)',
    ]);

    await _pumpBuildInfoDialog(tester, isWimp: true, isSingleThreaded: true);
    _expectTexts([
      'WASM + Impeller (Exp, ST)',
      'Impeller (wimp.wasm) • Experimental',
      'Single-threaded (Toggle)',
    ]);
  });

  testWidgets('BuildInfoDialog renders JS + WebParagraph (Exp)', (
    WidgetTester tester,
  ) async {
    await _pumpBuildInfoDialog(tester, isWasm: false, isWebParagraph: true);
    _expectTexts([
      'JS (WebParagraph) [Exp]',
      'CanvasKit (webparagraph/canvaskit.wasm • 3.6MB) • Exp',
      'WebParagraph (Chrome TextCluster API) • Experimental',
    ]);
  });

  testWidgets('Shell UI and HUD render zero emoji characters', (
    WidgetTester tester,
  ) async {
    final disallowedNonAscii = RegExp(r'[^\x00-\x7F•±]');

    void assertNoDisallowedText() {
      for (final widget in tester.widgetList<Text>(find.byType(Text))) {
        final data = widget.data;
        if (data != null) {
          expect(disallowedNonAscii.hasMatch(data), isFalse, reason: data);
        }
      }
      for (final widget in tester.widgetList<Tooltip>(find.byType(Tooltip))) {
        final message = widget.message;
        if (message != null) {
          expect(
            disallowedNonAscii.hasMatch(message),
            isFalse,
            reason: message,
          );
        }
      }
    }

    await _pumpApp(tester);
    assertNoDisallowedText();

    await _pumpApp(tester, size: const Size(400, 800));
    assertNoDisallowedText();

    await _pumpBuildInfoDialog(tester, hasGitInfo: true);
    assertNoDisallowedText();
  });

  testWidgets(
    'App theme and FocusOutline apply high-contrast borders only when focused',
    (WidgetTester tester) async {
      await _pumpApp(tester);

      final theme = Theme.of(tester.element(find.byType(DemoDashboard)));
      for (final style in [
        theme.iconButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.textButtonTheme.style,
        theme.elevatedButtonTheme.style,
      ]) {
        expect(style, isNotNull);
        expect(style!.side?.resolve(const {}), isNull);
        expect(
          style.side?.resolve(const {WidgetState.focused}),
          equals(kDarkFocusBorderSide),
        );
        expect(
          style.overlayColor?.resolve(const {WidgetState.focused}),
          equals(Colors.transparent),
        );
      }

      final chipSide = theme.chipTheme.side;
      expect(chipSide, isA<WidgetStateBorderSide>());
      final resolvedChipSide = chipSide! as WidgetStateBorderSide;
      expect(resolvedChipSide.resolve(const {}), isNull);
      expect(
        resolvedChipSide.resolve(const {WidgetState.focused}),
        equals(kDarkFocusBorderSide),
      );

      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: Scaffold(
            body: FocusOutline(
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                focusNode: focusNode,
                onTap: () {},
                child: const Text('Focus Target'),
              ),
            ),
          ),
        ),
      );

      BoxDecoration foregroundDecoration() =>
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: find.byType(FocusOutline),
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;

      expect(foregroundDecoration().border, isNull);

      focusNode.requestFocus();
      await tester.pumpAndSettle();
      expect(
        foregroundDecoration().border,
        equals(Border.all(color: kDarkFocusRingColor, width: kFocusRingWidth)),
      );

      focusNode.unfocus();
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isFalse);
      expect(foregroundDecoration().border, isNull);
    },
  );

  testWidgets(
    'PerformanceHud excludes live-ticking telemetry from semantics while '
    'keeping interactive controls labeled and focusable',
    (WidgetTester tester) async {
      final semantics = tester.ensureSemantics();
      try {
        // Desktop (expanded HUD): budget percentage and card metrics are
        // excluded from semantics while static headers and interactive buttons
        // remain.
        await _pumpApp(tester);
        final expandedLabels = <String>[];
        void collectLabels(SemanticsNode node) {
          if (node.label.isNotEmpty) expandedLabels.add(node.label);
          node.visitChildren((child) {
            collectLabels(child);
            return true;
          });
        }

        for (final view in tester.binding.renderViews) {
          final root = view.owner?.semanticsOwner?.rootSemanticsNode;
          if (root != null) {
            collectLabels(root);
          }
        }
        expect(expandedLabels.any((l) => l.contains('WASM')), isTrue);
        expect(expandedLabels.any((l) => l.contains('Not run yet')), isFalse);
        expect(expandedLabels.any((l) => l.contains('0%')), isFalse);

        // Mobile (collapsed HUD): expand button stays focusable with stable
        // label and excludes live FPS/ms readout from semantics.
        await _pumpApp(tester, size: const Size(400, 800));
        final expandSemantics = tester.getSemantics(
          find.byTooltip('Expand Performance HUD'),
        );
        expect(expandSemantics.label, contains('Expand Performance HUD'));
        expect(expandSemantics.label, isNot(contains('FPS')));
        expect(expandSemantics.flagsCollection.isButton, isTrue);
        expect(expandSemantics.flagsCollection.isFocused, isNot(Tristate.none));
        expect(
          expandSemantics.getSemanticsData().hasAction(SemanticsAction.tap),
          isTrue,
        );
      } finally {
        semantics.dispose();
      }
    },
  );
}
