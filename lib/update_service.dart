import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

enum UpdateType { none, optional, forced }

class UpdateDecision {
  const UpdateDecision({
    required this.type,
    required this.currentVersion,
    required this.latestVersion,
    required this.message,
    required this.storeUrl,
    required this.simulated,
  });

  final UpdateType type;
  final String currentVersion;
  final String latestVersion;
  final String message;
  final String storeUrl;
  final bool simulated;
}

class AppUpdateService {
  // 로컬에서 Play 업데이트 UI를 시험하기 위한 값입니다.
  // flutter run --dart-define=SIMULATE_UPDATE=true ... 로 활성화합니다.
  static const bool _simulateUpdate = bool.fromEnvironment(
    'SIMULATE_UPDATE',
    defaultValue: false,
  );
  static const bool _simulateForceUpdate = bool.fromEnvironment(
    'SIMULATE_FORCE_UPDATE',
    defaultValue: false,
  );
  static const String _simulatedCurrentVersion = String.fromEnvironment(
    'SIMULATED_CURRENT_VERSION',
  );
  static const String _simulatedLatestVersion = String.fromEnvironment(
    'SIMULATED_LATEST_VERSION',
    defaultValue: '1.1.0',
  );

  bool _dialogIsOpen = false;

  Future<UpdateDecision> _getDecision() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final packageName = packageInfo.packageName;
    final defaultStoreUrl =
        'https://play.google.com/store/apps/details?id=$packageName';

    if (_simulateUpdate) {
      final current = _simulatedCurrentVersion.isEmpty
          ? packageInfo.version
          : _simulatedCurrentVersion;

      return UpdateDecision(
        type: _simulateForceUpdate ? UpdateType.forced : UpdateType.optional,
        currentVersion: current,
        latestVersion: _simulatedLatestVersion,
        message: _simulateForceUpdate
            ? '계속 사용하려면 최신 버전으로 업데이트해야 합니다.'
            : '새 버전이 준비되었습니다. 지금 업데이트하시겠습니까?',
        storeUrl: defaultStoreUrl,
        simulated: true,
      );
    }

    final remoteConfig = FirebaseRemoteConfig.instance;

    debugPrint("[LOG_remoteConfig]= $remoteConfig");



    // Firebase에 연결할 수 없는 경우에도 앱이 정상 실행되도록 기본값을 둡니다.
    await remoteConfig.setDefaults({
      'android_update_enabled': true,
      'android_latest_version': packageInfo.version,
      'android_minimum_version': packageInfo.version,
      'android_update_message': '새 버전이 준비되었습니다.',
      'android_store_url': defaultStoreUrl,
    });

    await remoteConfig.setConfigSettings(
      RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        // 개발 중에는 자주 가져오고, 출시 앱은 서버 부하를 줄입니다.
        minimumFetchInterval: kDebugMode
            ? const Duration(minutes: 5)
            : const Duration(hours: 1),
      ),
    );

    try {
      await remoteConfig.fetchAndActivate();
    } catch (error) {
      // 네트워크 오류가 나면 마지막 활성 값 또는 위 기본값을 사용합니다.
      debugPrint('Remote Config 가져오기 실패: $error');
    }
    print(FirebaseRemoteConfig.instance.getAll().map((k, v) => MapEntry(k, v.asString())));

    final enabled = remoteConfig.getBool('android_update_enabled');
    final latestVersion = remoteConfig
        .getString('android_latest_version')
        .trim();
    final minimumVersion = remoteConfig
        .getString('android_minimum_version')
        .trim();
    final message = remoteConfig.getString('android_update_message').trim();
    final configuredStoreUrl = remoteConfig
        .getString('android_store_url')
        .trim();
    final storeUrl = configuredStoreUrl.isEmpty
        ? defaultStoreUrl
        : configuredStoreUrl;

    UpdateType type = UpdateType.none;
    if (enabled && _compareVersions(packageInfo.version, minimumVersion) < 0) {
      type = UpdateType.forced;
    } else if (enabled &&
        _compareVersions(packageInfo.version, latestVersion) < 0) {
      type = UpdateType.optional;
    }

    return UpdateDecision(
      type: type,
      currentVersion: packageInfo.version,
      latestVersion: latestVersion,
      message: message.isEmpty ? '새 버전이 준비되었습니다.' : message,
      storeUrl: storeUrl,
      simulated: false,
    );
  }

  Future<void> checkAndShowDialog(BuildContext context) async {
    if (_dialogIsOpen || !Platform.isAndroid) return;

    late final UpdateDecision decision;
    try {
      decision = await _getDecision();
    } catch (error) {
      // 업데이트 확인 문제 때문에 앱의 나머지 기능까지 막지 않습니다.
      debugPrint('업데이트 정책 확인 실패: $error');
      return;
    }
    if (!context.mounted || decision.type == UpdateType.none) return;

    _dialogIsOpen = true;
    final forced = decision.type == UpdateType.forced;

    await showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (dialogContext) {
        return PopScope(
          canPop: !forced,
          child: AlertDialog(
            title: Text(forced ? '필수 업데이트' : '업데이트 안내'),
            content: Text(
              '${decision.message}\n\n'
              '현재 버전: ${decision.currentVersion}\n'
              '최신 버전: ${decision.latestVersion}',
            ),
            actions: [
              if (!forced)
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('나중에'),
                ),
              FilledButton(
                onPressed: () async {
                  if (decision.simulated) {
                    Navigator.of(dialogContext).pop();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('로컬 시뮬레이션이므로 실제 설치는 하지 않습니다.'),
                        ),
                      );
                    }
                    return;
                  }

                  await _startRealUpdate(
                    storeUrl: decision.storeUrl,
                    forced: forced,
                  );
                },
                child: const Text('업데이트'),
              ),
            ],
          ),
        );
      },
    );

    _dialogIsOpen = false;
  }

  Future<void> _startRealUpdate({
    required String storeUrl,
    required bool forced,
  }) async {
    try {
      final info = await InAppUpdate.checkForUpdate();

      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        if (forced) {
          await InAppUpdate.performImmediateUpdate();
        } else {
          await InAppUpdate.startFlexibleUpdate();
          await InAppUpdate.completeFlexibleUpdate();
        }
        return;
      }
    } catch (error) {
      // Play 설치본이 아니거나 API를 사용할 수 없으면 스토어로 이동합니다.
      debugPrint('Google Play 앱 내 업데이트 실패: $error');
    }

    await _openPlayStore(storeUrl);
  }

  Future<void> _openPlayStore(String storeUrl) async {
    final uri = Uri.parse(storeUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Google Play를 열 수 없습니다: $storeUrl');
    }
  }

  // 1.10.2, 1.2.0+15 같은 버전을 숫자 단위로 비교합니다.
  // 반환값: left < right이면 음수, 같으면 0, left > right이면 양수입니다.
  int _compareVersions(String left, String right) {
    List<int> parts(String value) {
      final clean = value.split('+').first.split('-').first;
      return clean.split('.').map((part) => int.tryParse(part) ?? 0).toList();
    }

    final a = parts(left);
    final b = parts(right);
    final length = a.length > b.length ? a.length : b.length;

    for (var index = 0; index < length; index++) {
      final aPart = index < a.length ? a[index] : 0;
      final bPart = index < b.length ? b[index] : 0;
      if (aPart != bPart) return aPart.compareTo(bPart);
    }

    return 0;
  }
}
