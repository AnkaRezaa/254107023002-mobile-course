import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('AndroidManifest menonaktifkan backup dan cleartext', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();

    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(
      manifest,
      contains('android:networkSecurityConfig="@xml/network_security_config"'),
    );
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
  });

  test('network security config menolak cleartext', () {
    final config = File(
      'android/app/src/main/res/xml/network_security_config.xml',
    ).readAsStringSync();

    expect(config, contains('cleartextTrafficPermitted="false"'));
  });

  test('build release memakai minify, shrink, dan signing release', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();

    expect(gradle, contains('isMinifyEnabled = true'));
    expect(gradle, contains('isShrinkResources = true'));
    expect(gradle, contains('signingConfigs.getByName("release")'));
    expect(gradle, contains('proguard-rules.pro'));
  });

  test('MainActivity memakai FLAG_SECURE di build release', () {
    final activity = File(
      'android/app/src/main/kotlin/com/example/campus_notify/MainActivity.kt',
    ).readAsStringSync();

    expect(activity, contains('FLAG_SECURE'));
    expect(activity, contains('BuildConfig.DEBUG'));
  });
}
