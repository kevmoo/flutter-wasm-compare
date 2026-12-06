import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/build.dart';

void main() {
  group('buildFlutterWebArgs', () {
    test('enables --wasm, --no-web-resources-cdn, and --web-content-hash', () {
      final args = buildFlutterWebArgs(
        gitSha: 'abcdef1234567',
        dartVersion: '3.15.0',
        flutterVersion: '3.51.0 (6567ee0)',
        isClean: true,
        extraArgs: ['--profile'],
      );

      expect(
        args,
        equals([
          'build',
          'web',
          '--wasm',
          '--no-web-resources-cdn',
          '--web-content-hash',
          '--dart-define=GIT_SHA=abcdef1234567',
          '--dart-define=DART_VERSION=3.15.0',
          '--dart-define=FLUTTER_SDK_VERSION=3.51.0 (6567ee0)',
          '--dart-define=IS_CLEAN_BUILD=true',
          '--profile',
        ]),
      );
      expect(args, isNot(contains('--source-maps')));
      expect(args, isNot(contains('--dump-info')));
    });

    test('omits empty version defines while retaining required flags', () {
      final args = buildFlutterWebArgs();

      expect(
        args,
        equals([
          'build',
          'web',
          '--wasm',
          '--no-web-resources-cdn',
          '--web-content-hash',
          '--dart-define=IS_CLEAN_BUILD=false',
        ]),
      );
    });
  });

  group('pruneBuildDebugArtifacts', () {
    late Directory tempDir;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('build_tool_test_');
      File('${tempDir.path}/flutter.js').writeAsStringSync('// js');
      File('${tempDir.path}/flutter.js.map').writeAsStringSync('{}');
      File('${tempDir.path}/main.dart.abc12345.wasm').writeAsStringSync('wasm');
      File('${tempDir.path}/main.dart.abc12345.js.info.json')
          .writeAsStringSync('{}');
      Directory('${tempDir.path}/assets').createSync();
      File('${tempDir.path}/assets/nested.map').writeAsStringSync('{}');
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('removes .map and .info.json files by default', () {
      pruneBuildDebugArtifacts(
        tempDir,
        keepSourceMaps: false,
        keepDumpInfo: false,
      );

      expect(File('${tempDir.path}/flutter.js').existsSync(), isTrue);
      expect(
        File('${tempDir.path}/main.dart.abc12345.wasm').existsSync(),
        isTrue,
      );
      expect(File('${tempDir.path}/flutter.js.map').existsSync(), isFalse);
      expect(
        File('${tempDir.path}/main.dart.abc12345.js.info.json').existsSync(),
        isFalse,
      );
      expect(File('${tempDir.path}/assets/nested.map').existsSync(), isFalse);
    });

    test('preserves requested debug artifacts', () {
      pruneBuildDebugArtifacts(
        tempDir,
        keepSourceMaps: true,
        keepDumpInfo: true,
      );

      expect(File('${tempDir.path}/flutter.js.map').existsSync(), isTrue);
      expect(
        File('${tempDir.path}/main.dart.abc12345.js.info.json').existsSync(),
        isTrue,
      );
      expect(File('${tempDir.path}/assets/nested.map').existsSync(), isTrue);
    });
  });

  group('firebase.json hosting configuration', () {
    late List<Map<String, Object?>> sites;

    setUpAll(() {
      final raw = File('firebase.json').readAsStringSync();
      final decoded = jsonDecode(raw) as Map<String, Object?>;
      sites = (decoded['hosting']! as List<Object?>)
          .cast<Map<String, Object?>>();
    });

    test('omits source maps and dump-info from deploy and ignore rules', () {
      final primary = sites.firstWhere(
        (site) => site['site'] == 'flutter-wasm-compare',
      );
      expect(primary['predeploy'], 'dart run tool/build.dart --deploy');
      expect(
        primary['ignore'],
        containsAll(['firebase.json', '**/.*', '**/*.map', '**/*.info.json']),
      );
    });

    test('configures canonical caching rules and preserves custom headers', () {
      final primary = sites.firstWhere(
        (site) => site['site'] == 'flutter-wasm-compare',
      );
      final headers = (primary['headers']! as List<Object?>)
          .cast<Map<String, Object?>>();

      final cacheControlRules = <(String, String)>[];
      for (final rule in headers) {
        final source = rule['source']! as String;
        final entries = (rule['headers']! as List<Object?>)
            .cast<Map<String, Object?>>();
        for (final entry in entries) {
          if (entry['key'] == 'Cache-Control') {
            cacheControlRules.add((source, entry['value']! as String));
          }
        }
      }

      expect(
        cacheControlRules,
        equals([
          ('**', 'max-age=0, must-revalidate'),
          (
            '**/main.dart.*.{js,wasm,mjs}',
            'public, max-age=31536000, immutable',
          ),
          ('assets/**', 'public, max-age=31536000, immutable'),
          (
            'assets/@(AssetManifest.json|AssetManifest.bin|'
                'AssetManifest.bin.json|FontManifest.json|NOTICES)',
            'max-age=0, must-revalidate',
          ),
          ('404.html', 'max-age=0, must-revalidate'),
        ]),
      );

      final securityRule = headers.firstWhere(
        (rule) => rule['source'] == '**/*',
      );
      expect(
        securityRule['headers'],
        equals([
          {'key': 'cross-origin-opener-policy', 'value': 'same-origin'},
          {'key': 'cross-origin-embedder-policy', 'value': 'require-corp'},
          {'key': 'X-Content-Type-Options', 'value': 'nosniff'},
          {'key': 'Content-Security-Policy', 'value': "frame-ancestors 'none'"},
          {'key': 'X-Frame-Options', 'value': 'DENY'},
        ]),
      );

      final linkRules = headers.where((rule) => rule['source'] == r'/?(\?*)');
      expect(linkRules, isEmpty);
    });

    test('preserves bouncing redirect site unchanged', () {
      final bouncing = sites.firstWhere((site) => site['site'] == 'bouncing');
      expect(bouncing['public'], 'tool/bouncing_redirect');
      expect(bouncing['predeploy'], isNull);
      expect(bouncing['headers'], isNull);
      expect(
        bouncing['redirects'],
        equals([
          {
            'source': '**',
            'destination': 'https://flutter-wasm-compare.web.app',
            'type': 301,
          },
        ]),
      );
    });
  });

  group('FlutterVersionInfo.fromJson', () {
    test('parses standard 3.x --version --machine payload', () {
      final json = {
        'frameworkVersion': '3.49.0-1.0.pre',
        'channel': 'master',
        'repositoryUrl': 'https://github.com/flutter/flutter.git',
        'frameworkRevision': '1234567890abcdef',
        'engineRevision': 'fedcba0987654321',
        'dartSdkVersion': '3.8.0 (build 3.8.0-16.0.dev)',
        'devToolsVersion': '2.42.0',
      };

      final info = FlutterVersionInfo.fromJson(json);
      expect(info.frameworkVersion, '3.49.0-1.0.pre');
      expect(info.frameworkRevision, '1234567890abcdef');
      expect(info.formattedFrameworkVersion, '3.49.0-1.0.pre (1234567)');
      expect(info.engineRevision, 'fedcba0987654321');
      expect(info.dartSdkVersion, '3.8.0');
    });

    test('handles missing or empty fields correctly', () {
      final json = <String, dynamic>{};

      final info = FlutterVersionInfo.fromJson(json);
      expect(info.frameworkVersion, '');
      expect(info.frameworkRevision, '');
      expect(info.formattedFrameworkVersion, '');
      expect(info.engineRevision, '');
      expect(info.dartSdkVersion, '');
    });
  });
}
