package cz.chromy.alchymie;

import android.annotation.SuppressLint;
import android.app.Activity;
import android.graphics.Color;
import android.os.Bundle;
import android.view.View;
import android.view.Window;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

public class MainActivity extends Activity {

    private WebView web;

    @SuppressLint("SetJavaScriptEnabled")
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        int bg = Color.parseColor("#1b1220");       // hra je vždycky tmavá, lišty musí ladit

        Window w = getWindow();
        w.setStatusBarColor(bg);
        w.setNavigationBarColor(bg);

        web = new WebView(this);
        web.setBackgroundColor(bg);
        WebSettings s = web.getSettings();
        s.setJavaScriptEnabled(true);
        s.setDomStorageEnabled(true);          // ukládání postupu (localStorage)
        s.setAllowFileAccess(true);
        s.setTextZoom(100);                     // velikost písma řídí stránka
        web.setWebViewClient(new WebViewClient());
        web.setOverScrollMode(View.OVER_SCROLL_NEVER);
        // Android 15 a novější kreslí aplikaci i pod systémové lišty, proto se obsah odsadí sám
        android.widget.FrameLayout root = new android.widget.FrameLayout(this);
        root.setBackgroundColor(bg);
        root.addView(web);
        if (android.os.Build.VERSION.SDK_INT >= 35) {
            root.setOnApplyWindowInsetsListener((v, i) -> {
                android.graphics.Insets x = i.getInsets(android.view.WindowInsets.Type.systemBars()
                        | android.view.WindowInsets.Type.displayCutout() | android.view.WindowInsets.Type.ime());
                v.setPadding(x.left, x.top, x.right, x.bottom);
                return android.view.WindowInsets.CONSUMED;
            });
        }
        setContentView(root);

        if (savedInstanceState != null) {
            web.restoreState(savedInstanceState);
        } else {
            web.loadUrl("file:///android_asset/index.html");
        }
    }

    @Override
    protected void onSaveInstanceState(Bundle outState) {
        super.onSaveInstanceState(outState);
        web.saveState(outState);
    }

    @SuppressWarnings("deprecation")
    @Override
    public void onBackPressed() {
        // Nejdřív se zeptá hry (zavře dialog / vyprázdní kotlík), teprve pak aplikaci ukončí.
        web.evaluateJavascript("(window.onBack&&window.onBack())?'1':'0'", r -> {
            if (r == null || !r.contains("1")) {
                MainActivity.super.onBackPressed();
            }
        });
    }
}
