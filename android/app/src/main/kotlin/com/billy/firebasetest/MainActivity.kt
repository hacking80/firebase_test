package com.billy.firebasetest

import io.flutter.embedding.android.FlutterActivity

import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import com.kakao.ad.tracker.KakaoAdTracker
import com.kakao.ad.tracker.sendEvent
import com.kakao.ad.tracker.event.CompleteRegistration
import com.kakao.ad.tracker.event.ViewContent
import com.kakao.ad.tracker.event.Search


class MainActivity: FlutterActivity() {
    private val CHANNEL = "kakao_ad_tracker"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "init" -> {
                    val trackId = call.argument<String>("trackId")
                    if (trackId != null && !KakaoAdTracker.isInitialized) {
                        KakaoAdTracker.init(applicationContext, trackId)
                    }
                    result.success(true)
                }
                "sendCompleteRegistration" -> {
                    val tag = call.argument<String>("tag")
                    val event = CompleteRegistration()
                    if (tag != null) event.tag = tag
                    event.send()
                    result.success(true)
                }
                "sendSearch" -> {
                    val keyword = call.argument<String>("keyword")
                    val tag = call.argument<String>("tag")
                    val event = Search()
                    if (keyword != null) event.search_string = keyword
                    if (tag != null) event.tag = tag
                    event.send()
                    result.success(true)
                }
                "sendViewContent" -> {
                    val tag = call.argument<String>("tag")
                    val event = ViewContent()
                    if (tag != null) event.tag = tag
                    event.send()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }
}