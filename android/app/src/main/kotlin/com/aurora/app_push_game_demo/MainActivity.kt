package com.aurora.app_push_game_demo

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {

    override fun onCreate(savedInstanceState: Bundle?) {
        rewriteDeeplink(intent)
        super.onCreate(savedInstanceState)
        createNotificationChannels()
    }

    override fun onNewIntent(intent: Intent) {
        rewriteDeeplink(intent)
        super.onNewIntent(intent)
    }

    /**
     * 冷启动（App 被杀后点通知 / 打开 Deeplink）时的初始路由。
     * Flutter 3.50 起会校验启动 Intent 的来源，外部 / 推送 SDK 发来的 Deeplink 冷启动时会被忽略，
     * 只停在首页。这里自己从 Intent 取出路由交给 Flutter（只认本 App 的两个 scheme）。
     * 热启动（前台 / 后台）走 onNewIntent，Flutter 自己处理，不受影响。
     */
    override fun getInitialRoute(): String? {
        val i = intent
        val d = i?.data
        if (i?.action != Intent.ACTION_VIEW || d == null ||
            (d.scheme != "petgame" && d.scheme != "gamedemo")) {
            return super.getInitialRoute()
        }
        val path = d.encodedPath.takeUnless { it.isNullOrEmpty() } ?: "/"
        return if (d.encodedQuery.isNullOrEmpty()) path else "$path?${d.encodedQuery}"
    }

    /**
     * Flutter 只把 Deeplink 的 path + query 当路由名，会丢掉 host：
     * petgame://order/detail?id=1 到 Flutter 只剩 /detail?id=1。
     * 这里把 host 并进 path：改写成 petgame://app/order/detail?id=1 → 路由 /order/detail?id=1。
     */
    private fun rewriteDeeplink(intent: Intent?) {
        val data = intent?.data ?: return
        if (data.scheme != "petgame" || data.host.isNullOrEmpty() || data.host == "app") return
        val path = "/" + data.host + (data.encodedPath ?: "")
        intent.data = data.buildUpon().encodedAuthority("app").encodedPath(path).build()
    }

    /**
     * 按消息类型建通知渠道（Android 8.0+）。推送时 notification.android.channel_id 填这里的 id。
     * 用户可以在系统设置里分别关掉某一类（比如只关营销通知），交易通知不受影响。
     */
    private fun createNotificationChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java) ?: return
        listOf(
            Triple("trade", "交易通知", NotificationManager.IMPORTANCE_HIGH) to "订单支付、钻石到账等",
            Triple("activity", "活动通知", NotificationManager.IMPORTANCE_HIGH) to "活动报名、奖励发放、版本公告",
            Triple("marketing", "营销通知", NotificationManager.IMPORTANCE_DEFAULT) to "召回、礼包、折扣等运营推送",
        ).forEach { (c, desc) ->
            val ch = NotificationChannel(c.first, c.second, c.third)
            ch.description = desc
            nm.createNotificationChannel(ch)
        }
    }
}
