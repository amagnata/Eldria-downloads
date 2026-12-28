package com.magnata.eldria;

import android.os.Bundle;
import android.view.Display;
import android.view.WindowManager;
import androidx.core.view.WindowCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.view.WindowInsetsControllerCompat;
import com.getcapacitor.BridgeActivity;

public class MainActivity extends BridgeActivity {

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        // The game's own plugin (Wi-Fi rooms, opening the update's link): see EldriaNativoPlugin.
        registerPlugin(EldriaNativoPlugin.class);
        super.onCreate(savedInstanceState);
        hideSystemBars();
        askFor60Hz();
    }

    /**
     * The game moves 60 times a second. On a 90 Hz screen (most mid-range phones) its frames cannot
     * be spread evenly, and on 90 or 120 Hz the phone composes the page more often for nothing, warms
     * up and slows down. The screen is asked for 60 Hz at the resolution it has now, while the game is open.
     */
    private void askFor60Hz() {
        Display display = getWindowManager().getDefaultDisplay();
        Display.Mode now = display.getMode(), best = null;
        for (Display.Mode m : display.getSupportedModes()) {
            if (m.getPhysicalWidth() != now.getPhysicalWidth() || m.getPhysicalHeight() != now.getPhysicalHeight()) continue;
            if (Math.abs(m.getRefreshRate() - 60f) < 1f && (best == null || Math.abs(m.getRefreshRate() - 60f) < Math.abs(best.getRefreshRate() - 60f))) best = m;
        }
        if (best == null) return;
        WindowManager.LayoutParams a = getWindow().getAttributes();
        a.preferredDisplayModeId = best.getModeId();
        getWindow().setAttributes(a);
    }

    @Override
    public void onWindowFocusChanged(boolean hasFocus) {
        super.onWindowFocusChanged(hasFocus);
        // Back from another app, a dialog or the keyboard: full screen again.
        if (hasFocus) hideSystemBars();
    }

    /** Full screen: no status bar or navigation bar; a swipe from the edge shows them for a moment. */
    private void hideSystemBars() {
        WindowCompat.setDecorFitsSystemWindows(getWindow(), false);
        WindowInsetsControllerCompat c = WindowCompat.getInsetsController(getWindow(), getWindow().getDecorView());
        c.hide(WindowInsetsCompat.Type.systemBars());
        c.setSystemBarsBehavior(WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
    }
}
