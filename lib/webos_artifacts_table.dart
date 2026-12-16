// Copyright (c) 2026 LG Electronics, Inc. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Helpers for the webOS artifacts version table (versions.json).
///
/// The table lists the engine artifacts releases. Each row has a `tag`
/// (`<engine hash 10>-<NDK major.minor>-<build>`, e.g. `6b182d2c75-11.4-1`),
/// the full upstream `engine` hash (= bin/internal/engine.version), and the
/// `ndk` versions it is used with. The SDK picks the row with its engine hash
/// and the NDK major.minor of the active NDK, with the largest `build`.
library;

import 'package:flutter_tools/src/base/common.dart';

/// The table format this SDK understands.
const int kArtifactsTableSchema = 1;

final RegExp _ndkVersion = RegExp(r'^(\d+)\.(\d+)\.(\d+)(-[0-9A-Za-z.]+)?$');

/// Returns `<major>.<minor>` of an NDK version (`11.4.0-pre.1` -> `11.4`),
/// or null if [ndkVersion] is not an NDK version.
String? ndkMajorMinor(String ndkVersion) {
  final RegExpMatch? m = _ndkVersion.firstMatch(ndkVersion.trim());
  return m == null ? null : '${int.parse(m[1]!)}.${int.parse(m[2]!)}';
}

/// A row picked from the table: its [tag] and the NDK versions it was tested
/// with ([ndk], as written in the table).
class ArtifactsRelease {
  const ArtifactsRelease(this.tag, this.ndk);

  final String tag;
  final List<String> ndk;
}

/// Picks the artifacts tag for [engine] (40-char hash) and [ndkLine]
/// (`<major>.<minor>`) from a decoded versions.json [table].
///
/// Throws a tool exit with a readable message if the table cannot be used or
/// has no matching row.
String selectArtifactsTag(Object? table, String engine, String ndkLine, {String source = 'versions.json'}) =>
    selectArtifactsRelease(table, engine, ndkLine, source: source).tag;

/// Same as [selectArtifactsTag], and also returns the tested NDK versions.
ArtifactsRelease selectArtifactsRelease(Object? table, String engine, String ndkLine,
    {String source = 'versions.json'}) {
  if (table is! Map<String, Object?>) {
    throwToolExit('$source is not a webOS artifacts version table.');
  }
  final Object? schema = table['schema'];
  if (schema != kArtifactsTableSchema) {
    throwToolExit(
      '$source has schema $schema, but this flutter-webos SDK reads schema '
      '$kArtifactsTableSchema. Update the flutter-webos SDK.',
    );
  }
  final Object? rows = table['artifacts'];
  if (rows is! List<Object?>) {
    throwToolExit('$source has no "artifacts" list.');
  }

  String? bestTag;
  var bestNdk = <String>[];
  var bestBuild = 0;
  final otherLines = <String>{};
  for (final Object? row in rows) {
    if (row is! Map<String, Object?>) {
      continue;
    }
    final Object? tag = row['tag'];
    final Object? build = row['build'];
    final Object? ndk = row['ndk'];
    if (row['engine'] != engine || tag is! String || build is! int || ndk is! List<Object?> || ndk.isEmpty) {
      continue;
    }
    final String? line = ndkMajorMinor('${ndk.first}');
    if (line == null) {
      continue;
    }
    if (line != ndkLine) {
      otherLines.add(line);
      continue;
    }
    if (build > bestBuild) {
      bestBuild = build;
      bestTag = tag;
      bestNdk = <String>[for (final Object? v in ndk) '$v'];
    }
  }

  if (bestTag != null) {
    return ArtifactsRelease(bestTag, bestNdk);
  }
  final String shortEngine = engine.length > 10 ? engine.substring(0, 10) : engine;
  if (otherLines.isEmpty) {
    throwToolExit(
      'No webOS artifacts for engine $shortEngine in $source. '
      'This flutter-webos SDK version may not be released yet.',
    );
  }
  throwToolExit(
    'No webOS artifacts for engine $shortEngine with NDK $ndkLine in $source.\n'
    'Artifacts of this SDK are available for NDK ${(otherLines.toList()..sort()).join(', ')}. '
    'Install a matching webOS NDK and set WEBOS_FLUTTER_NDK_ENV.',
  );
}

/// Sort key for NDK versions: a pre-release (11.4.0-pre.1) comes before its
/// release (11.4.0).
int compareNdkVersions(String a, String b) {
  final RegExpMatch? ma = _ndkVersion.firstMatch(a.trim());
  final RegExpMatch? mb = _ndkVersion.firstMatch(b.trim());
  if (ma == null || mb == null) {
    return a.compareTo(b);
  }
  for (var i = 1; i <= 3; i++) {
    final int c = int.parse(ma[i]!).compareTo(int.parse(mb[i]!));
    if (c != 0) {
      return c;
    }
  }
  final String? pa = ma[4];
  final String? pb = mb[4];
  if (pa == null || pb == null) {
    return pa == null ? (pb == null ? 0 : 1) : -1;
  }
  return pa.compareTo(pb);
}

/// A warning if the installed NDK ([installedNdk], WEBOS_NDK_VERSION) is not
/// one of the NDK versions the picked [release] was tested with; null if it is.
String? ndkMismatchWarning(String installedNdk, ArtifactsRelease release) {
  final String installed = installedNdk.trim();
  if (release.ndk.isEmpty || release.ndk.contains(installed)) {
    return null;
  }
  final tested = List<String>.of(release.ndk)..sort(compareNdkVersions);
  return 'Warning: The webOS NDK in use ($installed) is not a supported NDK version for the downloaded\n'
      'webOS artifacts ${release.tag} (supported NDK versions: ${tested.reversed.join(', ')}).\n'
      'The artifacts were tested only with the supported NDK versions, so building or running apps may fail.\n'
      'Install webOS NDK ${tested.last} (recommended), set WEBOS_FLUTTER_NDK_ENV to it, '
      'and run "flutter-webos precache -f".';
}

/// Whether a stamped artifacts [tag] was taken for [engine] and [ndkLine].
///
/// Used to decide, without reading the table, if the cached artifacts can be
/// kept: a different engine or NDK major.minor needs new artifacts. A newer
/// build of the same line is only picked up by `flutter-webos precache -f`.
bool isStampForLine(String? tag, String engine, String ndkLine) {
  if (tag == null || engine.length < 10) {
    return false;
  }
  final prefix = '${engine.substring(0, 10)}-$ndkLine-';
  if (!tag.startsWith(prefix)) {
    return false;
  }
  final String rest = tag.substring(prefix.length);
  return rest == kLocalArtifactsBuild || RegExp(r'^\d+$').hasMatch(rest);
}

/// Build part of the stamp when artifacts come from WEBOS_ENGINE_LOCAL_PATH.
const String kLocalArtifactsBuild = 'local';
