

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';


import 'package:firebase_test/firebase_options.dart';



// 여기에 주석을 추가 합니다.
Future<void> main() async {
  // 1. 릴리즈 모드에서는 모든 로그를 출력하지 않도록 설정
  // ReleaseMode 즉 프로로뎍션 환경이면 true
  // Debug, Profile등  개발 환경이면 false를 return
  if (bool.fromEnvironment('dart.vm.product')) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // 2. Flutter 엔진 초기화 (비동기 플러그인 사용을 위한 필수 첫 단계)
  //  runApp()을 호출하기 전, Flutter 엔진과 앱을 연결하는 바인딩이 제대로 초기화되었는지 보장하는 메서드
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(); // 파이어베이스 초기화 필수

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Flutter Demo',
      theme: ThemeData(
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),
      home: const MyHomePage(title: 'Flutter Demo Home Page_billy'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  int _counter = 0;

  @override
  void initState(){
    super.initState();
    _setupFCM();
  }

  void _incrementCounter() {
    setState(() {
      _counter++;
    });
  }

  void _setupFCM() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    print('User granted permission: ${settings.authorizationStatus}');

    // 토큰 발급!
    String? token = await messaging.getToken();
    print("----------------------------------------");
    print("FCM 토큰: $token");
    print("----------------------------------------");

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) {
      print("새로운 토큰: $newToken");
    });
  }



  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(

        backgroundColor: Theme.of(context).colorScheme.inversePrimary,

        title: Text(widget.title),
      ),
      body: Center(

        child: Column(

          mainAxisAlignment: .center,
          children: [
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _incrementCounter,
        tooltip: 'Increment',
        child: const Icon(Icons.add),
      ),
    );
  }
}
