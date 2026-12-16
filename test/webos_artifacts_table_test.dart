// Copyright (c) 2026 LG Electronics, Inc. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_tools/src/base/common.dart';
import 'package:flutter_webos/webos_artifacts_table.dart';
import 'package:test/test.dart';

const _engine344 = '6b182d2c7585eba26d4edce0f97630effd256c33';
const _engine338 = 'c6f67dede3d4aa1aa7a69dd56a3494a5cde6cc80';

Map<String, Object?> _row(String tag, String engine, int build, List<String> ndk) => <String, Object?>{
      'tag': tag,
      'engine': engine,
      'flutter': '3.44.9',
      'platform': 'webos26',
      'mr': 4,
      'build': build,
      'ndk': ndk,
    };

Map<String, Object?> _table(List<Object?> rows, {Object? schema = 1}) =>
    <String, Object?>{'schema': schema, 'artifacts': rows};

Matcher _toolExit(String text) => throwsA(isA<ToolExit>().having((e) => e.message, 'message', contains(text)));

void main() {
  group('ndkMajorMinor', () {
    test('reads major.minor', () {
      expect(ndkMajorMinor('11.4.0'), '11.4');
      expect(ndkMajorMinor('11.4.0-pre.1'), '11.4');
      expect(ndkMajorMinor(' 12.10.3 '), '12.10');
    });
    test('null for other values', () {
      expect(ndkMajorMinor(''), isNull);
      expect(ndkMajorMinor('11.4'), isNull);
      expect(ndkMajorMinor('webos26'), isNull);
    });
  });

  group('selectArtifactsTag', () {
    final Map<String, Object?> table = _table(<Object?>[
      _row('6b182d2c75-11.4-1', _engine344, 1, <String>['11.4.0-pre.1']),
      _row('6b182d2c75-11.4-2', _engine344, 2, <String>['11.4.0']),
      _row('6b182d2c75-11.5-1', _engine344, 1, <String>['11.5.0']),
      _row('c6f67dede3-webos26-2', _engine338, 2, <String>['11.2.0']),
    ]);

    test('picks the largest build of the engine and NDK line', () {
      expect(selectArtifactsTag(table, _engine344, '11.4'), '6b182d2c75-11.4-2');
      expect(selectArtifactsTag(table, _engine344, '11.5'), '6b182d2c75-11.5-1');
    });
    test('old-style tags are selected the same way', () {
      expect(selectArtifactsTag(table, _engine338, '11.2'), 'c6f67dede3-webos26-2');
    });
    test('no row for the NDK line lists the available lines', () {
      expect(() => selectArtifactsTag(table, _engine344, '11.3'), _toolExit('available for NDK 11.4, 11.5'));
    });
    test('no row for the engine', () {
      expect(() => selectArtifactsTag(table, 'f' * 40, '11.4'), _toolExit('No webOS artifacts for engine ffffffffff'));
    });
    test('unknown schema asks to update the SDK', () {
      expect(() => selectArtifactsTag(_table(<Object?>[], schema: 2), _engine344, '11.4'),
          _toolExit('Update the flutter-webos SDK'));
    });
    test('not a table', () {
      expect(() => selectArtifactsTag(<Object?>[], _engine344, '11.4'), _toolExit('not a webOS artifacts version table'));
      expect(() => selectArtifactsTag(<String, Object?>{'schema': 1}, _engine344, '11.4'), _toolExit('no "artifacts" list'));
    });
    test('skips malformed rows', () {
      final Map<String, Object?> t = _table(<Object?>[
        'x',
        <String, Object?>{'tag': 'a', 'engine': _engine344, 'build': '3', 'ndk': <String>['11.4.0']},
        _row('6b182d2c75-11.4-1', _engine344, 1, <String>['11.4.0']),
      ]);
      expect(selectArtifactsTag(t, _engine344, '11.4'), '6b182d2c75-11.4-1');
    });
  });

  group('selectArtifactsRelease', () {
    test('returns the tested NDK list of the picked row', () {
      final Map<String, Object?> t = _table(<Object?>[
        _row('6b182d2c75-11.4-1', _engine344, 1, <String>['11.4.0-pre.1']),
        _row('6b182d2c75-11.4-2', _engine344, 2, <String>['11.4.0', '11.4.1']),
      ]);
      final ArtifactsRelease r = selectArtifactsRelease(t, _engine344, '11.4');
      expect(r.tag, '6b182d2c75-11.4-2');
      expect(r.ndk, <String>['11.4.0', '11.4.1']);
    });
  });

  group('compareNdkVersions', () {
    test('orders numbers and puts a pre-release before its release', () {
      final v = <String>['11.4.1', '11.4.0', '11.10.0', '11.4.0-pre.1']..sort(compareNdkVersions);
      expect(v, <String>['11.4.0-pre.1', '11.4.0', '11.4.1', '11.10.0']);
    });
  });

  group('ndkMismatchWarning', () {
    const release = ArtifactsRelease('6b182d2c75-11.4-2', <String>['11.4.0', '11.4.1']);
    test('no warning for a tested NDK', () {
      expect(ndkMismatchWarning('11.4.0', release), isNull);
      expect(ndkMismatchWarning(' 11.4.1 ', release), isNull);
    });
    test('warns for an untested NDK of the same line and recommends the highest', () {
      final String? w = ndkMismatchWarning('11.4.0-pre.1', release);
      expect(w, contains('The webOS NDK in use (11.4.0-pre.1) is not a supported NDK version'));
      expect(w, contains('webOS artifacts 6b182d2c75-11.4-2 (supported NDK versions: 11.4.1, 11.4.0).'));
      expect(w, contains('Install webOS NDK 11.4.1 (recommended)'));
    });
    test('no warning when the row has no NDK list', () {
      expect(ndkMismatchWarning('11.4.0', const ArtifactsRelease('t', <String>[])), isNull);
    });
  });

  group('isStampForLine', () {
    test('same engine and NDK line', () {
      expect(isStampForLine('6b182d2c75-11.4-1', _engine344, '11.4'), isTrue);
      expect(isStampForLine('6b182d2c75-11.4-12', _engine344, '11.4'), isTrue);
      expect(isStampForLine('6b182d2c75-11.4-local', _engine344, '11.4'), isTrue);
    });
    test('needs a new download', () {
      expect(isStampForLine(null, _engine344, '11.4'), isFalse);
      expect(isStampForLine(_engine344, _engine344, '11.4'), isFalse); // stamp of older SDKs
      expect(isStampForLine('6b182d2c75-11.5-1', _engine344, '11.4'), isFalse);
      expect(isStampForLine('c6f67dede3-11.4-1', _engine344, '11.4'), isFalse);
      expect(isStampForLine('6b182d2c75-11.4-', _engine344, '11.4'), isFalse);
      expect(isStampForLine('6b182d2c75-11.4-?', _engine344, '11.4'), isFalse);
    });
  });
}
