import 'package:flutter/material.dart';

// firebase 관련
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'firebase_options.dart';


Future<void> main()  async {
  // Flutter 엔진과 네이티브 플랫폼 간의 통신이 가능하도록 바인딩을 초기화하고 보장하는 역할을 한다.
  // Flutter 엔진과 플러그인을 사용하기 전에 바인딩을 초기화합니다.
  WidgetsFlutterBinding.ensureInitialized();

  // 현재 플랫폼(Android/iOS 등)의 Firebase 설정으로 Firebase를 초기화합니다.
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Firebase 초기화가 끝난 뒤 Flutter 앱을 실행합니다.
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static final FirebaseAnalytics analytics = FirebaseAnalytics.instance;

  // This widget is the root of your application.
  @override
  Widget build(BuildContext context) {
    return MaterialApp(

      title: 'FireBase Analytics test',
      theme: ThemeData(
        // 앱의 기본 색상 테마를 생성합니다.
        //  .fromSeed(...)는 ColorScheme.fromSeed(...)의 축약형이고, .center는 MainAxisAlignment.center의 축약형입니다.
        //   이 프로젝트가 Dart 3.12.1을 사용하므로 지원되는 문법입니다
        colorScheme: .fromSeed(seedColor: Colors.deepPurple),
      ),

      // 앱이 시작되면 표시할 첫 화면입니다
      home: const MyHomePage(title: 'FireBase Test Project'),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});

  // This widget is the home page of your application. It is stateful, meaning
  // that it has a State object (defined below) that contains fields that affect
  // how it looks.

  // This class is the configuration for the state. It holds the values (in this
  // case the title) provided by the parent (in this case the App widget) and
  // used by the build method of the State. Fields in a Widget subclass are
  // always marked "final".




  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  // 현재 버튼 클릭 횟수
  int _counter = 0;

  // Firebase Analytics에 사용자 정의 이벤트를 전송합니다.
  Future<void> _sendAnalyticsEvent() async {
    // AI 추천방식
    //await MyApp.analytics.logEvent();
    await FirebaseAnalytics.instance.logEvent(
      // Firebase에 기록되는 이벤트 이름
      name: 'test_button_click_billy2',

      // 이벤트에 함께 저장되는 추가 정보
      parameters: {
        'button_name' : 'analytics_test_billy2',
      },
    );
  }

  void _incrementCounter() {
    setState(() {
      /*
      이 setState 호출은 Flutter 프레임워크에게 이 State(상태)에 변경 사항이 생겼음을 알려주며,
      변경된 값들을 화면에 반영할 수 있도록 아래의 build 메서드를 다시 실행하게 만듭니다.
      만약 setState()를 호출하지 않고 _counter 변수의 값만 변경한다면,
      build 메서드가 다시 호출되지 않으므로 아무런 변화도 일어나지 않는 것처럼 보이게 됩니다
       */
      // This call to setState tells the Flutter framework that something has
      // changed in this State, which causes it to rerun the build method below
      // so that the display can reflect the updated values. If we changed
      // _counter without calling setState(), then the build method would not be
      // called again, and so nothing would appear to happen.
      // 값을 증가시키고 build()를 다시 실행해 화면을 갱신합니다
      _counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    // This method is rerun every time setState is called, for instance as done
    // by the _incrementCounter method above.
    //
    // The Flutter framework has been optimized to make rerunning build methods
    // fast, so that you can just rebuild anything that needs updating rather
    // than having to individually change instances of widgets.
    return Scaffold(
      appBar: AppBar(
        // TRY THIS: Try changing the color here to a specific color (to
        // Colors.amber, perhaps?) and trigger a hot reload to see the AppBar
        // change color while the other colors stay the same.
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        // Here we take the value from the MyHomePage object that was created by
        // the App.build method, and use it to set our appbar title.
        title: Text(widget.title),

      ),
      body: Center(
        // Center is a layout widget. It takes a single child and positions it
        // in the middle of the parent.
        child: Column(
          // Column is also a layout widget. It takes a list of children and
          // arranges them vertically. By default, it sizes itself to fit its
          // children horizontally, and tries to be as tall as its parent.
          //
          // Column has various properties to control how it sizes itself and
          // how it positions its children. Here we use mainAxisAlignment to
          // center the children vertically; the main axis here is the vertical
          // axis because Columns are vertical (the cross axis would be
          // horizontal).
          //
          // TRY THIS: Invoke "debug painting" (choose the "Toggle Debug Paint"
          // action in the IDE, or press "p" in the console), to see the
          // wireframe for each widget.
          mainAxisAlignment: .center,
          children: [
            const Text('You have pushed the button this many times:'),
            Text(
              '$_counter',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            ElevatedButton(
                onPressed: _sendAnalyticsEvent ,
                child: const Text('Analytics 이벤트 전송'),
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
