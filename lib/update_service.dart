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
  // 로컬에서도 업데이트 UI를 확인할 수 있게 하는 테스트 옵션입니다.
  // flutter run --dart-define=SIMULATE_UPDATE=true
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
  bool _flexibleUpdateInProgress = false;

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
            : '새 버전이 준비되었습니다.',
        storeUrl: defaultStoreUrl,
        simulated: true,
      );
    }

    final remoteConfig = FirebaseRemoteConfig.instance;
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
        minimumFetchInterval: kDebugMode
            ? const Duration(minutes: 5)
            : const Duration(hours: 1),
      ),
    );

    try {
      await remoteConfig.fetchAndActivate();
    } catch (error) {
      // 네트워크 오류일 때는 마지막 활성 값 또는 위 기본값을 사용합니다.
      debugPrint('Remote Config 가져오기 실패: $error');
    }

    final enabled = remoteConfig.getBool('android_update_enabled');
    final latestVersion = remoteConfig
        .getString('android_latest_version')
        .trim();
    final minimumVersion = remoteConfig
        .getString('android_minimum_version')
        .trim();
    final configuredMessage = remoteConfig
        .getString('android_update_message')
        .trim();
    final configuredStoreUrl = remoteConfig
        .getString('android_store_url')
        .trim();

    var type = UpdateType.none;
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
      message: configuredMessage.isEmpty
          ? '새 버전이 준비되었습니다.'
          : configuredMessage,
      storeUrl: configuredStoreUrl.isEmpty
          ? defaultStoreUrl
          : configuredStoreUrl,
      simulated: false,
    );
  }

  Future<void> checkAndShowDialog(BuildContext context) async {
    if (_dialogIsOpen || _flexibleUpdateInProgress || !Platform.isAndroid) {
      return;
    }

    late final UpdateDecision decision;
    try {
      decision = await _getDecision();
    } catch (error) {
      debugPrint('업데이트 정책 확인 실패: $error');
      return;
    }
    if (!context.mounted || decision.type == UpdateType.none) return;

    _dialogIsOpen = true;
    final forced = decision.type == UpdateType.forced;
    final messenger = ScaffoldMessenger.of(context);

    await showDialog<void>(
      context: context,
      barrierDismissible: !forced,
      builder: (dialogContext) => PopScope(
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
              onPressed: () {
                Navigator.of(dialogContext).pop();
                if (decision.simulated) {
                  messenger.showSnackBar(
                    const SnackBar(
                      content: Text('테스트 모드: 백그라운드 업데이트를 시작했습니다.'),
                    ),
                  );
                  return;
                }
                _startRealUpdate(
                  messenger: messenger,
                  storeUrl: decision.storeUrl,
                  forced: forced,
                );
              },
              child: const Text('업데이트'),
            ),
          ],
        ),
      ),
    );

    _dialogIsOpen = false;
  }

  Future<void> _startRealUpdate({
    required ScaffoldMessengerState messenger,
    required String storeUrl,
    required bool forced,
  }) async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        _showMessage(messenger, '현재 설치 가능한 업데이트가 없습니다.');
        return;
      }

      if (forced) {
        await InAppUpdate.performImmediateUpdate();
        return;
      }

      _flexibleUpdateInProgress = true;
      _showMessage(messenger, '업데이트를 백그라운드에서 다운로드합니다. 앱을 계속 사용할 수 있습니다.');

      final result = await InAppUpdate.startFlexibleUpdate();
      if (result != AppUpdateResult.success) {
        _showMessage(messenger, '업데이트 다운로드를 완료하지 못했습니다. 다시 시도해 주세요.');
        return;
      }

      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('업데이트 다운로드가 완료되었습니다.'),
            duration: const Duration(days: 1),
            action: SnackBarAction(
              label: '재시작하여 적용',
              onPressed: () async {
                try {
                  await InAppUpdate.completeFlexibleUpdate();
                } catch (error) {
                  debugPrint('유연한 업데이트 적용 실패: $error');
                  _showMessage(messenger, '업데이트 적용에 실패했습니다. 다시 시도해 주세요.');
                }
              },
            ),
          ),
        );
    } catch (error) {
      debugPrint('Google Play 인앱 업데이트 실패: $error');
      _showMessage(messenger, '인앱 업데이트를 사용할 수 없어 Google Play를 엽니다.');
      await _openPlayStore(storeUrl);
    } finally {
      _flexibleUpdateInProgress = false;
    }
  }

  void _showMessage(ScaffoldMessengerState messenger, String message) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openPlayStore(String storeUrl) async {
    final uri = Uri.parse(storeUrl);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      throw Exception('Google Play를 열 수 없습니다: $storeUrl');
    }
  }

  int _compareVersions(String left, String right) {
    List<int> parts(String value) {
      final clean = value.split('+').first.split('-').first;
      return clean
          .split('.')
          .map((part) => int.tryParse(part) ?? 0)
          .toList();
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
