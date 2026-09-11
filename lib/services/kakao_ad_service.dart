import 'package:flutter/services.dart';

class KakaoPixelService {
  static const MethodChannel _channel = MethodChannel('kakao_ad_tracker');

  /// 카카오 비즈니스에서 발급받은 Track ID로 초기화
  static Future<void> init(String trackId) async {
    try {
      await _channel.invokeMethod('init', {'trackId': trackId});
    } on PlatformException catch (e) {
      print("KakaoAdTracker Init Failed: ${e.message}");
    }
  }

  /// 회원가입 완료 이벤트 전송
  static Future<void> trackRegistration({String? tag}) async {
    try {
      await _channel.invokeMethod('sendCompleteRegistration', {'tag': tag});
    } on PlatformException catch (e) {
      print("CompleteRegistration Track Failed: ${e.message}");
    }
  }

  /// 검색 이벤트 전송
  static Future<void> trackSearch({required String keyword, String? tag}) async {
    try {
      await _channel.invokeMethod('sendSearch', {
        'keyword': keyword,
        'tag': tag,
      });
    } on PlatformException catch (e) {
      print("Search Track Failed: ${e.message}");
    }
  }

  /// 콘텐츠/상품 상세 조회 이벤트 전송
  static Future<void> trackViewContent({String? tag}) async {
    try {
      await _channel.invokeMethod('sendViewContent', {'tag': tag});
    } on PlatformException catch (e) {
      print("ViewContent Track Failed: ${e.message}");
    }
  }
}