package io.github.mvrk33.plantcare

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterFragmentActivity() {
    // Both register for answers of other pages, which has to happen this early.
    private val updates = UpdatesChannel(this)
    private val files = FilesChannel(this)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        updates.attach(messenger)
        files.attach(messenger)
    }
}
