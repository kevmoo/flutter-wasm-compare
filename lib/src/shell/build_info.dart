import 'package:material_ui/material_ui.dart';

import 'engine_mode.dart';
import 'focus_style.dart';
import 'url_helper.dart';

void exposeBuildInfoToWindow() {
  exportBuildInfo(
    gitSha: _BuildInfo.gitSha,
    flutterVersion: _BuildInfo.flutterVersion,
    dartVersion: _BuildInfo.dartVersion,
    isCleanBuild: _BuildInfo.isCleanBuild,
  );
}

abstract final class _BuildInfo._() {
  static const gitSha = String.fromEnvironment('GIT_SHA', defaultValue: '');
  static const dartVersion = String.fromEnvironment(
    'DART_VERSION',
    defaultValue: '',
  );
  static const flutterVersion = String.fromEnvironment(
    'FLUTTER_SDK_VERSION',
    defaultValue: '',
  );
  static const isCleanBuild = bool.fromEnvironment(
    'IS_CLEAN_BUILD',
    defaultValue: false,
  );

  static bool get hasGitInfo => gitSha.isNotEmpty;
  static String get shortSha {
    if (gitSha.isEmpty) return 'local-dev';
    final base = gitSha.length >= 7 ? gitSha.substring(0, 7) : gitSha;
    return isCleanBuild ? base : '$base (dirty)';
  }

  static String get commitUrl =>
      'https://github.com/kevmoo/flutter-wasm-compare/commit/$gitSha';
  static const repoUrl = 'https://github.com/kevmoo/flutter-wasm-compare';
}

class const BuildInfoButton({super.key, final bool isCompact = false})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(Icons.info_outline, size: isCompact ? 18 : 20),
      padding: isCompact ? EdgeInsets.zero : null,
      constraints: isCompact
          ? const BoxConstraints(minWidth: 32, minHeight: 32)
          : null,
      visualDensity: isCompact ? VisualDensity.standard : null,
      style: isCompact
          ? const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap)
          : null,
      tooltip: 'About & Build Info',
      onPressed: () => showDialog<void>(
        context: context,
        builder: (context) => const BuildInfoDialog(),
      ),
    );
  }
}

class const BuildInfoDialog({
  super.key,
  final bool? isWasmOverride,
  final bool? isWimpOverride,
  final bool? isWebParagraphOverride,
  final bool? isSingleThreadedOverride,
  final bool? hasGitInfoOverride,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isWasm = isWasmOverride ?? isCurrentlyWasm();
    final isWimp = isWimpOverride ?? isCurrentlyWimp();
    final isWebParagraph = isWebParagraphOverride ?? isCurrentlyWebParagraph();
    final isSingleThreaded =
        isSingleThreadedOverride ?? isCurrentlySingleThreaded();
    final hasGitInfo = hasGitInfoOverride ?? _BuildInfo.hasGitInfo;
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.info_outline, size: 22, color: Colors.blueAccent),
          SizedBox(width: 10),
          Flexible(
            child: Text('About & Build Info', style: TextStyle(fontSize: 18)),
          ),
        ],
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Flutter Wasm vs JS Performance Comparison Benchmark',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 16),
            _BuildInfoRow(
              label: 'Commit',
              child: _buildCommitValue(hasGitInfo),
            ),
            if (_BuildInfo.dartVersion.isNotEmpty) ...[
              const SizedBox(height: 8),
              const _BuildInfoRow(
                label: 'Dart SDK',
                child: Text(
                  _BuildInfo.dartVersion,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ),
            ],
            if (_BuildInfo.flutterVersion.isNotEmpty) ...[
              const SizedBox(height: 8),
              const _BuildInfoRow(
                label: 'Flutter SDK',
                child: Text(
                  _BuildInfo.flutterVersion,
                  style: TextStyle(fontFamily: 'monospace', fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 8),
            _BuildInfoRow(
              label: 'Active Engine',
              child: _buildActiveEngineValue(
                isWasm: isWasm,
                isWimp: isWimp,
                isWebParagraph: isWebParagraph,
                isSingleThreaded: isSingleThreaded,
              ),
            ),
            const SizedBox(height: 8),
            _BuildInfoRow(
              label: 'Renderer',
              child: Text(switch ((isWasm, isWimp, isWebParagraph)) {
                (true, true, _) => 'Impeller (wimp.wasm) • Experimental',
                (true, false, _) => 'Skia (skwasm.wasm)',
                (false, _, true) =>
                  'CanvasKit (webparagraph/canvaskit.wasm • 3.6MB) • Exp',
                (false, _, false) => 'CanvasKit (canvaskit.wasm)',
              }, style: const TextStyle(fontFamily: 'monospace', fontSize: 13)),
            ),
            const SizedBox(height: 8),
            _BuildInfoRow(
              label: 'Text Layout',
              child: Text(
                isWebParagraph
                    ? 'WebParagraph (Chrome TextCluster API) • Experimental'
                    : 'SkParagraph (HarfBuzz + ICU)',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
            if (isWasm) ...[
              const SizedBox(height: 8),
              _BuildInfoRow(
                label: 'Threading',
                child: _buildThreadingValue(
                  context,
                  isSingleThreaded: isSingleThreaded,
                ),
              ),
            ],
            const SizedBox(height: 8),

            _BuildInfoRow(
              label: 'Repository',
              child: FocusOutline(
                borderRadius: BorderRadius.circular(4),
                child: InkWell(
                  onTap: () => openExternalUrl(_BuildInfo.repoUrl),
                  borderRadius: BorderRadius.circular(4),
                  focusColor: Colors.transparent,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'GitHub',
                          style: TextStyle(
                            color: Colors.lightBlueAccent,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.underline,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.open_in_new,
                          size: 13,
                          color: Colors.lightBlueAccent,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _buildActiveEngineValue({
    required bool isWasm,
    required bool isWimp,
    required bool isWebParagraph,
    required bool isSingleThreaded,
  }) {
    final color = switch ((isWasm, isWimp, isWebParagraph)) {
      (true, true, _) => Colors.tealAccent,
      (true, false, _) => Colors.lightBlueAccent,
      (false, _, true) => Colors.orangeAccent,
      (false, _, false) => const Color(0xFFF1E05A),
    };
    final icon = switch ((isWasm, isWebParagraph)) {
      (true, _) => Icons.bolt,
      (false, true) => Icons.text_fields,
      (false, false) => Icons.javascript,
    };
    final label = switch ((isWasm, isWimp, isWebParagraph, isSingleThreaded)) {
      (false, _, true, _) => 'JS (WebParagraph) [Exp]',
      (false, _, false, _) => 'JS (CanvasKit)',
      (true, true, _, true) => 'WASM + Impeller (Exp, ST)',
      (true, true, _, false) => 'WASM + Impeller (Exp)',
      (true, false, _, true) => 'WASM + Skia (ST)',
      (true, false, _, false) => 'WASM + Skia',
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCommitValue(bool hasGitInfo) {
    if (!hasGitInfo) {
      return const Text(
        'local-dev',
        style: TextStyle(
          color: Colors.white54,
          fontFamily: 'monospace',
          fontSize: 13,
        ),
      );
    }
    return FocusOutline(
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        onTap: () => openExternalUrl(_BuildInfo.commitUrl),
        borderRadius: BorderRadius.circular(4),
        focusColor: Colors.transparent,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _BuildInfo.shortSha.isEmpty ? '4867f6c' : _BuildInfo.shortSha,
                style: const TextStyle(
                  color: Colors.lightBlueAccent,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.bold,
                  decoration: TextDecoration.underline,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.open_in_new,
                size: 13,
                color: Colors.lightBlueAccent,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildThreadingValue(
    BuildContext context, {
    required bool isSingleThreaded,
  }) {
    return Tooltip(
      message: 'Press Ctrl+Shift+S (or Cmd+Shift+S) to toggle',
      child: Theme(
        data: Theme.of(context).copyWith(focusColor: Colors.transparent),
        child: ActionChip(
          visualDensity: VisualDensity.compact,
          padding: EdgeInsets.zero,
          label: Text(
            isSingleThreaded
                ? 'Single-threaded (Toggle)'
                : 'Multi-threaded (Toggle)',
            style: const TextStyle(fontSize: 11),
          ),
          onPressed: () {
            Navigator.of(context).pop();
            toggleSingleThreadedMode(context);
          },
        ),
      ),
    );
  }
}

class const _BuildInfoRow({
  required final String label,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 13),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Align(alignment: Alignment.centerRight, child: child),
        ),
      ],
    );
  }
}
