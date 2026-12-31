package io.github.mvrk33.plantcare

import android.Manifest
import android.os.Build
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    // All of these register for answers of other pages, which has to happen this
    // early.
    private val updates = UpdatesChannel(this)
    private val files = FilesChannel(this)
    private var asked: MethodChannel.Result? = null
    private val permission =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) {
            asked?.success(null)
            asked = null
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        updates.attach(messenger)
        files.attach(messenger)
        attachReminders(messenger)
    }

    private fun attachReminders(messenger: BinaryMessenger) {
        val service = Reminders(applicationContext)
        MethodChannel(messenger, "plantcare/reminders").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "status" -> result.success(service.status())
                    "ask" ->
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            asked == null
                        ) {
                            asked = result
                            permission.launch(Manifest.permission.POST_NOTIFICATIONS)
                        } else {
                            result.success(null)
                        }
                    "replace" -> {
                        service.replace(call.arguments as String)
                        result.success(null)
                    }
                    "clear" -> {
                        service.clear()
                        result.success(null)
                    }
                    "test" -> {
                        service.test(
                            call.argument<String>("title")!!,
                            call.argument<String>("text")!!,
                            call.argument<String>("channel")!!,
                        )
                        result.success(null)
                    }
                    "openSettings" -> {
                        startActivity(service.settingsIntent(ofApp = call.arguments == true))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                // The class name only. Messages could carry private details.
                result.error("failed", e.javaClass.simpleName, null)
            }
        }
    }
}
