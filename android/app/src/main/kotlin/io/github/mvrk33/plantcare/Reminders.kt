package io.github.mvrk33.plantcare

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.net.Uri
import android.os.Build
import android.provider.Settings
import java.io.File
import java.io.FileOutputStream
import java.util.Calendar
import org.json.JSONArray
import org.json.JSONObject

/**
 * Shows reminders that the open app prepared.
 *
 * What they say is kept in one small file, so that nothing of the app has to run
 * for them.
 *
 * Only the next reminder has an alarm. Alarms may come up to an hour late.
 */
class Reminders(private val context: Context) {
    private class Item(json: JSONObject, moved: JSONObject?) {
        val id = json.getInt("id")
        val minute = json.getInt("minute")
        /** The time that was chosen, or a later one after "Later". */
        val at = maxOf(
            momentOf(json.getString("day"), minute),
            moved?.optLong(id.toString()) ?: 0,
        )
        val face = Face(json)
        /** The first moment at which it is no longer of use. */
        val end = momentOf(json.getString("until"), 24 * 60)
        val title: String = json.getString("title")
        val text: String = json.getString("text")
    }

    private val file = File(context.noBackupFilesDir, "reminders.json")

    /** Left behind when the phone stops the app in the middle of writing. */
    private val temporary = File(file.path + ".tmp")
    private val notifications = context.getSystemService(NotificationManager::class.java)
    private val alarms = context.getSystemService(AlarmManager::class.java)

    /** Replaces everything that was planned. */
    fun replace(plan: String, now: Long = System.currentTimeMillis()) = synchronized(lock) {
        val old = read()
        val oldTexts = texts(old)
        val new = JSONObject(plan)
        new.put(MOVED, old.optJSONObject(MOVED) ?: JSONObject())
        val newTexts = texts(new)
        val shown = ids(old, SHOWN)
        val oldPassed = ids(old, PASSED)
        // What is on the screen but settled, or says something else by now.
        for (id in shown) {
            if (newTexts[id] != oldTexts[id]) notifications.cancel(TAG, id)
        }
        // Their moment had passed before they were planned. The user is in the
        // app right now, so there is nothing to say. One that was planned and is
        // only late still comes. Worked out anew each time, because a later time
        // of day can bring today's reminder back.
        val oldItems = items(old).associateBy { it.id }
        val passed = items(new).filter { item ->
            val before = oldItems[item.id]
            item.at <= now && (before == null || item.id in oldPassed || before.at > now)
        }.map { it.id }
        // The same for one that was shown before the time was moved.
        val done = items(new).filter {
            it.id in shown && (it.at <= now || it.minute == oldItems[it.id]?.minute)
        }.map { it.id }
        new.put(SHOWN, JSONArray(done)).put(PASSED, JSONArray(passed))
        write(new)
        createChannel(new.getString("channel"))
        arm(now)
    }

    fun clear() = synchronized(lock) {
        alarms.cancel(alarm(ACTION_SHOW))
        alarms.cancel(alarm(ACTION_TEST))
        for (shown in notifications.activeNotifications) {
            if (shown.tag == TAG) notifications.cancel(TAG, shown.id)
        }
        val kept = listOf(file, temporary).filter { it.exists() && !it.delete() }
        if (kept.isNotEmpty()) throw IllegalStateException("Could not delete")
    }

    /** Shows what is due, also when it is late, and sets the next alarm. */
    fun showDue(now: Long = System.currentTimeMillis()) = synchronized(lock) {
        val plan = read()
        val shown = ids(plan, SHOWN).toMutableSet()
        val passed = ids(plan, PASSED)
        for (item in items(plan)) {
            if (item.at > now || item.end <= now || item.id in passed) continue
            if (!shown.add(item.id)) continue
            show(item.id, item.title, item.text, item.face, plan.getString("hidden"), item.end - now, plan.optString("later"))
        }
        plan.put(SHOWN, JSONArray(shown.toList()))
        try {
            if (plan.has("items")) write(plan)
        } finally {
            // Also on a full phone. Otherwise none would ever come again.
            arm(now, plan)
        }
    }

    /** Takes the same way as a real one, or it would prove very little. */
    fun test(note: String) {
        createChannel(JSONObject(note).getString("channel"))
        val intent = alarmIntent(ACTION_TEST).putExtra("note", note)
        alarms.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            System.currentTimeMillis() + 60_000,
            PendingIntent.getBroadcast(context, REQUEST_TEST, intent, FLAGS),
        )
    }

    fun showTest(intent: Intent) {
        val note = JSONObject(intent.getStringExtra("note") ?: return)
        show(ID_TEST, note.getString("title"), note.getString("text"), Face(note), "", 60 * 60_000, "")
    }

    /** Takes it off the screen and shows it once more in a few hours. */
    fun later(id: Int, now: Long = System.currentTimeMillis()) = synchronized(lock) {
        val plan = read()
        notifications.cancel(TAG, id)
        val moved = plan.optJSONObject(MOVED) ?: JSONObject()
        // Older ones are of no use any more.
        for (old in moved.keys().asSequence().toList()) {
            if (moved.optLong(old) < now) moved.remove(old)
        }
        plan.put(MOVED, moved.put(id.toString(), now + PAUSE))
        plan.put(SHOWN, JSONArray((ids(plan, SHOWN) - id).toList()))
        write(plan)
        arm(now, plan)
    }

    fun status(): Map<String, Any> {
        val channelIsOff = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            notifications.getNotificationChannel(CHANNEL)?.importance ==
            NotificationManager.IMPORTANCE_NONE
        val isStopped = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P &&
            context.getSystemService(ActivityManager::class.java).isBackgroundRestricted
        return mapOf(
            "allowed" to (notifications.areNotificationsEnabled() && !channelIsOff),
            "stopped" to isStopped,
            // Some of them stop apps in ways of their own.
            "maker" to Build.MANUFACTURER,
        )
    }

    fun settingsIntent(ofApp: Boolean): Intent =
        if (!ofApp && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
        } else {
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.fromParts("package", context.packageName, null),
            )
        }

    private fun arm(now: Long, plan: JSONObject = read()) {
        val done = ids(plan, SHOWN) + ids(plan, PASSED)
        val next = items(plan).filter { it.id !in done && it.end > now }.minOfOrNull { it.at }
        val pending = alarm(ACTION_SHOW)
        if (next == null) {
            alarms.cancel(pending)
        } else {
            // Needs no permission. It can come up to an hour late.
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        }
    }

    private fun alarmIntent(action: String) =
        Intent(context, ReminderReceiver::class.java).setAction(action)

    private fun alarm(action: String): PendingIntent = PendingIntent.getBroadcast(
        context, if (action == ACTION_TEST) REQUEST_TEST else REQUEST_SHOW, alarmIntent(action), FLAGS,
    )

    private fun show(
        id: Int, title: String, text: String, face: Face, hidden: String, millis: Long, later: String,
    ) {
        // The same as the icon does, so that the app never runs twice.
        val tap = context.packageManager.getLaunchIntentForPackage(context.packageName)!!
        val builder = builder()
            .setSmallIcon(R.drawable.ic_reminder)
            .setColor(GREEN)
            .setLargeIcon(face.draw(context))
            .setContentTitle(title)
            .setContentText(text)
            .setStyle(Notification.BigTextStyle().bigText(text))
            .setContentIntent(PendingIntent.getActivity(context, id, tap, FLAGS))
            .setAutoCancel(true)
            .setLocalOnly(true)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PRIVATE)
            // For lock screens that hide private content.
            .setPublicVersion(
                builder().setSmallIcon(R.drawable.ic_reminder)
                    .setContentTitle(hidden.ifEmpty { title }).build(),
            )
        // Not when the day would be over by then.
        if (later.isNotEmpty() && millis > PAUSE) {
            val press = PendingIntent.getBroadcast(
                context, id, alarmIntent(ACTION_LATER).putExtra("id", id), FLAGS,
            )
            builder.addAction(Notification.Action.Builder(null, later, press).build())
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) builder.setTimeoutAfter(millis)
        notifications.notify(TAG, id, builder.build())
    }

    @Suppress("DEPRECATION")
    private fun builder() = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        Notification.Builder(context, CHANNEL)
    } else {
        Notification.Builder(context)
    }

    private fun createChannel(name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        notifications.createNotificationChannel(
            NotificationChannel(CHANNEL, name, NotificationManager.IMPORTANCE_DEFAULT),
        )
    }

    // The file. A damaged one counts as empty: this runs while the app is
    // closed, where a crash would only confuse.

    private fun read(): JSONObject = try {
        if (file.exists()) JSONObject(file.readText()) else JSONObject()
    } catch (_: Exception) {
        JSONObject()
    }

    private fun write(plan: JSONObject) {
        try {
            FileOutputStream(temporary).use { out ->
                out.write(plan.toString().toByteArray())
                out.flush()
                out.fd.sync()
            }
            if (!temporary.renameTo(file)) throw IllegalStateException("Could not store reminders")
        } catch (e: Exception) {
            temporary.delete()
            throw e
        }
    }

    private fun items(plan: JSONObject): List<Item> = try {
        val array = plan.optJSONArray("items") ?: JSONArray()
        val moved = plan.optJSONObject(MOVED)
        (0 until array.length()).map { Item(array.getJSONObject(it), moved) }
    } catch (_: Exception) {
        emptyList()
    }

    private fun texts(plan: JSONObject) = items(plan).associate { it.id to it.title + "\n" + it.text }

    private fun ids(plan: JSONObject, name: String): Set<Int> {
        val array = plan.optJSONArray(name) ?: return emptySet()
        return (0 until array.length()).map { array.optInt(it) }.toSet()
    }

    internal companion object {
        const val CHANNEL = "care_reminders"
        const val ACTION_SHOW = "io.github.mvrk33.plantcare.SHOW_REMINDERS"
        const val ACTION_TEST = "io.github.mvrk33.plantcare.TEST_REMINDER"
        const val TAG = "care"
        const val ACTION_LATER = "io.github.mvrk33.plantcare.LATER"
        const val MOVED = "moved"
        const val PAUSE = 3 * 60 * 60_000L
        const val GREEN = 0xFF23693F.toInt()
        const val SHOWN = "shown"
        const val PASSED = "passed"
        const val ID_TEST = 1
        const val REQUEST_SHOW = 1
        const val REQUEST_TEST = 2
        const val FLAGS = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT

        /** The receiver and the open app can both be at work. */
        private val lock = Any()

        /** On the phone's clock, wherever it is now. */
        fun momentOf(day: String, minute: Int): Long {
            val (year, month, date) = day.split("-").map(String::toInt)
            return Calendar.getInstance().apply {
                clear()
                set(year, month - 1, date, minute / 60, minute % 60)
            }.timeInMillis
        }
    }
}

/** The plant that speaks: its own photo, or the picture that the app gives it. */
private class Face(json: JSONObject) {
    private val photo: String? = json.optString("photo").takeIf { it.isNotEmpty() && it != "null" }
    private val picture: String? =
        json.optString("picture").takeIf { it.matches(Regex("[a-z_]+")) && it != "null" }

    /** Null when there is none. A reminder must come without a face as well. */
    fun draw(context: Context): Bitmap? = try {
        fromPhoto() ?: fromPicture(context)
    } catch (_: Exception) {
        null
    }

    private fun fromPhoto(): Bitmap? {
        // A thumbnail of the app, so it is small.
        val whole = photo?.let(BitmapFactory::decodeFile) ?: return null
        val side = minOf(whole.width, whole.height)
        return Bitmap.createBitmap(
            whole, (whole.width - side) / 2, (whole.height - side) / 2, side, side,
        )
    }

    private fun fromPicture(context: Context): Bitmap? {
        val drawn = context.assets.open("flutter_assets/assets/pictures/${picture ?: return null}.webp")
            .use(BitmapFactory::decodeStream) ?: return null
        val face = Bitmap.createBitmap(SIDE, SIDE, Bitmap.Config.ARGB_8888)
        Canvas(face).apply {
            drawColor(GROUND)
            val edge = SIDE / 7
            drawBitmap(drawn, null, Rect(edge, edge, SIDE - edge, SIDE - edge), Paint(Paint.FILTER_BITMAP_FLAG))
        }
        return face
    }

    private companion object {
        const val SIDE = 256
        const val GROUND = 0xFFDDEEDC.toInt()
    }
}

/** Runs without starting the app itself. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val reminders = Reminders(context.applicationContext)
        try {
            when (intent.action) {
                Reminders.ACTION_TEST -> reminders.showTest(intent)
                Reminders.ACTION_LATER -> reminders.later(intent.getIntExtra("id", 0))
                // The alarm, a restart, an update, or another time or zone.
                Reminders.ACTION_SHOW,
                Intent.ACTION_BOOT_COMPLETED,
                Intent.ACTION_MY_PACKAGE_REPLACED,
                Intent.ACTION_TIMEZONE_CHANGED,
                Intent.ACTION_TIME_CHANGED,
                -> reminders.showDue()
            }
        } catch (_: Exception) {
            // "PlantCare stopped" would help nobody here. The next start of the
            // app plans everything again.
        }
    }
}
