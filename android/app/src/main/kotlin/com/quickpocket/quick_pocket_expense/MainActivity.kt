package com.quickpocket.quick_pocket_expense

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.os.Build
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var voice: MethodChannel.Result? = null
    private var permission: MethodChannel.Result? = null
    private var locale = "en-US"

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "quickpocket/android")
            .setMethodCallHandler { call, reply ->
                val alerts = Alerts(this)
                try {
                    when (call.method) {
                        "voice" -> {
                            if (voice != null) return@setMethodCallHandler reply.error("busy", null, null)
                            voice = reply
                            locale = when (call.arguments) {
                                "en-US" -> "en-US"
                                "ar-EG" -> "ar-EG"
                                "ar-SA" -> "ar-SA"
                                else -> throw IllegalArgumentException("Unsupported speech locale")
                            }
                            if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED)
                                listen()
                            else requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 721)
                        }
                        "allowed" -> reply.success(alerts.allowed())
                        "permit" -> {
                            if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                                if (permission != null) return@setMethodCallHandler reply.success(false)
                                permission = reply
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 722)
                            } else reply.success(alerts.allowed())
                        }
                        "clear" -> { alerts.clear(); reply.success(null) }
                        "dismiss" -> { alerts.manager.cancelAll(); reply.success(null) }
                        "show" -> {
                            alerts.post(call.argument<String>("id")!!,call.argument<String>("body")!!)
                            reply.success(null)
                        }
                        "schedule" -> {
                            alerts.schedule(call.argument<Number>("when")!!.toLong(),call.argument<String>("body")!!)
                            reply.success(null)
                        }
                        else -> reply.notImplemented()
                    }
                } catch (e: Exception) {
                    if (voice === reply) voice = null
                    if (permission === reply) permission = null
                    reply.error("unavailable", null, null)
                }
            }
    }

    private fun listen() {
        try {
            val request = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                .putExtra(RecognizerIntent.EXTRA_LANGUAGE, locale)
                .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            // Arabic callers explicitly consent to provider-assisted recognition.
            if (locale == "en-US") request.putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
            startActivityForResult(request, 723)
        } catch (e: Exception) {
            voice?.error("unavailable", null, null)
            voice = null
        }
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        when (code) {
            721 -> if (results.firstOrNull() == PackageManager.PERMISSION_GRANTED) listen() else {
                voice?.error("denied", null, null)
                voice = null
            }
            722 -> {
                permission?.success(Alerts(this).allowed())
                permission = null
            }
        }
    }

    override fun onActivityResult(code: Int, status: Int, data: Intent?) {
        super.onActivityResult(code, status, data)
        if (code == 723) {
            val text = if (status == RESULT_OK) data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull() else null
            when {
                status == RESULT_CANCELED -> voice?.success(null)
                status != RESULT_OK || text.isNullOrBlank() -> voice?.error("recognition", null, null)
                else -> voice?.success(text)
            }
            voice = null
        }
    }
}

class Alerts(private val context: Context) {
    val manager = context.getSystemService(NotificationManager::class.java)
    private val alarms = context.getSystemService(AlarmManager::class.java)
    private val channel = "expenses"
    fun allowed(): Boolean {
        if (!manager.areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT >= 26 && manager.getNotificationChannel(channel)?.importance == NotificationManager.IMPORTANCE_NONE) return false
        return true
    }
    fun post(id: String, body: String) {
        if (!allowed()) return
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(channel, "Quick Pocket Expense", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, channel)
        } else Notification.Builder(context)
        val open = PendingIntent.getActivity(context, 0, Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP), PendingIntent.FLAG_IMMUTABLE)
        manager.notify(id, 1, builder.setSmallIcon(R.drawable.ic_expense_alert)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            .setContentTitle("Quick Pocket Expense").setContentText(body)
            .setContentIntent(open).setOnlyAlertOnce(true).setAutoCancel(true).build())
    }
    private fun weekly(body: String) = PendingIntent.getBroadcast(context, 724,
        Intent(context, WeeklyReceiver::class.java).putExtra("summary", body),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
    fun schedule(time: Long, body: String) {
        if (allowed()) alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,time,weekly(body))
    }
    fun clear() {
        alarms.cancel(weekly(""))
        manager.cancelAll()
    }
}

class WeeklyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val summary = intent.getStringExtra("summary") ?: return
        if (summary.isNotEmpty()) Alerts(context).post("weekly",summary)
    }
}
