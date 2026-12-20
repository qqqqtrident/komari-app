package com.komari.komari_app

import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    // Widget taps launch us with intent data komari://node/<uuid>. If the
    // engine treats that as the initial route on cold start, go_router has
    // no match for it and shows "Page not found". The home_widget plugin
    // reads the intent itself (initiallyLaunchedFromHomeWidget /
    // widgetClicked) and Dart navigates after starting on /overview.
    override fun shouldHandleDeeplinking(): Boolean = false
}
