package io.projectcp.camping;

import android.view.WindowManager;
import android.os.Build;
import androidx.browser.trusted.TrustedWebActivityDisplayMode;
import com.google.androidbrowserhelper.trusted.LauncherActivity;

/** 화면 가장자리까지 풍경을 채우고 시스템 바는 잠시 드러난 뒤 다시 숨긴다. */
public class MainActivity extends LauncherActivity {
    @Override
    protected TrustedWebActivityDisplayMode getDisplayMode() {
        int cutout = Build.VERSION.SDK_INT >= 28
                ? WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES : 0;
        return new TrustedWebActivityDisplayMode.ImmersiveMode(true, cutout);
    }
}
