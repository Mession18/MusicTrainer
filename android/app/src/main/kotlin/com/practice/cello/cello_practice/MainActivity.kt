package com.practice.cello.cello_practice

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var midi: MidiBridge? = null
    private var piano: PianoKeyPool? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        midi = MidiBridge(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        piano = PianoKeyPool(flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun onStop() {
        midi?.onStop()
        piano?.stop()
        super.onStop()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        midi?.dispose()
        midi = null
        piano?.dispose()
        piano = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
