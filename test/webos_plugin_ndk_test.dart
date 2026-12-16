// Copyright (c) 2026 LG Electronics, Inc. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:file/file.dart';
import 'package:file/memory.dart';
import 'package:flutter_webos/webos_plugin_ndk.dart';
import 'package:flutter_webos/webos_plugins.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('pluginNdkWarnings', () {
    test('no warning when the NDK in use is in range', () {
      expect(pluginNdkWarnings(<String, String>{'webos_navigation': '>=11.4.0'}, '11.4.0'), isEmpty);
      expect(pluginNdkWarnings(<String, String>{'webos_navigation': '>=11.4.0'}, '12.1.0'), isEmpty);
    });

    test('one warning listing the plugins that do not support the NDK', () {
      final List<String> warnings = pluginNdkWarnings(
        <String, String>{'b_plugin': '>=11.4.0', 'a_plugin': '>=12.1.0', 'ok_plugin': '>=11.2.0'},
        '11.2.0',
      );
      expect(warnings, hasLength(1));
      expect(
        warnings.single,
        'Warning: Some plugins do not support the webOS NDK in use (11.2.0):\n'
        '  - a_plugin supports webOS NDK >=12.1.0\n'
        '  - b_plugin supports webOS NDK >=11.4.0\n'
        'These plugins may not work as expected.\n'
        'Use a webOS NDK that these plugins support and set WEBOS_FLUTTER_NDK_ENV to it.',
      );
    });

    test('pre-release NDKs follow pub_semver', () {
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0'}, '11.4.0-pre.1'), hasLength(1));
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0-pre.1'}, '11.4.0-pre.1'), isEmpty);
      expect(pluginNdkWarnings(<String, String>{'p': '11.4.0-pre.1'}, '11.4.0'), hasLength(1));
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0 <12.0.0'}, '12.0.0-pre.1'), hasLength(1));
    });

    test('ranges joined with || allow any of them', () {
      const beta = <String, String>{'beta': '>=11.4.0 <12.0.0 || >=12.1.0'};
      expect(pluginNdkWarnings(beta, '11.4.0'), isEmpty);
      expect(pluginNdkWarnings(beta, '11.4.5'), isEmpty);
      expect(pluginNdkWarnings(beta, '12.1.0'), isEmpty);
      expect(pluginNdkWarnings(beta, '12.2.0'), isEmpty);
      final List<String> warnings = pluginNdkWarnings(beta, '12.0.0');
      expect(warnings, hasLength(1));
      expect(warnings.first, contains('  - beta supports webOS NDK >=11.4.0 <12.0.0 || >=12.1.0'));
      expect(pluginNdkWarnings(beta, '11.2.0'), hasLength(1));
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0<12.0.0||>=12.1.0'}, '12.0.0'), hasLength(1));
    });

    test('a value with an invalid or empty || part is reported', () {
      for (final value in <String>['>=11.4.0 || x', '>=11.4.0 ||', '|| >=12.1.0', '>=11.4.0 |||| >=12.1.0']) {
        final List<String> warnings = pluginNdkWarnings(<String, String>{'bad': value}, '11.4.0');
        expect(warnings, hasLength(1), reason: value);
        expect(warnings.first, contains('Ignored an invalid supportedNdk value in bad'), reason: value);
      }
    });

    test('an invalid value is reported and the other plugins are still checked', () {
      final List<String> warnings =
          pluginNdkWarnings(<String, String>{'bad': '>=11.4"x', 'good': '>=12.0.0'}, '11.4.0');
      expect(warnings, hasLength(2));
      expect(warnings.first, contains('Ignored an invalid supportedNdk value in bad (">=11.4"x")'));
      expect(warnings.last, contains('  - good supports webOS NDK >=12.0.0'));
    });

    test('nothing is checked when the NDK version is unknown', () {
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0', 'bad': 'x'}, ''), isEmpty);
      expect(pluginNdkWarnings(<String, String>{'p': '>=11.4.0'}, 'dev'), isEmpty);
    });

    test('nothing is checked without declared plugins', () {
      expect(pluginNdkWarnings(<String, String>{}, '11.2.0'), isEmpty);
    });
  });

  group('WebosPlugin.fromYaml', () {
    final Directory directory = MemoryFileSystem.test().directory('/plugin/webos');

    test('reads supportedNdk', () {
      final plugin = WebosPlugin.fromYaml('p', directory,
          loadYaml('dartPluginClass: P\nsupportedNdk: ">=11.4.0"') as YamlMap, <String>[]);
      expect(plugin.supportedNdk, '>=11.4.0');
    });

    test('supportedNdk is optional', () {
      final plugin =
          WebosPlugin.fromYaml('p', directory, loadYaml('dartPluginClass: P') as YamlMap, <String>[]);
      expect(plugin.supportedNdk, isNull);
    });

    test('a section with only supportedNdk is valid and registers nothing', () {
      final yaml = loadYaml('supportedNdk: ">=12.1.0"') as YamlMap;
      expect(WebosPlugin.validate(yaml), isTrue);
      final plugin = WebosPlugin.fromYaml('p', directory, yaml, <String>[]);
      expect(plugin.supportedNdk, '>=12.1.0');
      expect(plugin.hasMethodChannel(), isFalse);
      expect(plugin.hasDart(), isFalse);
      expect(plugin.hasFfi(), isFalse);
      expect(pluginNdkWarnings(<String, String>{'p': plugin.supportedNdk!}, '11.4.0'), hasLength(1));
    });

    test('a section with no keys is still invalid', () {
      expect(WebosPlugin.validate(loadYaml('{}') as YamlMap), isFalse);
    });
  });
}
