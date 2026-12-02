package com.buildnest.mydailyhadith.daily

import android.annotation.SuppressLint
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.glance.appwidget.updateAll
import androidx.work.CoroutineWorker
import androidx.work.ExistingWorkPolicy
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import androidx.work.workDataOf
import com.buildnest.mydailyhadith.MainActivity
import com.buildnest.mydailyhadith.R
import com.buildnest.mydailyhadith.core.DailyOrder
import com.buildnest.mydailyhadith.core.ReminderText
import com.buildnest.mydailyhadith.core.Settings
import com.buildnest.mydailyhadith.data.AppRepository
import com.buildnest.mydailyhadith.data.contentLanguage
import com.buildnest.mydailyhadith.data.localizedContext
import java.time.LocalDate
import java.time.ZonedDateTime
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.update

internal object DailyJobs {
    const val REMINDER = "com.buildnest.mydailyhadith.REMINDER"
    const val MIDNIGHT = "com.buildnest.mydailyhadith.MIDNIGHT"
    const val MINUTES = "minutes"
    const val DATE = "date"

    val widgetRevision = MutableStateFlow(0)

    private const val identityFlags = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_ONE_SHOT

    fun refresh(context: Context) {
        ensureWidgetAlarm(context)
        if (hasWidgets(context)) {
            WorkManager.getInstance(context).enqueueUniqueWork(
                "mydailyhadith.widgets", ExistingWorkPolicy.REPLACE, OneTimeWorkRequestBuilder<WidgetRefresh>().build(),
            )
        }
    }

    fun ensureWidgetAlarm(context: Context, reset: Boolean = false) {
        if (reset) alarmIntent(context, MIDNIGHT, PendingIntent.FLAG_NO_CREATE)?.cancel()
        if (!hasWidgets(context) || alarmIntent(context, MIDNIGHT, PendingIntent.FLAG_NO_CREATE) != null) return
        val now = ZonedDateTime.now()
        val midnight = now.toLocalDate().plusDays(1).atStartOfDay(now.zone)
        val pending = checkNotNull(alarmIntent(context, MIDNIGHT, PendingIntent.FLAG_UPDATE_CURRENT))
        manager(context).set(AlarmManager.RTC, midnight.toInstant().toEpochMilli(), pending)
    }

    fun ensureReminder(context: Context, settings: Settings) {
        if (settings.reminderEnabled && alarmIntent(context, REMINDER, PendingIntent.FLAG_NO_CREATE) == null) {
            scheduleReminder(context, settings)
        }
    }

    fun scheduleReminder(context: Context, settings: Settings) {
        alarmIntent(context, REMINDER, PendingIntent.FLAG_NO_CREATE)?.let { previous ->
            manager(context).cancel(previous)
            previous.cancel()
        }
        if (!settings.reminderEnabled) {
            NotificationManagerCompat.from(context).cancel(DailyNotification.NOTIFICATION)
            return
        }
        val now = ZonedDateTime.now()
        val minutes = settings.reminderMinutes
        val time = java.time.LocalTime.of(minutes / 60, minutes % 60)
        val today = now.toLocalDate().atTime(time).atZone(now.zone)
        val next = if (today.isAfter(now)) today else now.toLocalDate().plusDays(1).atTime(time).atZone(now.zone)
        val pending = checkNotNull(alarmIntent(context, REMINDER, PendingIntent.FLAG_UPDATE_CURRENT, minutes))
        manager(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.toInstant().toEpochMilli(), pending)
    }

    private fun hasWidgets(context: Context) = AppWidgetManager.getInstance(context)
        .getAppWidgetIds(ComponentName(context, HadithWidgetReceiver::class.java)).isNotEmpty()

    private fun manager(context: Context) = context.getSystemService(AlarmManager::class.java)

    private fun alarmIntent(context: Context, action: String, flags: Int, minutes: Int = 0): PendingIntent? =
        PendingIntent.getBroadcast(
            context, 0, Intent(context, DailyReceiver::class.java).setAction(action).putExtra(MINUTES, minutes),
            flags or identityFlags,
        )
}

class DailyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            DailyJobs.REMINDER -> {
                val minutes = intent.getIntExtra(DailyJobs.MINUTES, -1)
                val settings = AppRepository.get(context).settings.value
                if (!settings.reminderEnabled || settings.reminderMinutes != minutes) return
                DailyJobs.scheduleReminder(context, settings)
                val date = LocalDate.now().toString()
                WorkManager.getInstance(context).enqueueUniqueWork(
                    "mydailyhadith.reminder.$date", ExistingWorkPolicy.KEEP,
                    OneTimeWorkRequestBuilder<DailyNotification>().setInputData(
                        workDataOf(DailyJobs.DATE to date, DailyJobs.MINUTES to minutes),
                    ).build(),
                )
            }
            DailyJobs.MIDNIGHT -> {
                DailyJobs.ensureWidgetAlarm(context, reset = true)
                DailyJobs.refresh(context)
            }
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED,
            Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> {
                DailyJobs.ensureWidgetAlarm(context, reset = true)
                DailyJobs.refresh(context)
                DailyJobs.scheduleReminder(context, AppRepository.get(context).settings.value)
            }
            Intent.ACTION_LOCALE_CHANGED, "android.intent.action.APPLICATION_LOCALE_CHANGED" ->
                DailyJobs.refresh(context)
        }
    }
}

class WidgetRefresh(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        DailyJobs.widgetRevision.update { it + 1 }
        HadithWidget().updateAll(applicationContext)
        DailyJobs.ensureWidgetAlarm(applicationContext)
        return Result.success()
    }
}

class DailyNotification(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    @SuppressLint("MissingPermission")
    override suspend fun doWork(): Result {
        val context = localizedContext(applicationContext)
        val settings = AppRepository.get(context).settings.value
        val notifications = NotificationManagerCompat.from(context)
        if (!settings.reminderEnabled || settings.reminderMinutes != inputData.getInt(DailyJobs.MINUTES, -1) ||
            !notifications.areNotificationsEnabled()
        ) return Result.success()

        val date = LocalDate.now()
        if (date.toString() != inputData.getString(DailyJobs.DATE)) return Result.success()
        val language = contentLanguage(context)
        val data = WidgetData.get(context)
        val order = data.languages.getValue(language).order
        val id = DailyOrder.index(DailyOrder.dayNumber(date), order.size)?.let(order::get) ?: return Result.success()
        val title = data.records.getValue(id).getValue(language).title
        val label = context.getString(R.string.daily_reminder)
        val channel = NotificationChannel(CHANNEL, label, NotificationManager.IMPORTANCE_DEFAULT).apply {
            description = context.getString(R.string.reminder_description)
        }
        notifications.createNotificationChannel(channel)
        val open = PendingIntent.getActivity(
            context, id, MainActivity.readerIntent(context, id), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val builder = NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_notification)
            .setContentTitle(context.getString(R.string.today_s_hadith))
            .setContentIntent(open)
            .setAutoCancel(true)
        ReminderText.body(title)?.let { builder.setContentText(it).setStyle(NotificationCompat.BigTextStyle().bigText(it)) }
        notifications.notify(NOTIFICATION, builder.build())
        return Result.success()
    }

    companion object {
        private const val CHANNEL = "daily-hadith"
        internal const val NOTIFICATION = 1
    }
}
