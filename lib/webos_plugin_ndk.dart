// Copyright (c) 2026 LG Electronics, Inc. All rights reserved.
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pub_semver/pub_semver.dart';

/// Warnings for webOS plugins whose `supportedNdk` does not allow the webOS
/// NDK in use.
///
/// A plugin declares `supportedNdk` in `flutter.plugin.platforms.webos` of its
/// pubspec.yaml as a version constraint, e.g. ">=11.4.0". Several ranges can be
/// joined with "||" to allow any of them, e.g. ">=11.4.0 <12.0.0 || >=12.1.0".
/// [supportedNdk] maps plugin names to that value; plugins without the key are
/// not checked.
/// [ndkVersion] is WEBOS_NDK_VERSION; when it is empty or not a version,
/// nothing is checked. Pre-release NDKs follow pub_semver: ">=11.4.0" does not
/// allow 11.4.0-pre.1, ">=11.4.0-pre.1" does.
List<String> pluginNdkWarnings(Map<String, String> supportedNdk, String ndkVersion) {
  final String installed = ndkVersion.trim();
  final Version ndk;
  try {
    ndk = Version.parse(installed);
  } on FormatException {
    return const <String>[];
  }

  final warnings = <String>[];
  final unsupported = <String>[];
  for (final String name in supportedNdk.keys.toList()..sort()) {
    final String value = supportedNdk[name]!.trim();
    final VersionConstraint constraint;
    try {
      constraint = parseSupportedNdk(value);
    } on FormatException {
      warnings.add('Warning: Ignored an invalid supportedNdk value in $name ("$value"): '
          'expected a version constraint such as ">=11.4.0" or ">=11.4.0 <12.0.0 || >=12.1.0".');
      continue;
    }
    if (!constraint.allows(ndk)) {
      unsupported.add('  - $name supports webOS NDK $value');
    }
  }
  if (unsupported.isNotEmpty) {
    warnings.add(<String>[
      'Warning: Some plugins do not support the webOS NDK in use ($installed):',
      ...unsupported,
      'These plugins may not work as expected.',
      'Use a webOS NDK that these plugins support and set WEBOS_FLUTTER_NDK_ENV to it.',
    ].join('\n'));
  }
  return warnings;
}

/// Parses a `supportedNdk` value: one pub_semver version constraint, or
/// several joined with "||" (any of them allows the NDK). Throws a
/// [FormatException] if the value or any part of it is not a constraint.
VersionConstraint parseSupportedNdk(String value) {
  final List<String> parts = value.split('||').map((String part) => part.trim()).toList();
  if (parts.any((String part) => part.isEmpty)) {
    throw FormatException('empty range in supportedNdk', value);
  }
  return VersionConstraint.unionOf(parts.map(VersionConstraint.parse));
}
