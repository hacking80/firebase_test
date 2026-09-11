import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:package_info_plus/package_info_plus.dart';

// [업데이트] 관련
import 'firebase_options.dart';
import 'update_service.dart';

// [20260908] KAKAO
import 'services/kakao_ad_service.dart';



// 1. 안드로이드 알림 채널 객체 생성 (중요도: High)
const AndroidNotificationChannel channel = AndroidNotificationChannel(
  'high_importance_channel', // AndroidManifest.xml의 default_notification_channel_id와 일치해야 함
  '고중요 알림', // 사용자 설정 화면에 보일 채널 이름
  description: '화면 상단에 팝업으로 노출되는 알림입니다.',
  importance: Importance.high, // 🔥 화면 팝업 노출의 핵심!
);

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

// 백그라운드 메시지 핸들러 (최상위 함수여야 함)
@pragma('vm:entry-point')
Future _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  print("백그라운드 메시지 수신1: ${message.messageId}");
  print("백그라운드 메시지 수신2: ${message.data}");
}

void main() async {
  // 1) 비동기 플러그인 초기화
  WidgetsFlutterBinding.ensureInitialized();

  // 2) Firebase 초기화
  // await Firebase.initializeApp();

  // [업데이트] 관련
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // 백그라운드 메시지 수신 등록
  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);

  // 3) 안드로이드 로컬 알림 초기화 설정
  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('@mipmap/ic_launcher');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );

  /*
  await flutterLocalNotificationsPlugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse : (NotificationResponse response) {

      }
  );
   */

  // 4) [핵심 ⭐] 안드로이드 OS에 상단 팝업 채널 생성 및 등록
  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()
      ?.createNotificationChannel(channel);

  // 5) iOS/Android 포그라운드 팝업 옵션 활성화
  await FirebaseMessaging.instance.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );


  // KAKAO 발급받은 Track ID 입력
  await KakaoPixelService.init('7022329163200051099');

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State createState() => _MyAppState();
}

class _MyAppState extends State {
  String? _fcmToken;
  String? _appVersion = 'Loading....';
  String? _buildNumber = '';

  // [업데이트]관련
  final AppUpdateService _updateService = AppUpdateService();



  @override
  void initState() {
    super.initState();

    _setupFCM();

    // 앱 버전관련 가져오기.
    getAppVersion();

    // [업데이트] 첫 화면이 그려진 다음 업데이트를 확인합니다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkForUpdate();
    });
  }

  // [업데이트] 관련
  Future<void> _checkForUpdate() async {
    debugPrint("[LOG]_checkForUpdate");

    final appContext = navigatorKey.currentContext;
    if (!mounted || appContext == null) return;
    await _updateService.checkAndShowDialog(appContext);
  }

  Future _setupFCM() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;

    // 1. 알림 권한 요청
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // 2. FCM 디바이스 토큰 출력
    String? token = await messaging.getToken();
    print("🔥 앱 FCM 토큰: $token");

    setState(() {
      _fcmToken = token;
    });

    // 3. 앱이 완전히 "종료된 상태"에서 알림을 클릭해 앱을 연 경우 처리
    RemoteMessage? initialMessage = await messaging.getInitialMessage();
    if (initialMessage != null) {
      print("🚀 앱 종료 상태에서 알림을 눌러 앱이 실행되었습니다.");
      _handleMessageLink(initialMessage);
    }

    // 4. 앱이 "백그라운드 상태"일 때 알림을 클릭해 앱으로 들어온 경우 처리
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _handleMessageLink(message);
    });

    // 5. "포그라운드(앱 화면이 켜져있을 때)" 알림 수신 처리

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      String? link = message.data['link'];
      String title = message.notification?.title ?? '알림';
      String body = message.notification?.body ?? '';

      RemoteNotification? notification = message.notification;
      AndroidNotification? android = message.notification?.android;

      // 포그라운드에서는 SnackBar로 띄우고 버튼을 누르면 링크 이동

      if (navigatorKey.currentContext != null) {
        ScaffoldMessenger.of(navigatorKey.currentContext!).showSnackBar(
          SnackBar(
            content: Text('[$title] $body'),
            duration: const Duration(seconds: 5),
            action: link != null
                ? SnackBarAction(
                    label: '열기',
                    onPressed: () => _handleMessageLink(message),
                  )
                : null,
          ),
        );
      }
    });
  }

  // 전달받은 메시지 안의 link 데이터 처리 공통 함수
  void _handleMessageLink(RemoteMessage message) {
    String? link = message.data['link'];

    if (link == null || link.isEmpty) return;
    print("🔗 FCM에서 수신한 링크: $link");

    // -------------------------------------------------------------
    // [선택 1] 외부 웹 브라우저(Chrome, Safari 등)로 바로 열기
    // -------------------------------------------------------------
    _openExternalBrowser(link);

    // -------------------------------------------------------------
    // [선택 2] 앱 내부 WebView 화면으로 이동하기 (필요 시 주석 해제)
    // -------------------------------------------------------------
    // navigatorKey.currentState?.push(
    //   MaterialPageRoute(builder: (context) => WebViewPage(url: link)),
    // );
  }

  Future<void> getAppVersion() async {
    PackageInfo packageInfo = await PackageInfo.fromPlatform();

    String appName = packageInfo.appName;
    String packageName = packageInfo.packageName;
    String version = packageInfo.version; // pubspec.yaml의 version (예: 1.0.0)
    String buildNumber = packageInfo.buildNumber; // 빌드 번호 (예: 1)

    debugPrint('VersionName: $version');
    debugPrint('buildNumber: $buildNumber');

    //
    setState(() {
      _appVersion = version;
      _buildNumber = buildNumber;
    });

  }



  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey, // GlobalKey 등록으로 화면 이동에 활용
      home: Scaffold(
        appBar: AppBar(title: const Text('BILLY FCM Link-shorebird-01 ')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SelectableText(
                _fcmToken != null ? '$_fcmToken' : '토큰을 가져오는 중입니다...',
                style: const TextStyle(fontSize: 18),
                textAlign: TextAlign.center,
              ),
              Text(
                '버전_shore : $_appVersion',
                style: const TextStyle(fontSize: 20),
              ),
              Text(
                '빌드번호 : $_buildNumber',
                style: const TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const Text('앱이 정상적으로 실행되었습니다.! shoreVersion01'),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _checkForUpdate,
                child: Text('업데이트 다시 확인'),
              ),
            ],
          ),

          /*
          child: SelectableText(
            _fcmToken != null
                ? '$_fcmToken'
                : '토큰을 가져오는 중입니다...',
            style: const TextStyle(fontSize: 18),
            textAlign: TextAlign.center,
          ),

           */
        ),
      ),
    );
  }

  /*
  child: Column(
  mainAxisSize: MainAxisSize.min,
  children: [
  const Text('앱이 정상적으로 실행되었습니다.'),
  const SizedBox(height: 16),
  FilledButton(
  onPressed: _checkForUpdate,
  child: const Text('업데이트 다시 확인'),
  ),
  ],
  ),
  */

  // 외부 브라우저 호출 함수 (url_launcher)
  Future<void> _openExternalBrowser(String urlString) async {

    try{

    } catch(e) {

    }

    final Uri uri = Uri.parse(urlString);
    if (await canLaunchUrl(uri)) {
      await launchUrl(
        uri,
        mode: LaunchMode.externalApplication, // 외부 브라우저 모드
      );
    } else {
      print("❌ 해당 URL을 열 수 없습니다: $urlString");
    }
  }

  /*
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      // 2. FCM 앱 디바이스 토큰 가져오기
      String? token = await messaging.getToken();
      setState(() {
        _fcmToken = token;
      });
      print("=========================================");
      print("🔥 앱 FCM 토큰: $token");
      print("=========================================");

      // 3. 포그라운드(앱 켜져있을 때) 메시지 수신
      FirebaseMessaging.onMessage.listen((RemoteMessage message) {

        print('포그라운드 메시지 수신: ${message.notification?.title}');

        // PHP에서 보낸 link 값 추출
        String? link = message.data['link'];
        print('전달받은 링크 URL: $link');

        // 예: url_launcher 패키지나 WebView 등을 이용해 링크 이동
        if (link != null) {
          // _openUrl(link);
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                '[${message.notification?.title}] ${message.notification?.body}'
            ),
          ),
        );
      });


      // 2. 백그라운드/종료 상태에서 알림을 "클릭해서" 앱이 열렸을 때 처리
      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        String? link = message.data['link'];
        print('알림 클릭으로 앱 열림! 이동할 링크: $link');

        if (link != null) {
          // 해당 페이지로 화면 이동 (Navigator 또는 WebView)
        }
      });

    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        appBar: AppBar(title: const Text('FCM 앱 푸시 테스트')),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: SelectableText(
            _fcmToken != null
                ? '🔑 앱 FCM 토큰:\n\n$_fcmToken'
                : '토큰을 가져오는 중입니다...',
          ),
        ),
      ),
    );
  }
  */
}

// -------------------------------------------------------------
// [앱 내부 웹뷰 화면 클래스 (webview_flutter)]
// -------------------------------------------------------------
class WebViewPage extends StatefulWidget {
  final String url;
  const WebViewPage({super.key, required this.url});

  @override
  State<WebViewPage> createState() => _WebViewPageState();
}

class _WebViewPageState extends State<WebViewPage> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('앱 내 웹뷰')),
      body: WebViewWidget(controller: _controller),
    );
  }
}
