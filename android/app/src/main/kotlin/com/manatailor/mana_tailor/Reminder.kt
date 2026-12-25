package com.manatailor.mana_tailor

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * One alarm a day. The app writes down in advance what each day's reminder
 * says, so the alarm needs neither the database nor Flutter.
 */
object Reminder {
    private const val PREFS = "reminder"
    private const val CHANNEL = "morning"
    private const val NOTE_ID = 1
    const val EXTRA_TAP = "openedByReminder"

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun plan(context: Context, on: Boolean, minute: Int, days: Map<String, List<String>>) {
        val json = JSONObject()
        for ((date, note) in days) json.put(date, JSONArray(note))
        prefs(context).edit().putBoolean("on", on).putInt("minute", minute)
            .putString("days", json.toString()).apply()
        setAlarm(context)
    }

    private fun atReminderTime(context: Context, day: Calendar): Calendar {
        val minute = prefs(context).getInt("minute", 0)
        return (day.clone() as Calendar).apply {
            set(Calendar.HOUR_OF_DAY, minute / 60)
            set(Calendar.MINUTE, minute % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }
    }

    /** Sets the alarm for the next reminder time, today or tomorrow. */
    fun setAlarm(context: Context) {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val fire = PendingIntent.getBroadcast(
            context, 0, Intent(context, ReminderReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        alarms.cancel(fire)
        if (!prefs(context).getBoolean("on", false)) return
        val now = Calendar.getInstance()
        val next = atReminderTime(context, now)
        if (!next.after(now)) next.add(Calendar.DAY_OF_YEAR, 1)
        // Needs no special permission. The phone may be a few minutes late.
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, fire)
    }

    /** Shows today's reminder, once a day, if its time has come. */
    fun showIfDue(context: Context) {
        val prefs = prefs(context)
        if (!prefs.getBoolean("on", false)) return
        val now = Calendar.getInstance()
        if (now.before(atReminderTime(context, now))) return
        val today = String.format(
            Locale.US, "%04d-%02d-%02d", now.get(Calendar.YEAR),
            now.get(Calendar.MONTH) + 1, now.get(Calendar.DAY_OF_MONTH),
        )
        if (prefs.getString("shown", null) == today) return
        val note = JSONObject(prefs.getString("days", "{}")!!).optJSONArray(today) ?: return
        if (!allowed(context)) return
        prefs.edit().putString("shown", today).apply()

        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL, context.getString(R.string.reminder_channel),
                    NotificationManager.IMPORTANCE_HIGH,
                )
            )
        }
        val open = PendingIntent.getActivity(
            context, 0,
            Intent(context, MainActivity::class.java).putExtra(EXTRA_TAP, true)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        manager.notify(
            NOTE_ID,
            NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_reminder)
                .setColor(0xFF6E1230.toInt())
                .setContentTitle(note.getString(0))
                .setContentText(note.getString(1).lineSequence().first())
                .setStyle(NotificationCompat.BigTextStyle().bigText(note.getString(1)))
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .setContentIntent(open)
                .build(),
        )
    }

    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) return false
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) return false
        if (Build.VERSION.SDK_INT < 26) return true
        val channel = context.getSystemService(NotificationManager::class.java)
            .getNotificationChannel(CHANNEL)
        return channel?.importance != NotificationManager.IMPORTANCE_NONE
    }
}

/** The daily alarm, and the moments when Android forgets alarms. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // After a clock change the time may already have passed: showing it
        // late is better than not at all.
        try {
            Reminder.showIfDue(context)
        } finally {
            Reminder.setAlarm(context)
        }
    }
}

class ReminderBridge(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "mana_tailor/reminder")

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "plan" -> {
                Reminder.plan(
                    activity.applicationContext,
                    call.argument<Boolean>("on")!!,
                    call.argument<Int>("minute")!!,
                    call.argument<Map<String, List<String>>>("days")!!,
                )
                result.success(null)
            }
            "allowed" -> result.success(Reminder.allowed(activity))
            "openedByTap" -> {
                val intent = activity.intent
                // Reopening from the recent-apps list repeats the old intent.
                val fresh = intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
                result.success(fresh && intent.getBooleanExtra(Reminder.EXTRA_TAP, false))
                intent.removeExtra(Reminder.EXTRA_TAP)
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)
}
