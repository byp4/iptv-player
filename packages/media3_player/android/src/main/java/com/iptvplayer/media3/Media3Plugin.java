package com.iptvplayer.media3;

import android.app.Activity;
import android.app.Application;
import android.os.Bundle;
import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.LayoutInflater;
import android.view.Surface;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;

import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.media3.common.AudioAttributes;
import androidx.media3.common.C;
import androidx.media3.common.ColorInfo;
import androidx.media3.common.Format;
import androidx.media3.common.MediaItem;
import androidx.media3.common.MimeTypes;
import androidx.media3.common.PlaybackException;
import androidx.media3.common.Player;
import androidx.media3.common.TrackSelectionOverride;
import androidx.media3.common.TrackSelectionParameters;
import androidx.media3.common.Tracks;
import androidx.media3.common.VideoSize;
import androidx.media3.common.text.Cue;
import androidx.media3.common.text.CueGroup;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.datasource.DefaultDataSource;
import androidx.media3.datasource.DefaultHttpDataSource;
import androidx.media3.exoplayer.DecoderCounters;
import androidx.media3.exoplayer.DefaultLoadControl;
import androidx.media3.exoplayer.DefaultRenderersFactory;
import androidx.media3.exoplayer.ExoPlayer;
import androidx.media3.exoplayer.analytics.AnalyticsListener;
import androidx.media3.exoplayer.mediacodec.MediaCodecInfo;
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector;
import androidx.media3.exoplayer.audio.AudioCapabilities;
import androidx.media3.exoplayer.audio.AudioSink;
import androidx.media3.exoplayer.audio.DefaultAudioSink;
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory;
import androidx.media3.exoplayer.video.VideoFrameMetadataListener;
import androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy;
import androidx.media3.extractor.DefaultExtractorsFactory;
import androidx.media3.ui.AspectRatioFrameLayout;
import androidx.media3.ui.PlayerView;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.StandardMessageCodec;
import io.flutter.plugin.platform.PlatformView;
import io.flutter.plugin.platform.PlatformViewFactory;
import io.flutter.view.TextureRegistry;

/**
 * IPTV Player icin AndroidX Media3 (ExoPlayer) koprusu.
 * Tek bir oynatici ornegi tutar; goruntu SurfaceView'a dogrudan cizilir (kopyasiz).
 */
@UnstableApi
public class Media3Plugin implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private Context appContext;
    private volatile long audioDelayUs = 0;
    // Flutter Texture modu (platform view'sız): video doğrudan Flutter'ın dokusuna çizilir.
    private TextureRegistry textures;
    private TextureRegistry.SurfaceTextureEntry texEntry;
    private Surface texSurface;
    // HDR: Flutter yüzeyinin ARKASINA konan gerçek SurfaceView.
    private android.view.SurfaceView underlay;
    private boolean texStale = false; // önceki oturum bitti: sıradaki createTexture taze doku üretir
    private Activity activity;
    private boolean captureVolume = false;
    private android.view.Window volumeWindow;
    private MethodChannel channel;
    private EventChannel events;
    private EventChannel.EventSink sink;
    private final Handler main = new Handler(Looper.getMainLooper());

    private ExoPlayer player;
    private String playerKey = "";
    private boolean liveMode = false;
    // Arama gibi ekranlarda video decoder'ini durdurmak icin (ses devam eder).
    private boolean videoEnabled = true;
    private DefaultHttpDataSource.Factory httpFactory;
    private final List<PlayerView> views = new ArrayList<>();
    private String resizeMode = "fit";
    private long dropped = 0;
    private String decoderName = "-";
    private String currentUrl = null;
    // 4K 10-bit canlı yayın: 4K ayarları yalnızca bu modda açılır, diğer kanallar standart ExoPlayer.
    private boolean heavyMode = false;
    // Sessiz 4K yayın: tünelleme ses izi istediği için yayına boş ses eklenir.
    private DefaultMediaSourceFactory mediaFactory;
    private String silentUrl = null;       // boş ses eklenecek adres
    private String silentFailedUrl = null; // boş sesle hata veren adres (tekrar denenmez)
    private boolean silentActive = false;
    private volatile boolean hasAudio = false; // oynatma iş parçacığından okunur
    private Runnable reopenLast;
    private String audioProblem = "";
    private String audioDecoder = "-";
    private boolean hlsTried = false;
    private long lastRendered = 0;
    private long lastRenderTime = 0;
    private double measuredFps = 0;
    // Film/dizide görüntü gelmiyor mu? (video izi var, ses çalıyor ama hiç kare çizilmiyor)
    private boolean firstFrame = false;
    // HDR: son bildirilen durum (-1 bilinmiyor, 0 SDR, 1 HDR) ve teşhis metni.
    private int lastHdr = -1;
    // HDR film/dizi: çözücü, SurfaceView (underlay) geçerli yüzeyiyle mi açıldı?
    private volatile boolean underlayReady = false;
    private volatile boolean decoderInited = false;
    private volatile boolean decoderOnUnderlay = false;
    // Çözücünün GERÇEK çıkış biçiminden (MediaFormat) okunan renk bilgisi: dosya etiketsiz olsa da akıştaki VUI'yi görür.
    private volatile boolean codecHdr = false;
    // Çözücü çıkışı açıkça SDR bildirdiyse (transfer=SDR_VIDEO) biçimden gelen tahminler yok sayılır.
    private volatile boolean codecSdr = false;
    private volatile String codecInfo = "";
    private android.media.MediaFormat lastOutFmt = null;
    private String hdrInfo = "";
    private boolean videoSeen = false;
    private String videoMime = "";
    private long noFrameSince = 0;
    private boolean videoProblemSent = false;
    private boolean videoUnsupported = false; // video izi var ama hiçbiri çözücüye verilemedi
    private long videoInitAt = 0; // video çözücü açıldığı an
    private long readySince = 0; // kesintisiz 'hazır ve çalıyor' penceresi başlangıcı
    private long readyRendered = 0; // pencerenin başındaki çizilmiş kare sayısı

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            sendPos();
            checkVideo();
            main.postDelayed(this, 500);
        }
    };

    // Uygulama arka plandayken donanım video çözücüsü bırakıldı mı?
    private boolean codecReleased = false;
    // Canlıda oynatıcı tamamen bırakıldıysa dönüşte yeniden kurulur.
    private boolean liveReleased = false;
    private boolean livePlayWhenReady = true;
    // Kilit: uygulama arka plandayken oynatıcı kurulmaz, istek dönüşte çalışır.
    private boolean inBackground = false;
    private long pendingSeekMs = 0;
    // Arka planda kaldırılan alt katmanın yeri (dönüşte aynı yere eklenir).
    private android.widget.FrameLayout.LayoutParams savedUnderlayLp;

    // Uygulama görünmez olunca oynatıcı durdurulur: yalnızca duraklatmak çözücüyü elde tutar,
    // tek donanım çözücülü cihazlarda YouTube vb. görüntü veremez.
    private final Application.ActivityLifecycleCallbacks lifecycle = new Application.ActivityLifecycleCallbacks() {
        @Override
        public void onActivityStopped(@NonNull Activity a) {
            if (a != activity || a.isChangingConfigurations()) return;
            inBackground = true;
            // post: Flutter tarafı 'paused' bildirimini oynatıcı hâlâ çalıyorken alsın.
            main.post(releaseCodecTask);
        }

        @Override
        public void onActivityStarted(@NonNull Activity a) {
            if (a != activity) return;
            inBackground = false;
            main.removeCallbacks(releaseCodecTask);
            if (savedUnderlayLp != null && underlay == null) addUnderlay(savedUnderlayLp);
            savedUnderlayLp = null;
            if (liveReleased) {
                liveReleased = false;
                if (reopenLast != null) {
                    reopenLast.run();
                    if (player != null) {
                        if (pendingSeekMs > 0) player.seekTo(pendingSeekMs);
                        player.setPlayWhenReady(livePlayWhenReady);
                    }
                }
                pendingSeekMs = 0;
                return;
            }
            if (!codecReleased || player == null) return;
            codecReleased = false;
            if (liveMode) player.seekToDefaultPosition(); // canlı: güncel noktadan
            player.prepare(); // konum ve oynat/duraklat durumu korunur
        }

        @Override public void onActivityCreated(@NonNull Activity a, Bundle b) { }
        @Override public void onActivityResumed(@NonNull Activity a) { }
        @Override public void onActivityPaused(@NonNull Activity a) { }
        @Override public void onActivitySaveInstanceState(@NonNull Activity a, @NonNull Bundle b) { }
        @Override public void onActivityDestroyed(@NonNull Activity a) { }
    };

    private final Runnable releaseCodecTask = () -> {
        final android.widget.FrameLayout.LayoutParams lp = underlay == null ? null
                : (android.widget.FrameLayout.LayoutParams) underlay.getLayoutParams();
        if (player != null && player.getPlaybackState() != Player.STATE_IDLE) {
            if (liveMode) {
                // 10-bit/tünelli yayında stop() yetmiyor: tünel kapatılır, yüzey ayrılır,
                // oynatıcı (video + ses çıkışı) tamamen bırakılır.
                livePlayWhenReady = player.getPlayWhenReady();
                pendingSeekMs = 0;
                setTunnel(false);
                player.clearVideoSurface();
                releasePlayer();
                liveReleased = true;
            } else {
                codecReleased = true;
                decoderInited = false;
                decoderOnUnderlay = false;
                videoInitAt = 0;
                readySince = 0;
                lastOutFmt = null;
                player.stop(); // çözücüleri serbest bırakır; liste ve konum kalır
            }
        }
        // SurfaceView de kaldırılır: donanım video katmanı uygulamada asılı kalmasın.
        removeUnderlay();
        underlayReady = false;
        savedUnderlayLp = lp;
    };

    // ------------------------------------------------------------ eklenti

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        appContext = binding.getApplicationContext();
        binding.getPlatformViewRegistry().registerViewFactory("media3/vlc", VlcBridge.factory());
        textures = binding.getTextureRegistry();
        channel = new MethodChannel(binding.getBinaryMessenger(), "iptv/media3");
        channel.setMethodCallHandler(this);
        events = new EventChannel(binding.getBinaryMessenger(), "iptv/media3/events");
        events.setStreamHandler(this);
        binding.getPlatformViewRegistry().registerViewFactory("iptv/media3_view", new ViewFactory());
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        releasePlayer();
        try {
            if (texSurface != null) texSurface.release();
            if (texEntry != null) texEntry.release();
        } catch (Throwable ignored) {
        }
        texSurface = null;
        texEntry = null;
        if (channel != null) channel.setMethodCallHandler(null);
        if (events != null) events.setStreamHandler(null);
        channel = null;
        events = null;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        killHandler.removeCallbacks(killTask); // hemen yeniden açıldıysa kapatma
        activity = binding.getActivity();
        activity.getApplication().registerActivityLifecycleCallbacks(lifecycle);
    }

    // Play Integrity (standart istek). Token'i sunucu cozer; cihazda karar verilmez.
    private com.google.android.play.core.integrity.StandardIntegrityManager
            .StandardIntegrityTokenProvider integrityProvider;

    private void integrityToken(long project, String hash, final MethodChannel.Result result) {
        if (project <= 0 || hash == null) {
            result.success(null);
            return;
        }
        if (integrityProvider != null) {
            requestIntegrity(hash, result);
            return;
        }
        try {
            com.google.android.play.core.integrity.IntegrityManagerFactory.createStandard(appContext)
                    .prepareIntegrityToken(com.google.android.play.core.integrity.StandardIntegrityManager
                            .PrepareIntegrityTokenRequest.builder().setCloudProjectNumber(project).build())
                    .addOnSuccessListener(p -> {
                        integrityProvider = p;
                        requestIntegrity(hash, result);
                    })
                    .addOnFailureListener(e -> result.success(null));
        } catch (Exception e) {
            result.success(null);
        }
    }

    private void requestIntegrity(String hash, final MethodChannel.Result result) {
        integrityProvider.request(com.google.android.play.core.integrity.StandardIntegrityManager
                        .StandardIntegrityTokenRequest.builder().setRequestHash(hash).build())
                .addOnSuccessListener(t -> result.success(t.token()))
                .addOnFailureListener(e -> {
                    integrityProvider = null; // bayatlamis olabilir: sonraki sefer yeniden hazirla
                    result.success(null);
                });
    }

    private android.app.Dialog trailerDialog;
    private android.webkit.WebView trailerWeb; // hazır bekleyen oynatıcı
    private boolean trailerFailed;

    // Oynatıcı sayfası önceden yüklenir; basınca yalnızca video istenir.
    private android.webkit.WebView trailerView() {
        if (trailerWeb != null || activity == null) return trailerWeb;
        final android.webkit.WebView web;
        try {
            web = new android.webkit.WebView(activity);
        } catch (Exception e) { // cihazda WebView yok / devre dışı
            return null;
        }
        web.setBackgroundColor(0xFF000000);
        web.getSettings().setJavaScriptEnabled(true);
        web.getSettings().setDomStorageEnabled(true);
        web.getSettings().setMediaPlaybackRequiresUserGesture(false);
        web.setWebChromeClient(new android.webkit.WebChromeClient());
        web.setWebViewClient(new android.webkit.WebViewClient() {
            @Override
            public boolean shouldOverrideUrlLoading(android.webkit.WebView view,
                    android.webkit.WebResourceRequest request) {
                if (!request.isForMainFrame()) return false;
                if ("app".equals(request.getUrl().getScheme())) {
                    trailerFailed = true;
                    if (trailerDialog != null) trailerDialog.dismiss();
                    else destroyTrailer();
                }
                return true; // pencere başka sayfaya gitmesin
            }
        });
        // Gömülü oynatıcı bir yönlendiren (Referer) ister; paket adı temel adres olarak verilir.
        String base = "https://" + appContext.getPackageName();
        String html = "<!DOCTYPE html><html><head><meta name='referrer' content='strict-origin-when-cross-origin'>"
                + "<style>html,body,#p{margin:0;width:100%;height:100%;background:#000}"
                + "#t{position:fixed;inset:0;background:#000;display:flex;align-items:center;justify-content:center;pointer-events:none}"
                // Yükleniyor çubukları.
                + "#t i{width:7px;height:44px;margin:0 3.5px;border-radius:3px;background:#fff;animation:b 1s ease-in-out infinite}"
                + "#t i:nth-child(2){animation-delay:.1s}#t i:nth-child(3){animation-delay:.2s}"
                + "#t i:nth-child(4){animation-delay:.3s}#t i:nth-child(5){animation-delay:.4s}"
                + "@keyframes b{0%,100%{transform:scaleY(.35)}50%{transform:scaleY(1)}}</style></head><body>"
                + "<div id='p'></div><div id='t'><i></i><i></i><i></i><i></i><i></i></div><script>var p,ready=false,cur=null,wait=false,w=0;"
                + "var t=document.getElementById('t');"
                + "function fail(){location.href='app://error'}"
                // Video gelene kadar siyah zemin üzerinde hareketli yükleniyor çubukları.
                + "function load(id){cur=id;wait=true;clearInterval(w);w=0;"
                + "t.style.display='flex';if(ready)start()}"
                // Ses görüntüden önce gelmesin: sessiz başlar, video akınca baştan ve sesli gösterilir.
                + "function start(){p.mute();p.loadVideoById(cur)}"
                + "function show(rewind){clearInterval(w);w=0;if(!wait)return;wait=false;"
                + "if(rewind)p.seekTo(0,true);p.unMute();t.style.display='none'}"
                + "function watch(){if(!wait||w)return;var n=0;w=setInterval(function(){"
                // 1 sn ilerleyince; ilerleme bildirilmezse en geç 6 sn sonra.
                + "if(p.getCurrentTime()>=1||++n>=60)show(true)},100)}"
                + "function stop(){cur=null;wait=false;clearInterval(w);w=0;"
                + "t.style.display='none';if(ready)p.stopVideo()}"
                + "function onYouTubeIframeAPIReady(){p=new YT.Player('p',{"
                + "playerVars:{autoplay:1,playsinline:1,rel:0,origin:'" + base + "'},"
                + "events:{onReady:function(){ready=true;if(cur)start()},"
                + "onStateChange:function(e){if(e.data==1)watch();else if(e.data==2&&w)show(false)},"
                + "onError:function(){if(cur)fail()}}})}"
                + "function k(s){if(!ready||!cur)return;"
                + "if(s==0){p.getPlayerState()==1?p.pauseVideo():p.playVideo()}"
                + "else p.seekTo(p.getCurrentTime()+s,true)}"
                + "</script><script src='https://www.youtube.com/iframe_api' onerror='fail()'></script></body></html>";
        web.loadDataWithBaseURL(base, html, "text/html", "utf-8", null);
        trailerWeb = web;
        return web;
    }

    // Sayfa henüz yüklenmediyse kısa aralıklarla yeniden dener. Oynatıcı hazır değilse
    // sayfa isteği saklar ve hazır olunca işler.
    private void askTrailer(final android.webkit.WebView web, final android.app.Dialog dialog,
            final String id, final int tries) {
        if (web != trailerWeb || trailerDialog != dialog) return;
        web.evaluateJavascript(
                "typeof load=='function'?(cur=='" + id + "'||load('" + id + "'),true):false",
                value -> {
                    if (!"true".equals(value) && tries < 40) {
                        main.postDelayed(() -> askTrailer(web, dialog, id, tries + 1), 250);
                    }
                });
    }

    private void destroyTrailer() {
        if (trailerDialog != null) trailerDialog.dismiss();
        if (trailerWeb != null) {
            trailerWeb.destroy();
            trailerWeb = null;
        }
    }

    // Fragmanı uygulama içinde, resmi YouTube gömülü oynatıcısıyla açılır pencerede gösterir.
    // Açılamazsa false döner; Dart tarafı o zaman YouTube'a yönlendirir.
    private void showTrailer(String id, final MethodChannel.Result result) {
        if (trailerDialog != null) {
            result.success(true);
            return;
        }
        final android.webkit.WebView web =
                id != null && id.matches("[A-Za-z0-9_-]{11}") ? trailerView() : null;
        if (web == null) {
            result.success(false);
            return;
        }
        trailerFailed = false;
        final android.app.Dialog dialog = new android.app.Dialog(activity);
        dialog.requestWindowFeature(android.view.Window.FEATURE_NO_TITLE);
        android.util.DisplayMetrics m = activity.getResources().getDisplayMetrics();
        int w = (int) (m.widthPixels * 0.82f);
        int h = w * 9 / 16;
        if (h > m.heightPixels * 0.85f) {
            h = (int) (m.heightPixels * 0.85f);
            w = h * 16 / 9;
        }
        dialog.setContentView(web, new ViewGroup.LayoutParams(w, h));
        // Kumanda: Tamam = oynat/duraklat, sol/sağ = 10 sn geri/ileri, Geri = kapat.
        dialog.setOnKeyListener((d, code, event) -> {
            final String js;
            if (code == android.view.KeyEvent.KEYCODE_DPAD_CENTER
                    || code == android.view.KeyEvent.KEYCODE_ENTER
                    || code == android.view.KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE) js = "k(0)";
            else if (code == android.view.KeyEvent.KEYCODE_DPAD_LEFT) js = "k(-10)";
            else if (code == android.view.KeyEvent.KEYCODE_DPAD_RIGHT) js = "k(10)";
            else return false;
            if (event.getAction() == android.view.KeyEvent.ACTION_DOWN) {
                web.evaluateJavascript(js, null);
            }
            return true;
        });
        // Uygulama arka plana geçerse ses devam etmesin.
        final android.view.ViewTreeObserver.OnWindowFocusChangeListener focus = has -> {
            if (has) web.onResume();
            else web.onPause();
        };
        dialog.setOnDismissListener(d -> {
            trailerDialog = null;
            if (web.getViewTreeObserver().isAlive()) {
                web.getViewTreeObserver().removeOnWindowFocusChangeListener(focus);
            }
            // Oynatıcı sonraki fragman için saklanır; yalnızca video durdurulur.
            ViewGroup parent = (ViewGroup) web.getParent();
            if (parent != null) parent.removeView(web);
            if (trailerFailed) {
                destroyTrailer();
            } else if (web == trailerWeb) {
                web.onResume();
                web.evaluateJavascript("stop()", null);
            }
            result.success(!trailerFailed);
        });
        trailerDialog = dialog;
        dialog.show();
        web.getViewTreeObserver().addOnWindowFocusChangeListener(focus);
        web.requestFocus();
        askTrailer(web, dialog, id, 0);
    }

    // Ses tuşları Flutter'a ulaşmadan, pencere seviyesinde yakalanır. Böylece odaktan ve
    // açık menülerden bağımsız çalışır, sistem ses çubuğu da açılmaz.
    private void hookVolumeKeys() {
        if (activity == null || activity.getWindow() == volumeWindow) return;
        final android.view.Window window = activity.getWindow();
        final android.view.Window.Callback original = window.getCallback();
        if (original == null) return;
        window.setCallback((android.view.Window.Callback) java.lang.reflect.Proxy.newProxyInstance(
                android.view.Window.Callback.class.getClassLoader(),
                new Class<?>[]{android.view.Window.Callback.class},
                (proxy, method, args) -> {
                    if ("dispatchKeyEvent".equals(method.getName())
                            && onVolumeKey((android.view.KeyEvent) args[0])) {
                        return true;
                    }
                    try {
                        return method.invoke(original, args);
                    } catch (java.lang.reflect.InvocationTargetException e) {
                        throw e.getCause();
                    }
                }));
        volumeWindow = window;
    }

    private boolean onVolumeKey(android.view.KeyEvent event) {
        if (!captureVolume) return false;
        int code = event.getKeyCode();
        boolean mute = code == android.view.KeyEvent.KEYCODE_VOLUME_MUTE;
        if (!mute && code != android.view.KeyEvent.KEYCODE_VOLUME_UP
                && code != android.view.KeyEvent.KEYCODE_VOLUME_DOWN) return false;
        android.media.AudioManager am = (android.media.AudioManager)
                appContext.getSystemService(Context.AUDIO_SERVICE);
        if (am == null || am.isVolumeFixed()) return false;
        // Tuş bırakma da tüketilir; yoksa sistem çubuğu açılabilir.
        if (event.getAction() != android.view.KeyEvent.ACTION_DOWN) return true;
        if (mute && event.getRepeatCount() > 0) return true;
        int stream = android.media.AudioManager.STREAM_MUSIC;
        am.adjustStreamVolume(stream, mute ? android.media.AudioManager.ADJUST_TOGGLE_MUTE
                : code == android.view.KeyEvent.KEYCODE_VOLUME_UP
                        ? android.media.AudioManager.ADJUST_RAISE
                        : android.media.AudioManager.ADJUST_LOWER, 0);
        Map<String, Object> v = new HashMap<>();
        v.put("level", am.isStreamMute(stream) ? 0 : am.getStreamVolume(stream));
        v.put("max", am.getStreamMaxVolume(stream));
        if (channel != null) channel.invokeMethod("volumeChanged", v);
        return true;
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        destroyTrailer();
        activity = null;
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        activity = binding.getActivity();
        activity.getApplication().registerActivityLifecycleCallbacks(lifecycle);
    }

    @Override
    public void onDetachedFromActivity() {
        destroyTrailer();
        // Uygulamadan geri tuşuyla çıkış: oynatıcı ve çözücü tamamen bırakılır.
        if (activity != null) activity.getApplication().unregisterActivityLifecycleCallbacks(lifecycle);
        main.removeCallbacks(releaseCodecTask);
        final boolean exiting = activity != null && activity.isFinishing();
        // Sıra önemli: önce tünel ve yüzey ayrılır, sonra oynatıcı bırakılır.
        try {
            removeUnderlay();
            if (player != null) player.clearVideoSurface();
        } catch (Throwable ignored) {
        }
        releasePlayer();
        inBackground = false;
        activity = null;
        // Kısa gecikme: diğer eklentiler ve kayıtlar kapanışını tamamlasın.
        if (exiting) killHandler.postDelayed(killTask, 1000);
    }

    // Geri tuşuyla tam çıkışta süreç de kapatılır: tünelli/10-bit ya da MPV oturumundan
    // asılı kalan donanım çözücüsünü Android ancak süreç ölünce kesin geri alır.
    private static final Handler killHandler = new Handler(Looper.getMainLooper());
    private static final Runnable killTask = () ->
            android.os.Process.killProcess(android.os.Process.myPid());

    private void keepAwake(boolean on) {
        if (activity == null) return;
        if (on) activity.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        else activity.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink eventSink) {
        sink = eventSink;
    }

    @Override
    public void onCancel(Object arguments) {
        sink = null;
    }

    private void emit(Map<String, Object> m) {
        if (sink != null) sink.success(m);
    }

    // ------------------------------------------------------------ yontemler

    @Override
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        try {
            switch (call.method) {
                case "open": {
                    VlcBridge.release(); // aynı anda tek oynatıcı
                    destroyTrailer(); // oynatma sırasında bellek boş kalsın
                    videoEnabled = true; // yeni oynatma: video her zaman açık başlar
                    String url = call.argument("url");
                    Map<String, String> headers = call.argument("headers");
                    Boolean live = call.argument("live");
                    Integer bufMb = call.argument("bufferMb");
                    String alang = call.argument("audioLang");
                    String slang = call.argument("subLang");
                    Integer liveStart = call.argument("liveStartMs");
                    String vd = call.argument("videoDecoder");
                    String ad = call.argument("audioDecoder");
                    videoDec = vd == null ? "auto" : vd;
                    audioDec = ad == null ? "auto" : ad;
                    open(url, headers, live != null && live, bufMb == null ? 64 : bufMb,
                            alang == null ? "" : alang, slang == null ? "" : slang,
                            liveStart == null ? 1500 : liveStart);
                    result.success(null);
                    break;
                }
                case "playPause": {
                    if (player != null) {
                        if (player.getPlaybackState() == Player.STATE_ENDED) {
                            player.seekToDefaultPosition();
                            player.setPlayWhenReady(true);
                        } else {
                            player.setPlayWhenReady(!player.getPlayWhenReady());
                        }
                    }
                    result.success(null);
                    break;
                }
                case "seek": {
                    Number ms = call.argument("ms");
                    if (player != null && ms != null) seekSafe(ms.longValue());
                    result.success(null);
                    break;
                }
                case "setRate": {
                    Number r = call.argument("rate");
                    if (player != null && r != null) player.setPlaybackSpeed(r.floatValue());
                    result.success(null);
                    break;
                }
                case "selectTrack": {
                    selectTrack((String) call.argument("type"), (String) call.argument("id"));
                    result.success(null);
                    break;
                }
                case "setResize": {
                    String mode = call.argument("mode");
                    resizeMode = mode == null ? "fit" : mode;
                    for (PlayerView v : views) applyResize(v);
                    result.success(null);
                    break;
                }
                case "stats": {
                    result.success(stats());
                    break;
                }
                case "underlay": {
                    Boolean on = call.argument("on");
                    if (on != null && on && activity != null) {
                        int l = call.argument("l"), t = call.argument("t");
                        int w = call.argument("w"), h = call.argument("h");
                        android.widget.FrameLayout.LayoutParams lp =
                                new android.widget.FrameLayout.LayoutParams(w, h,
                                        android.view.Gravity.TOP | android.view.Gravity.LEFT);
                        lp.leftMargin = l;
                        lp.topMargin = t;
                        if (inBackground) savedUnderlayLp = lp; // dönüşte eklenir
                        else if (underlay == null) addUnderlay(lp);
                        else underlay.setLayoutParams(lp);
                    } else {
                        removeUnderlay();
                    }
                    result.success(null);
                    break;
                }
                case "createTexture": {
                    Surface oldSurface = null;
                    TextureRegistry.SurfaceTextureEntry oldEntry = null;
                    if (texEntry != null && texStale && textures != null) {
                        oldSurface = texSurface;
                        oldEntry = texEntry;
                        texSurface = null;
                        texEntry = null;
                    }
                    texStale = false;
                    if (texEntry == null && textures != null) {
                        texEntry = textures.createSurfaceTexture();
                        texSurface = new Surface(texEntry.surfaceTexture());
                    }
                    if (player != null && texSurface != null && underlay == null) player.setVideoSurface(texSurface);
                    // Eski dokuyu, oynatıcı yeni yüzeye geçtikten sonra bırak.
                    try {
                        if (oldSurface != null) oldSurface.release();
                        if (oldEntry != null) oldEntry.release();
                    } catch (Throwable ignored) {
                    }
                    result.success(texEntry == null ? null : texEntry.id());
                    break;
                }
                case "setVideoEnabled": {
                    Boolean on = call.argument("on");
                    videoEnabled = on == null || on;
                    if (player != null) {
                        player.setTrackSelectionParameters(player.getTrackSelectionParameters()
                                .buildUpon()
                                .setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, !videoEnabled)
                                .build());
                    }
                    result.success(null);
                    break;
                }
                case "can4k": {
                    result.success(can4k());
                    break;
                }
                case "maxVideoWidth": {
                    result.success(maxVideoWidth());
                    break;
                }
                case "installedPlayers": {
                    java.util.List<String> found = new java.util.ArrayList<>();
                    for (String p : new String[] {"org.videolan.vlc",
                            "com.mxtech.videoplayer.pro", "com.mxtech.videoplayer.ad"}) {
                        try {
                            appContext.getPackageManager().getPackageInfo(p, 0);
                            found.add(p);
                        } catch (android.content.pm.PackageManager.NameNotFoundException ignored) {
                        }
                    }
                    result.success(found);
                    break;
                }
                case "vlcTest": {
                    android.content.Intent i = new android.content.Intent(appContext, VlcTestActivity.class);
                    i.putExtra("url", (String) call.argument("url"));
                    i.addFlags(android.content.Intent.FLAG_ACTIVITY_NEW_TASK);
                    appContext.startActivity(i);
                    result.success(null);
                    break;
                }
                case "vlc": {
                    if ("open".equals(call.argument("op"))) {
                        // libVLC açılırken ExoPlayer tamamen bırakılır, bekleyen yeniden açmalar iptal.
                        reopenLast = null;
                        releasePlayer();
                        removeUnderlay();
                    }
                    VlcBridge.handle(appContext, call, result);
                    break;
                }
                case "displayMode": {
                    // Ekranin GERCEK (fiziksel) modu: Mi Box gibi cihazlarda arayuz 1080p cizilip
                    // 4K'ya buyutulur; Flutter'in boyutu bunu gostermez.
                    Map<String, Object> m = new HashMap<>();
                    if (activity != null) {
                        android.view.Display d = activity.getWindowManager().getDefaultDisplay();
                        int w;
                        int h;
                        float hz = d.getRefreshRate();
                        if (android.os.Build.VERSION.SDK_INT >= 23) {
                            android.view.Display.Mode mode = d.getMode();
                            w = mode.getPhysicalWidth();
                            h = mode.getPhysicalHeight();
                            hz = mode.getRefreshRate();
                        } else {
                            android.graphics.Point pt = new android.graphics.Point();
                            d.getRealSize(pt);
                            w = pt.x;
                            h = pt.y;
                        }
                        m.put("w", w);
                        m.put("h", h);
                        m.put("hz", (double) hz);
                    }
                    result.success(m);
                    break;
                }
                case "audioDelay": {
                    Integer ms = call.argument("ms");
                    audioDelayUs = ms == null ? 0 : ms * 1000L;
                    result.success(null);
                    break;
                }
                case "integrityToken": {
                    Number project = call.argument("project");
                    String hash = call.argument("hash");
                    integrityToken(project == null ? 0L : project.longValue(), hash, result);
                    break;
                }
                case "warmTrailer": {
                    trailerView();
                    result.success(null);
                    break;
                }
                case "trailer": {
                    String id = call.argument("id");
                    showTrailer(id, result);
                    break;
                }
                case "captureVolume": {
                    Boolean on = call.argument("on");
                    captureVolume = on != null && on;
                    if (captureVolume) hookVolumeKeys();
                    result.success(null);
                    break;
                }
                case "keepAwake": {
                    Boolean on = call.argument("on");
                    keepAwake(on != null && on);
                    result.success(null);
                    break;
                }
                case "stop": {
                    liveReleased = false;
                    if (player != null) {
                        player.stop();
                        player.clearMediaItems();
                    }
                    result.success(null);
                    break;
                }
                case "release": {
                    releasePlayer();
                    restoreFrameRate();
                    // Oynatıcı kapanırken arkadaki SurfaceView asılı kalmasın (tüm uygulamayı yavaşlatır).
                    removeUnderlay();
                    // Flutter Texture modunda doku uygulama boyunca yaşar: kapanan filmin son karesi
                    // bir sonraki oturumda görünmesin diye, bir sonraki createTexture'da taze doku verilir.
                    texStale = true;
                    result.success(null);
                    break;
                }
                default:
                    result.notImplemented();
            }
        } catch (Throwable t) {
            result.error("media3", String.valueOf(t.getMessage()), null);
        }
    }

    // ------------------------------------------------------------ oynatici

    // Kullanıcının çözücü seçimi: "auto" | "hw" | "sw".
    private String videoDec = "auto";
    private String audioDec = "auto";

    // Donanım çözücü açılamayıp yazılıma düşülürse adres bir kez "uyumlu mod"da (eşzamanlı kuyruk)
    // baştan kurulur. hwError: donanımın verdiği hata (istatistik panelinde görünür).
    private String compatUrl = null;
    private boolean compatCodec = false;
    private String hwError = "";
    // Deneme: donanıma sınırı içinde bir boyut bildirilir (gerçek boyutu yayından kendisi okur).
    private boolean clampUsed = false;
    private String clampFailedUrl = null;

    private void clampSize(MediaCodecInfo info, android.media.MediaFormat mf) {
        if (!compatCodec || info.softwareOnly || info.capabilities == null || currentUrl == null
                || currentUrl.equals(clampFailedUrl) || !MimeTypes.isVideo(info.mimeType)) return;
        android.media.MediaCodecInfo.VideoCapabilities v = info.capabilities.getVideoCapabilities();
        if (v == null || !mf.containsKey("width") || !mf.containsKey("height")) return;
        int w = mf.getInteger("width"), h = mf.getInteger("height");
        if (v.isSizeSupported(w, h)) return;
        mf.setInteger("width", 1920);
        mf.setInteger("height", 1080);
        if (mf.containsKey("max-width")) mf.setInteger("max-width", 1920);
        if (mf.containsKey("max-height")) mf.setInteger("max-height", 1080);
        if (android.os.Build.VERSION.SDK_INT >= 29) {
            mf.removeKey("profile");
            mf.removeKey("level");
        }
        clampUsed = true;
    }

    // Deneme tutmadı: bu adreste bir daha zorlanmaz, oynatıcı baştan kurulur.
    private void dropClamp() {
        final String url = currentUrl;
        clampFailedUrl = url;
        clampUsed = false;
        main.post(() -> {
            if (reopenLast == null || player == null || url == null || !url.equals(currentUrl)) return;
            long pos = liveMode ? 0 : player.getCurrentPosition();
            releasePlayer();
            reopenLast.run();
            if (pos > 0 && player != null) player.seekTo(pos);
        });
    }

    private void retryHardware(Exception error) {
        if (!(error instanceof androidx.media3.exoplayer.mediacodec.MediaCodecRenderer.DecoderInitializationException)) return;
        androidx.media3.exoplayer.mediacodec.MediaCodecRenderer.DecoderInitializationException e =
                (androidx.media3.exoplayer.mediacodec.MediaCodecRenderer.DecoderInitializationException) error;
        if (e.codecInfo == null || e.codecInfo.softwareOnly || !MimeTypes.isVideo(e.codecInfo.mimeType)) return;
        Throwable c = e.getCause();
        hwError = e.diagnosticInfo != null ? e.diagnosticInfo
                : c == null ? "?" : c.getClass().getSimpleName() + " " + c.getMessage();
        if (hwError.length() > 70) hwError = hwError.substring(0, 70);
        final String url = currentUrl;
        if ("sw".equals(videoDec) || url == null || url.equals(compatUrl)) return;
        compatUrl = url;
        // Kısa bekleme: başka oynatıcıdan yeni bırakılan donanım çözücüsü boşa çıksın.
        main.postDelayed(() -> {
            if (reopenLast == null || player == null || !url.equals(currentUrl)
                    || player.getPlaybackState() == Player.STATE_IDLE) return;
            long pos = liveMode ? 0 : player.getCurrentPosition();
            releasePlayer();
            reopenLast.run();
            if (pos > 0 && player != null) player.seekTo(pos);
            // Hata vermeden hiç kare çıkarmazsa da geri dön.
            final ExoPlayer started = player;
            main.postDelayed(() -> {
                if (!clampUsed || heavyMode || !videoEnabled || started == null || player != started
                        || started.getPlaybackState() != Player.STATE_READY || !started.getPlayWhenReady()) return;
                DecoderCounters dc = started.getVideoDecoderCounters();
                if (dc == null || dc.renderedOutputBufferCount == 0) dropClamp();
            }, 8000);
        }, 600);
    }

    // Yazılıma düşüldüğünde: cihazın donanım çözücüsü bu biçimi/boyutu destekliyor mu?
    private String hardwareSupport(Format vf) {
        try {
            StringBuilder out = new StringBuilder();
            for (MediaCodecInfo i : MediaCodecSelector.DEFAULT.getDecoderInfos(vf.sampleMimeType, false, false)) {
                if (i.softwareOnly || i.capabilities == null) continue;
                android.media.MediaCodecInfo.VideoCapabilities v = i.capabilities.getVideoCapabilities();
                if (v == null) continue;
                if (out.length() > 0) out.append("; ");
                out.append(i.name).append(" max ").append(v.getSupportedWidths().getUpper())
                        .append('×').append(v.getSupportedHeights().getUpper())
                        .append(v.isSizeSupported(vf.width, vf.height) ? " (OK)" : " (X)");
            }
            return out.length() == 0 ? "-" : out.toString();
        } catch (Exception e) {
            return "?";
        }
    }

    // Yalnızca donanım çözücüler açıkça 4K altı bildiriyorsa "hayır". Boyut sorgusu ya da
    // en büyük genişlik 4K'ya yetiyorsa, liste boşsa veya sorgulanamazsa "evet" denir.
    private boolean can4k() {
        boolean found = false;
        try {
            for (String mime : new String[] {MimeTypes.VIDEO_H265, MimeTypes.VIDEO_H264}) {
                for (MediaCodecInfo i : MediaCodecSelector.DEFAULT.getDecoderInfos(mime, false, false)) {
                    if (i.softwareOnly || i.capabilities == null) continue;
                    android.media.MediaCodecInfo.VideoCapabilities v = i.capabilities.getVideoCapabilities();
                    if (v == null) continue;
                    found = true;
                    if (v.isSizeSupported(3840, 2160) || v.getSupportedWidths().getUpper() >= 3840) return true;
                }
            }
        } catch (Exception e) {
            return true;
        }
        return !found;
    }

    // Donanım çözücülerin (H.265/H.264) bildirdiği en büyük genişlik; okunamazsa 0.
    private int maxVideoWidth() {
        int max = 0;
        try {
            for (String mime : new String[] {MimeTypes.VIDEO_H265, MimeTypes.VIDEO_H264}) {
                for (MediaCodecInfo i : MediaCodecSelector.DEFAULT.getDecoderInfos(mime, false, false)) {
                    if (i.softwareOnly || i.capabilities == null) continue;
                    android.media.MediaCodecInfo.VideoCapabilities v = i.capabilities.getVideoCapabilities();
                    if (v != null) max = Math.max(max, v.getSupportedWidths().getUpper());
                }
            }
        } catch (Exception e) {
            return 0;
        }
        return max;
    }

    private void buildPlayer(boolean live, int bufMb, String alang, String slang, int liveStartMs) {
        releasePlayer();
        liveMode = live;
        final boolean heavy = heavyMode;
        dropped = 0;
        decoderName = "-";
        clampUsed = false;

        // Ses her zaman PCM'e çözülür (AC3/E-AC3/DTS HDMI'dan TV'ye ham gönderilmez):
        // ham gönderimde Android ses seviyesi işlemez (Mi Box 1. kademede bile yüksek çıkar).
        DefaultRenderersFactory rf = new DefaultRenderersFactory(appContext) {
            // Canlıda: Amlogic çözücüsü kareleri sabit bir gecikmeyle verdiğinde ExoPlayer'ın standart
            // "30 ms'den geç = at" kuralı karelerin ~%85'ini atıyordu (4K50'de ekrana ~7 kare/sn).
            // Canlıda yalnızca çok geç (>400 ms) kareler atılır; diğerleri geç de olsa gösterilir.
            @Override
            protected void buildVideoRenderers(Context context, int extensionRendererMode,
                                               MediaCodecSelector selector, boolean fallback,
                                               Handler handler,
                                               androidx.media3.exoplayer.video.VideoRendererEventListener listener,
                                               long joiningMs, ArrayList<androidx.media3.exoplayer.Renderer> out) {
                // Ses gecikmesi için görüntü saati kaydırılır; bu yüzden işleyici her iki modda da bizim.
                androidx.media3.exoplayer.mediacodec.DefaultMediaCodecAdapterFactory adapters =
                        new androidx.media3.exoplayer.mediacodec.DefaultMediaCodecAdapterFactory(context);
                // Canlı dışı mod: eşzamansız kuyruk eskisi gibi açık kalsın.
                if (compatCodec) adapters.forceDisableAsynchronous();
                else if (!heavy) adapters.forceEnableAsynchronous();
                out.add(new androidx.media3.exoplayer.video.MediaCodecVideoRenderer(
                        context,
                        adapters,
                        selector, joiningMs, fallback, handler, listener, 50) {
                    // ExoPlayer, donanım çözücü "bu boyutu desteklemiyorum" derse listeyi yeniden
                    // sıralayıp yazılım çözücüyü öne alır. Yazılım 4K'yı yetiştiremez; bu yüzden
                    // "Donanım" seçiliyse (ve "Otomatik"te 1080p üstünde) donanım yine ilk denenir.
                    // Yazılım çözücü listede yedek olarak kalır (donanım açılamazsa).
                    @Override
                    protected List<MediaCodecInfo> getDecoderInfos(MediaCodecSelector s, Format format,
                                                                  boolean secure)
                            throws androidx.media3.exoplayer.mediacodec.MediaCodecUtil.DecoderQueryException {
                        List<MediaCodecInfo> list = super.getDecoderInfos(s, format, secure);
                        boolean big = format.width > 1920 || format.height > 1080;
                        if (!"hw".equals(videoDec) && !("auto".equals(videoDec) && big)) return list;
                        List<MediaCodecInfo> sorted = new ArrayList<>();
                        for (MediaCodecInfo i : list) if (!i.softwareOnly) sorted.add(i);
                        for (MediaCodecInfo i : list) if (i.softwareOnly) sorted.add(i);
                        return sorted;
                    }

                    @Override
                    protected androidx.media3.exoplayer.mediacodec.MediaCodecAdapter.Configuration
                            getMediaCodecConfiguration(MediaCodecInfo codecInfo, Format format,
                                                       android.media.MediaCrypto crypto, float operatingRate) {
                        androidx.media3.exoplayer.mediacodec.MediaCodecAdapter.Configuration cfg =
                                super.getMediaCodecConfiguration(codecInfo, format, crypto, operatingRate);
                        clampSize(codecInfo, cfg.mediaFormat);
                        return cfg;
                    }

                    // Pozitif değer: görüntü öne alınır, yani ses geç duyulur. Ses hattına dokunulmaz.
                    // Tünelleme modunda kareleri donanım eşlediği için etkisi yoktur.
                    @Override
                    public void render(long positionUs, long elapsedRealtimeUs)
                            throws androidx.media3.exoplayer.ExoPlaybackException {
                        super.render(positionUs + audioDelayUs, elapsedRealtimeUs);
                    }

                    @Override
                    protected boolean shouldDropOutputBuffer(long earlyUs, long elapsedRealtimeUs,
                                                             boolean isLastBuffer) {
                        if (!heavy) return super.shouldDropOutputBuffer(earlyUs, elapsedRealtimeUs, isLastBuffer);
                        // Tanı: karelerin ortalama erkenlik/gecikmesi (panelde "A/V farkı").
                        lateAvgUs = lateAvgUs * 0.97 + earlyUs * 0.03;
                        // Ses yoksa eşlenecek bir şey yok: geciken kare de gösterilir.
                        return hasAudio && earlyUs < -400000;
                    }

                    // Anahtar kareye sıçrama sessiz 4K'da uzun donmalara yol açıyordu.
                    @Override
                    protected boolean shouldDropBuffersToKeyframe(long earlyUs, long elapsedRealtimeUs,
                                                                  boolean isLastBuffer) {
                        return (!heavy || hasAudio) && super.shouldDropBuffersToKeyframe(earlyUs, elapsedRealtimeUs, isLastBuffer);
                    }

                    // Gerçek kaynak FPS'i: çözücüye GİREN karelerin zaman damgalarından.
                    // Ekrana basılan kare sayısı (tünellemede eksik bildirilebiliyor) kullanılmaz.
                    @Override
                    protected void onQueueInputBuffer(androidx.media3.decoder.DecoderInputBuffer buffer) {
                        try {
                            super.onQueueInputBuffer(buffer);
                        } catch (Exception e) {
                            throw new RuntimeException(e);
                        }
                        if (heavy) sampleSourceFps(buffer.timeUs);
                    }
                });
            }

            @Override
            protected AudioSink buildAudioSink(Context context, boolean enableFloatOutput,
                                               boolean enableAudioTrackPlaybackParams) {
                return new DefaultAudioSink.Builder(context)
                        .setAudioCapabilities(AudioCapabilities.DEFAULT_AUDIO_CAPABILITIES)
                        .setEnableFloatOutput(enableFloatOutput)
                        .setEnableAudioTrackPlaybackParams(enableAudioTrackPlaybackParams)
                        .build();
            }
        }
                // FFmpeg eklentisi varsa, cihazin cozemedigi ses bicimleri icin yedek olarak kullanilir.
                .setExtensionRendererMode("sw".equals(audioDec)
                        ? DefaultRenderersFactory.EXTENSION_RENDERER_MODE_PREFER // önce FFmpeg
                        : DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON)
                .setEnableDecoderFallback(true)
                // Video her zaman donanım çözücüyle açılır (varsayılan sıra); açılamazsa çözücü yedeği devreye girer.
                // Kullanıcı "Yazılım" seçerse yazılım çözücü öne alınır.
                .setMediaCodecSelector((mimeType, requiresSecure, requiresTunneling) -> {
                    List<MediaCodecInfo> all = MediaCodecSelector.DEFAULT
                            .getDecoderInfos(mimeType, requiresSecure, requiresTunneling);
                    // Ses de varsayılan olarak donanımla başlar (cihazda yoksa yazılım kullanılır).
                    String want = MimeTypes.isVideo(mimeType) ? videoDec : audioDec;
                    boolean preferSoft = "sw".equals(want);
                    // Video "Otomatik": sıraya dokunulmaz (4K için aşağıdaki getDecoderInfos karar verir).
                    if (all.size() < 2 || (MimeTypes.isVideo(mimeType) && "auto".equals(want))) return all;
                    // Seçilen tür öne alınır; diğeri yedek olarak sonda kalır.
                    List<MediaCodecInfo> out = new ArrayList<>();
                    for (MediaCodecInfo i : all) if (i.softwareOnly == preferSoft) out.add(i);
                    for (MediaCodecInfo i : all) if (i.softwareOnly != preferSoft) out.add(i);
                    return out;
                })
                ;
        // MediaCodec kuyruğu ayrı iş parçacığında: eski Android'lerde (API<31) filmde kare düşürmeyi azaltır.
        // Canlıda zorlanmaz: Amlogic 4K HEVC çözücüsünde eşzamansız kuyruk, TiviMate'in (varsayılan
        // ExoPlayer) sorunsuz oynattığı yayında bile kare atmaya yol açabiliyor.
        if (!heavy && !compatCodec) rf.forceEnableMediaCodecAsynchronousQueueing();

        int maxBytes = Math.max(16, bufMb) * 1024 * 1024;
        // Canlıda başlangıç tamponu: büyüdükçe takılma azalır, kanal açılışı biraz yavaşlar.
        int afterRebuffer = Math.round(liveStartMs * 1.5f);
        int liveMin = Math.max(10000, afterRebuffer);
        int liveMax = Math.max(30000, liveMin + 10000);
        DefaultLoadControl lc = live
                ? new DefaultLoadControl.Builder()
                        .setBufferDurationsMs(liveMin, liveMax, liveStartMs, afterRebuffer)
                        .setTargetBufferBytes(maxBytes)
                        .setPrioritizeTimeOverSizeThresholds(false)
                        .build()
                : new DefaultLoadControl.Builder()
                        .setBufferDurationsMs(20000, 60000, 1000, 5000)
                        .setTargetBufferBytes(maxBytes)
                        .setPrioritizeTimeOverSizeThresholds(false)
                        .build();

        httpFactory = new DefaultHttpDataSource.Factory()
                .setAllowCrossProtocolRedirects(true)
                .setTransferListener(netListener)
                .setConnectTimeoutMs(12000)
                .setReadTimeoutMs(live ? 10000 : 15000)
                .setUserAgent("Mozilla/5.0 (Linux; Android 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0 Safari/537.36");

        // Canli MPEG-TS: yalnizca gercek (IDR) anahtar karelerden baslanir. IDR olmayan kareleri
        // anahtar kare saymak, kare atlandiginda goruntunun blok blok bozulmasina yol aciyordu.
        DefaultExtractorsFactory extractors = new DefaultExtractorsFactory();

        DefaultMediaSourceFactory msf = new DefaultMediaSourceFactory(
                new DefaultDataSource.Factory(appContext, httpFactory), extractors);
        msf.setLoadErrorHandlingPolicy(new DefaultLoadErrorHandlingPolicy(6));

        mediaFactory = msf;
        audioDecoder = "-"; // yalnızca yeni oynatıcıda: yeniden kullanılan çözücü tekrar bildirmez
        player = new ExoPlayer.Builder(appContext, rf)
                .setMediaSourceFactory(msf)
                .setLoadControl(lc)
                .setAudioAttributes(new AudioAttributes.Builder()
                        .setUsage(C.USAGE_MEDIA)
                        .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
                        .build(), true)
                .setHandleAudioBecomingNoisy(false)
                .build();

        TrackSelectionParameters.Builder tp = player.getTrackSelectionParameters().buildUpon();
        if (!alang.isEmpty()) tp.setPreferredAudioLanguage(alang);
        if (!slang.isEmpty()) tp.setPreferredTextLanguage(slang);
        // Altyazı dili seçilmemişse altyazı kapalı başlar.
        tp.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, slang.isEmpty());
        tp.setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, !videoEnabled);
        // Çözücünün çıkış biçimi (renk aktarımı / standart) her karede değil, biçim değişince okunur.
        player.setVideoFrameMetadataListener(new VideoFrameMetadataListener() {
            @Override
            public void onVideoFrameAboutToBeRendered(long presentationTimeUs, long releaseTimeNs,
                                                      Format format, android.media.MediaFormat mf) {
                if (mf == null || mf == lastOutFmt) return;
                lastOutFmt = mf;
                try {
                    int tr = mf.containsKey(android.media.MediaFormat.KEY_COLOR_TRANSFER)
                            ? mf.getInteger(android.media.MediaFormat.KEY_COLOR_TRANSFER) : -1;
                    int st = mf.containsKey(android.media.MediaFormat.KEY_COLOR_STANDARD)
                            ? mf.getInteger(android.media.MediaFormat.KEY_COLOR_STANDARD) : -1;
                    boolean hasStatic = mf.containsKey(android.media.MediaFormat.KEY_HDR_STATIC_INFO);
                    boolean sdrOut = tr == android.media.MediaFormat.COLOR_TRANSFER_SDR_VIDEO
                            || tr == android.media.MediaFormat.COLOR_TRANSFER_LINEAR;
                    boolean h = tr == android.media.MediaFormat.COLOR_TRANSFER_ST2084
                            || tr == android.media.MediaFormat.COLOR_TRANSFER_HLG
                            || (hasStatic && !sdrOut);
                    codecSdr = sdrOut && !h;
                    codecInfo = "out(transfer=" + tr + " std=" + st + (hasStatic ? " static" : "") + ")";
                    if (h != codecHdr) {
                        codecHdr = h;
                        main.post(new Runnable() {
                            public void run() { emitHdrIfChanged(); }
                        });
                    }
                } catch (Throwable ignored) {
                }
            }
        });
        player.setTrackSelectionParameters(tp.build());

        player.addListener(new Player.Listener() {
            @Override
            public void onRenderedFirstFrame() {
                firstFrame = true;
                emitHdrIfChanged();
            }

            @Override
            public void onPlaybackStateChanged(int state) {
                emitState();
            }

            @Override
            public void onPlayWhenReadyChanged(boolean playWhenReady, int reason) {
                emitState();
            }

            @Override
            public void onTracksChanged(@NonNull Tracks tracks) {
                hasAudio = !silentActive && tracks.isTypeSelected(C.TRACK_TYPE_AUDIO);
                if (heavyMode && !silentActive && currentUrl != null && !currentUrl.equals(silentFailedUrl)
                        && tracks.containsType(C.TRACK_TYPE_VIDEO) && !tracks.containsType(C.TRACK_TYPE_AUDIO)) {
                    final String quiet = currentUrl;
                    silentUrl = quiet;
                    main.post(() -> {
                        if (reopenLast != null && player != null && quiet.equals(currentUrl)
                                && player.getPlaybackState() != Player.STATE_IDLE) reopenLast.run();
                    });
                }
                emitTracks();
                emitHdrIfChanged();
            }

            // Flutter Texture modunda PlayerView'ın SubtitleView'ı yok: metin altyazıları Flutter'a gider.
            @Override
            public void onCues(@NonNull CueGroup cueGroup) {
                StringBuilder sb = new StringBuilder();
                for (Cue c : cueGroup.cues) {
                    if (c.text == null) continue;
                    if (sb.length() > 0) sb.append('\n');
                    sb.append(c.text.toString());
                }
                Map<String, Object> m = new HashMap<>();
                m.put("t", "cues");
                m.put("text", sb.toString());
                emit(m);
            }

            @Override
            public void onVideoSizeChanged(@NonNull VideoSize size) {
                Map<String, Object> m = new HashMap<>();
                m.put("t", "size");
                boolean hdr = currentHdr();
                lastHdr = hdr ? 1 : 0;
                m.put("hdr", hdr);
                m.put("w", size.width);
                m.put("h", size.height);
                m.put("par", (double) size.pixelWidthHeightRatio);
                emit(m);
            }

            @Override
            public void onPlayerError(@NonNull PlaybackException e) {
                if (silentActive) { // boş ses bu cihazda çalışmadıysa bir sonraki açılışta eklenmez
                    silentFailedUrl = currentUrl;
                    silentUrl = null;
                }
                if (e.errorCode == PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW && player != null) {
                    player.seekToDefaultPosition();
                    player.prepare();
                    return;
                }
                // Uzantisiz adres aslinda HLS (m3u8) olabilir: bir kez HLS olarak dene.
                if (e.errorCode == PlaybackException.ERROR_CODE_PARSING_CONTAINER_UNSUPPORTED
                        && !hlsTried && currentUrl != null && player != null) {
                    hlsTried = true;
                    player.setMediaItem(new MediaItem.Builder()
                            .setUri(currentUrl)
                            .setMimeType(MimeTypes.APPLICATION_M3U8)
                            .build());
                    player.prepare();
                    player.setPlayWhenReady(true);
                    return;
                }
                if (clampUsed && e.errorCode >= 4000 && e.errorCode < 5000) {
                    dropClamp();
                    return;
                }
                Map<String, Object> m = new HashMap<>();
                m.put("t", "error");
                m.put("code", e.errorCode);
                m.put("msg", e.getErrorCodeName() + ": " + e.getMessage());
                emit(m);
            }
        });

        player.addAnalyticsListener(new AnalyticsListener() {
            public void onDroppedVideoFrames(AnalyticsListener.EventTime eventTime, int droppedFrames, long elapsedMs) {
                dropped += droppedFrames;
            }

            public void onAudioDecoderInitialized(AnalyticsListener.EventTime eventTime, String name,
                                                  long initializedTimestampMs, long initializationDurationMs) {
                audioDecoder = name;
            }

            public void onVideoInputFormatChanged(AnalyticsListener.EventTime eventTime, Format format,
                                                  androidx.media3.exoplayer.DecoderReuseEvaluation reuse) {
                emitHdrIfChanged();
                // Deneme: canlı 4K 10-bit yayında tünelli oynatma (görüntü/ses eşlemesi ve kare
                // zamanlaması donanımda). Zayıf Amlogic kutularda ExoPlayer'ın kare atma mantığını aşar.
                if (liveMode && format != null && format.height >= 2000 && player != null) {
                    boolean ten = (format.colorInfo != null && format.colorInfo.lumaBitdepth == 10)
                            || (format.codecs != null && (format.codecs.startsWith("hvc1.2")
                                || format.codecs.startsWith("hev1.2")));
                    if (ten) {
                        tunnelPrefs().edit().putBoolean(currentUrl, true).apply();
                        if (!heavyMode) {
                            // İlk kez görülen 4K 10-bit kanal: oynatıcıyı 4K ayarlarıyla baştan kur.
                            final String url4k = currentUrl;
                            main.post(() -> {
                                if (reopenLast != null && player != null && url4k.equals(currentUrl)
                                        && player.getPlaybackState() != Player.STATE_IDLE) reopenLast.run();
                            });
                            return;
                        }
                        // Küçük önizleme Flutter dokusuna çizer; tünelleme orada görüntü vermez.
                        if (underlay != null && underlayReady) setTunnel(true);
                    }
                }
            }

            public void onVideoCodecError(AnalyticsListener.EventTime eventTime, Exception error) {
                retryHardware(error);
            }

            public void onVideoDecoderInitialized(AnalyticsListener.EventTime eventTime, String name,
                                                  long initializedTimestampMs, long initializationDurationMs) {
                decoderName = name;
                videoInitAt = SystemClock.uptimeMillis();
                decoderInited = true;
                decoderOnUnderlay = underlay != null && underlayReady;
            }
        });

        for (PlayerView v : views) v.setPlayer(player);
        if (underlay != null) player.setVideoSurfaceView(underlay);
        else if (views.isEmpty() && texSurface != null) player.setVideoSurface(texSurface);
        main.removeCallbacks(ticker);
        main.postDelayed(ticker, 500);
    }

    /**
     * HDR film/dizi: çözücü Flutter dokusuyla açıldıysa (HDR bilgisi ancak ilk karelerde belli olur)
     * yüzeyi çalışırken değiştirmek çözücüyü HDR moduna almaz. Bu yüzden SurfaceView hazır olunca
     * oynatma kaldığı yerden yeniden hazırlanır; çözücü baştan SurfaceView ile kurulur.
     */
    private void restartOnUnderlayIfNeeded() {
        if (player == null || liveMode || underlay == null || !underlayReady) return;
        if (!decoderInited || decoderOnUnderlay) return;
        int st = player.getPlaybackState();
        if (st == Player.STATE_IDLE || st == Player.STATE_ENDED) return;
        long pos = player.getCurrentPosition();
        boolean play = player.getPlayWhenReady();
        decoderInited = false;
        decoderOnUnderlay = false;
        lastOutFmt = null;
        player.stop();
        player.prepare();
        // Canlı yayında eski konuma atlanmaz: doğrudan canlı noktadan başlanır (bekleme olmaz).
        if (liveMode) player.seekToDefaultPosition(); else player.seekTo(pos);
        player.setPlayWhenReady(play);
    }

    // VP9 film/dizi: çözücü sarmadan sonra takılabiliyor. Sararken yayın yerinde yenilenir
    // (kapat-aç gibi): çözücü bırakılır ve hedef konumda yeniden hazırlanır.
    private void seekSafe(long ms) {
        Format vf = player.getVideoFormat();
        if (liveMode || vf == null || !MimeTypes.VIDEO_VP9.equals(vf.sampleMimeType)
                || player.getPlaybackState() == Player.STATE_IDLE) {
            player.seekTo(ms);
            return;
        }
        boolean play = player.getPlayWhenReady();
        lastOutFmt = null;
        player.stop();
        player.seekTo(ms);
        player.prepare();
        player.setPlayWhenReady(play);
    }

    // HDR / 4K 10-bit için Flutter yüzeyinin arkasına SurfaceView ekler.
    private void addUnderlay(android.widget.FrameLayout.LayoutParams lp) {
        // Canlıda alt katmanı yalnızca Dart tarafı ister (yalnızca ağır 4K 10-bit yayın).
        underlay = new android.view.SurfaceView(activity);
        underlayReady = false;
        underlay.getHolder().addCallback(new android.view.SurfaceHolder.Callback() {
            @Override
            public void surfaceCreated(android.view.SurfaceHolder holder) {
                underlayReady = true;
                if (liveMode && currentUrl != null && tunnelPrefs().getBoolean(currentUrl, false)) setTunnel(true);
                restartOnUnderlayIfNeeded();
            }

            @Override
            public void surfaceChanged(android.view.SurfaceHolder holder, int f, int w, int h) {
            }

            @Override
            public void surfaceDestroyed(android.view.SurfaceHolder holder) {
                underlayReady = false;
            }
        });
        ((android.view.ViewGroup) activity.findViewById(android.R.id.content))
                .addView(underlay, 0, lp);
        if (player != null) player.setVideoSurfaceView(underlay);
    }

    private void removeUnderlay() {
        savedUnderlayLp = null;
        if (underlay == null) return;
        setTunnel(false);
        if (player != null) {
            player.clearVideoSurfaceView(underlay);
            if (texSurface != null) player.setVideoSurface(texSurface);
        }
        android.view.ViewParent p = underlay.getParent();
        if (p instanceof android.view.ViewGroup) ((android.view.ViewGroup) p).removeView(underlay);
        underlay = null;
    }

    // Otomatik kare hızı (AFR): canlı 4K'da kaynak kare hızına (ör. 50 fps) tam katı olan bir ekran
    // modu varsa ona geçilir; 50 fps'i 60 Hz'de göstermek periyodik takılma (judder) yapar.
    private volatile double lateAvgUs = 0;
    private volatile boolean afrDone = true;
    private int afrN = 0;
    private final long[] afrPts = new long[120];
    private double sourceFps = 0;

    // Kapalı: ekran modu değişimi TV'de siyah ekran ve ardından kasmaya yol açıyordu.
    private static final boolean AFR_ENABLED = false;

    private void resetAfr() {
        sourceFps = 0;
        afrN = 0;
        afrDone = !liveMode; // FPS ölçümü her canlı kanalda çalışır
    }

    private void applyAutoFrameRate(double rawFps, int videoHeight) {
        try {
            if (!AFR_ENABLED || activity == null || !liveMode || videoHeight < 2000
                    || android.os.Build.VERSION.SDK_INT < 23) return;
            double[] std = {23.976, 24.0, 25.0, 29.97, 30.0, 50.0, 59.94, 60.0};
            double fps = 0;
            for (double f : std) if (Math.abs(rawFps - f) < 1.2) { fps = f; break; }
            if (fps <= 0) return;
            android.view.Display d = activity.getWindowManager().getDefaultDisplay();
            android.view.Display.Mode cur = d.getMode();
            android.view.Display.Mode best = null;
            float bestHz = 0;
            for (android.view.Display.Mode m : d.getSupportedModes()) {
                if (m.getPhysicalWidth() != cur.getPhysicalWidth()
                        || m.getPhysicalHeight() != cur.getPhysicalHeight()) continue;
                for (int k = 1; k <= 4; k++) {
                    if (Math.abs(m.getRefreshRate() / k - fps) < 0.12
                            && m.getRefreshRate() <= 60.5f && m.getRefreshRate() > bestHz) {
                        bestHz = m.getRefreshRate();
                        best = m;
                    }
                }
            }
            if (best == null || best.getModeId() == cur.getModeId()) return;
            android.view.Window w = activity.getWindow();
            android.view.WindowManager.LayoutParams lp = w.getAttributes();
            lp.preferredDisplayModeId = best.getModeId();
            w.setAttributes(lp);
        } catch (Throwable ignored) {
        }
    }

    // Kareler çözücüye karışık sırayla girer (B kareleri): 120 damga toplanıp sıralanır.
    private void sampleSourceFps(long ptsUs) {
        if (afrDone || afrN >= afrPts.length) return;
        afrPts[afrN++] = ptsUs;
        if (afrN < afrPts.length) return;
        long[] c = afrPts.clone();
        java.util.Arrays.sort(c);
        long[] d = new long[c.length - 1];
        for (int i = 0; i < d.length; i++) d[i] = c[i + 1] - c[i];
        java.util.Arrays.sort(d);
        long med = d[d.length / 2];
        afrDone = true;
        if (med <= 0) return;
        final double fps = 1e6 / (double) med;
        main.post(new Runnable() {
            public void run() {
                sourceFps = snapFps(fps);
                Format vf = player == null ? null : player.getVideoFormat();
                if (vf != null) applyAutoFrameRate(fps, vf.height);
            }
        });
    }

    private void restoreFrameRate() {
        try {
            if (activity == null || android.os.Build.VERSION.SDK_INT < 23) return;
            android.view.Window w = activity.getWindow();
            android.view.WindowManager.LayoutParams lp = w.getAttributes();
            if (lp.preferredDisplayModeId != 0) {
                lp.preferredDisplayModeId = 0;
                w.setAttributes(lp);
            }
        } catch (Throwable ignored) {
        }
    }

    private void releasePlayer() {
        codecReleased = false;
        liveReleased = false;
        main.removeCallbacks(ticker);
        for (PlayerView v : views) v.setPlayer(null);
        if (player != null) {
            try {
                player.release();
            } catch (Throwable ignored) {
            }
            player = null;
        }
        playerKey = "";
    }

    private void open(String url, Map<String, String> headers, boolean live, int bufMb,
                      String alang, String slang, int liveStartMs) {
        if (url == null) return;
        if (inBackground) {
            boolean same = url.equals(currentUrl);
            // Durdurulmuş filmin aynısı isteniyorsa konumu zaten oynatıcıda duruyor.
            if (same && !live && codecReleased) return;
            long at = same && !live && player != null ? player.getCurrentPosition() : 0;
            if (same && !live && at == 0) at = pendingSeekMs;
            releasePlayer();
            currentUrl = url;
            liveMode = live;
            pendingSeekMs = at;
            livePlayWhenReady = true;
            liveReleased = true; // dönüşte reopenLast ile kurulur
            reopenLast = () -> open(url, headers, live, bufMb, alang, slang, liveStartMs);
            return;
        }
        heavyMode = live && tunnelPrefs().getBoolean(url, false);
        reopenLast = () -> open(url, headers, live, bufMb, alang, slang, liveStartMs);
        compatCodec = url.equals(compatUrl);
        if (!compatCodec) hwError = "";
        String key = heavyMode + "|" + live + "|" + bufMb + "|" + alang + "|" + slang + "|" + liveStartMs
                + "|" + videoDec + "|" + audioDec + "|" + compatCodec;
        if (live && !heavyMode) removeUnderlay(); // 4K 10-bit dışında canlı: Flutter Texture
        if (player == null || !key.equals(playerKey)) {
            buildPlayer(live, bufMb, alang, slang, liveStartMs);
            playerKey = key;
        }
        decoderInited = false;
        decoderOnUnderlay = false;
        resetAfr();
        // Basliklar (User-Agent dahil) bir sonraki yuklemelere uygulanir.
        Map<String, String> props = new HashMap<>();
        if (headers != null) {
            for (Map.Entry<String, String> e : headers.entrySet()) {
                if ("User-Agent".equalsIgnoreCase(e.getKey())) {
                    httpFactory.setUserAgent(e.getValue());
                } else {
                    props.put(e.getKey(), e.getValue());
                }
            }
        }
        httpFactory.setDefaultRequestProperties(props);

        MediaItem.Builder mib = new MediaItem.Builder().setUri(url);
        if (url.toLowerCase().contains(".m3u8")) mib.setMimeType(MimeTypes.APPLICATION_M3U8);
        if (live) {
            mib.setLiveConfiguration(new MediaItem.LiveConfiguration.Builder()
                    .setMinPlaybackSpeed(1.0f)
                    .setMaxPlaybackSpeed(1.0f)
                    .build());
        }
        dropped = 0;
        hasAudio = false;
        audioProblem = "";
        contentBytes = 0;
        rateMbps = 0;
        rateTime = 0;
        // Yeni film / bölüm / kanal: önceki yayında yapılan altyazı seçimi taşınmaz.
        if (!url.equals(currentUrl)) {
            player.setTrackSelectionParameters(player.getTrackSelectionParameters().buildUpon()
                    .clearOverridesOfType(C.TRACK_TYPE_TEXT)
                    .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, slang.isEmpty())
                    .build());
        }
        currentUrl = url;
        hlsTried = url.toLowerCase().contains(".m3u8");
        lastRendered = 0;
        lastRenderTime = 0;
        measuredFps = 0;
        firstFrame = false;
        lastHdr = -1;
        hdrInfo = "";
        codecHdr = false;
        codecSdr = false;
        codecInfo = "";
        lastOutFmt = null;
        videoSeen = false;
        videoMime = "";
        noFrameSince = 0;
        videoProblemSent = false;
        videoUnsupported = false;
        videoInitAt = 0;
        readySince = 0;
        readyRendered = 0;
        player.setPlaybackSpeed(1.0f);
        setTunnel(false); // SurfaceView hazır olunca açılır
        silentActive = heavyMode && url.equals(silentUrl);
        if (silentActive) {
            player.setMediaSource(new androidx.media3.exoplayer.source.MergingMediaSource(
                    mediaFactory.createMediaSource(mib.build()),
                    new androidx.media3.exoplayer.source.SilenceMediaSource(24L * 3600 * 1000000)));
        } else {
            player.setMediaItem(mib.build());
        }
        player.prepare();
        player.setPlayWhenReady(true);
    }

    private void emitState() {
        if (player == null) return;
        int st = player.getPlaybackState();
        Map<String, Object> m = new HashMap<>();
        m.put("t", "state");
        m.put("playing", player.getPlayWhenReady() && st != Player.STATE_ENDED);
        m.put("buffering", st == Player.STATE_BUFFERING);
        m.put("ended", st == Player.STATE_ENDED);
        emit(m);
    }

    private void sendPos() {
        if (player == null || sink == null) return;
        long d = player.getDuration();
        if (d == C.TIME_UNSET || d < 0 || player.isCurrentMediaItemLive()) d = 0;
        Map<String, Object> m = new HashMap<>();
        m.put("t", "pos");
        m.put("p", Math.max(0L, player.getCurrentPosition()));
        m.put("d", d);
        m.put("b", Math.max(0L, player.getBufferedPosition()));
        emit(m);
    }

    // ------------------------------------------------------------ izler

    private String titleOf(Format f, int type) {
        List<String> parts = new ArrayList<>();
        if (f.label != null && !f.label.isEmpty()) parts.add(f.label);
        if (type == C.TRACK_TYPE_AUDIO) {
            String codec = shortMime(f.sampleMimeType);
            if (!codec.isEmpty()) parts.add(codec);
            if (f.channelCount > 0) {
                parts.add(f.channelCount == 6 ? "5.1" : (f.channelCount == 8 ? "7.1" : f.channelCount + "ch"));
            }
        }
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < parts.size(); i++) {
            if (i > 0) sb.append(" ");
            sb.append(parts.get(i));
        }
        return sb.toString();
    }

    // ------------------------------------------------------------ HDR tespiti

    /** Tek bir video biçiminin HDR olup olmadığına karar verir; nedeni info'ya yazar. */
    private boolean formatIsHdr(Format f, StringBuilder info) {
        if (f == null) return false;
        ColorInfo ci = f.colorInfo;
        int tr = ci == null ? Format.NO_VALUE : ci.colorTransfer;
        int cs = ci == null ? Format.NO_VALUE : ci.colorSpace;
        int bd = ci == null ? Format.NO_VALUE : ci.lumaBitdepth;
        String codecs = f.codecs == null ? "" : f.codecs.toLowerCase();
        String mime = f.sampleMimeType == null ? "" : f.sampleMimeType;
        info.append("mime=").append(shortMime(mime)).append(" codecs=").append(codecs.isEmpty() ? "-" : codecs)
                .append(" transfer=").append(tr).append(" space=").append(cs).append(" bit=").append(bd);
        // 1) Açık HDR işareti.
        if (tr == C.COLOR_TRANSFER_ST2084 || tr == C.COLOR_TRANSFER_HLG) return true;
        // 2) Dolby Vision (profil 5 ayrı mime, profil 7/8 hevc içinde dvh1/dvhe).
        if ("video/dolby-vision".equals(mime) || codecs.startsWith("dvh1") || codecs.startsWith("dvhe")
                || codecs.startsWith("dav1")) return true;
        // 3) Açıkça SDR işaretliyse: SDR (10 bit ve BT.2020 SDR dahil).
        boolean explicitSdr = tr == C.COLOR_TRANSFER_SDR || tr == C.COLOR_TRANSFER_GAMMA_2_2
                || tr == C.COLOR_TRANSFER_LINEAR;
        if (explicitSdr) return false;
        // 4) HDR statik üstveri (mastering / MaxCLL) varsa HDR.
        if (ci != null && ci.hdrStaticInfo != null) return true;
        // Yalnızca "10 bit" ya da "BT.2020" HDR kanıtı sayılmaz: 10 bit SDR 4K filmler yaygındır
        // ve eskiden hepsi yanlışlıkla HDR rozeti alıyordu. Kesin bilgi ilk karede çözücü
        // çıkışından (PQ/HLG) gelir.
        return false;
    }

    /** Çalan videonun HDR olup olmadığı: önce çözücü biçimi, yoksa seçili video izi. */
    private boolean currentHdr() {
        if (player == null) return false;
        StringBuilder info = new StringBuilder();
        boolean hdr = formatIsHdr(player.getVideoFormat(), info);
        if (!hdr) {
            try {
                for (Tracks.Group g : player.getCurrentTracks().getGroups()) {
                    if (g.getType() != C.TRACK_TYPE_VIDEO) continue;
                    for (int i = 0; i < g.length; i++) {
                        if (!g.isTrackSelected(i)) continue;
                        StringBuilder t = new StringBuilder();
                        if (formatIsHdr(g.getTrackFormat(i), t)) {
                            hdr = true;
                            info.setLength(0);
                            info.append(t);
                        } else if (info.length() == 0) {
                            info.append(t);
                        }
                    }
                }
            } catch (Throwable ignored) {
            }
        }
        if (codecHdr) hdr = true;
        else if (codecSdr) hdr = false; // çözücü çıkışı SDR dedi: biçim tahminini geçersiz kıl
        hdrInfo = info.toString() + (codecInfo.isEmpty() ? "" : " " + codecInfo);
        return hdr;
    }

    /** HDR durumu değiştiyse Dart'a haber verir (video boyutu değişmese de). */
    private void emitHdrIfChanged() {
        boolean hdr = currentHdr();
        int v = hdr ? 1 : 0;
        if (v == lastHdr) return;
        lastHdr = v;
        Map<String, Object> m = new HashMap<>();
        m.put("t", "hdr");
        m.put("hdr", hdr);
        emit(m);
    }

    private String shortMime(String mime) {
        if (mime == null) return "";
        switch (mime) {
            case MimeTypes.AUDIO_AC3: return "AC3";
            case MimeTypes.AUDIO_E_AC3: return "E-AC3";
            case MimeTypes.AUDIO_AAC: return "AAC";
            case MimeTypes.AUDIO_MPEG: return "MP3";
            case MimeTypes.AUDIO_MPEG_L2: return "MP2";
            case MimeTypes.AUDIO_MPEG_L1: return "MP1";
            case MimeTypes.AUDIO_DTS: return "DTS";
            case MimeTypes.AUDIO_OPUS: return "Opus";
            case MimeTypes.VIDEO_H264: return "h264";
            case MimeTypes.VIDEO_H265: return "hevc";
            case MimeTypes.VIDEO_VP9: return "vp9";
            case MimeTypes.VIDEO_AV1: return "av1";
            case MimeTypes.VIDEO_MPEG2: return "mpeg2";
            default: return mime.substring(mime.indexOf('/') + 1);
        }
    }

    // Film/dizide: video izi var, oynatma hazır ve çalıyor ama 4 sn'dir tek kare bile çizilmedi
    // (cihazın donanım çözücüsü bu videoyu açamıyor; ses gelir, görüntü gelmez).
    // Görüntüsü bir kez sağlıklı oynamış adres: sonradaki duraklama (sarma, yavaş sunucu)
    // "görüntü çözülemiyor" sayılmaz.
    private final java.util.Set<String> shownUrls = new java.util.HashSet<>();
    private long problemRendered = 0;

    private void checkVideo() {
        if (player == null || liveMode || !videoSeen) return;
        if (videoProblemSent) { // uyarıdan sonra görüntü geldiyse uyarıyı kaldır
            DecoderCounters c = player.getVideoDecoderCounters();
            if (c == null) return;
            c.ensureUpdated();
            if (c.renderedOutputBufferCount < problemRendered) problemRendered = 0;
            if (c.renderedOutputBufferCount - problemRendered >= 24) {
                videoProblemSent = false;
                shownUrls.add(currentUrl);
                Map<String, Object> ok = new HashMap<>();
                ok.put("t", "videoOk");
                emit(ok);
            }
            return;
        }
        if (shownUrls.contains(currentUrl)) return;
        long now = SystemClock.uptimeMillis();
        boolean playing = player.getPlayWhenReady();
        boolean ready = player.getPlaybackState() == Player.STATE_READY && playing;

        // (1) Asıl kontrol: oynatma "hazır ve çalıyor" iken ekrana gerçekten kare çizilmiyor mu?
        // Ses geldiği için oynatıcı çalışıyor görünür; ama çözücü kare vermiyorsa görüntü yoktur.
        // (İlk kare bir kez çizilmiş olsa bile, sonrası gelmiyorsa yakalanır.)
        DecoderCounters dc = player.getVideoDecoderCounters();
        long rendered = 0;
        if (dc != null) {
            dc.ensureUpdated();
            rendered = dc.renderedOutputBufferCount;
        }
        if (!ready) {
            readySince = 0;
        } else if (readySince == 0) {
            readySince = now;
            readyRendered = rendered;
        } else if (now - readySince >= 2500) {
            Format vf = player.getVideoFormat();
            double src = (vf == null || vf.frameRate <= 0) ? 24.0 : Math.min(vf.frameRate, 30.0);
            int h = vf == null ? 0 : vf.height;
            double secs = (now - readySince) / 1000.0;
            long got = rendered - readyRendered;
            // SD/HD'de beklenen kare sayısının dörtte birinden azsa bozuk say; daha büyük
            // videoda (4K) yalnızca neredeyse hiç kare yoksa (yavaş cihaz ile karıştırma).
            double need = (h > 0 && h <= 1080) ? Math.max(2.0, src * secs * 0.25) : 2.0;
            if (got < need) {
                sendVideoProblem();
                return;
            }
            shownUrls.add(currentUrl);
            // Sağlıklı: pencereyi kaydır (sonradan donarsa da yakalanır).
            readySince = now;
            readyRendered = rendered;
        }

        // (2) Çözücü açıldı ama 5 sn'dir tek kare çizilmedi (durumdan bağımsız).
        if (!firstFrame && videoInitAt != 0) {
            if (!playing) {
                videoInitAt = now;
            } else if (now - videoInitAt >= 5000 && player.getTotalBufferedDuration() >= 2000) {
                // Veri yoksa sorun çözücüde değil, sunucuda: tampon varken karar verilir.
                sendVideoProblem();
            }
        }

        // (3) Çözücü açık, oynatma istendi, ama 7 sn'dir (neredeyse) hiç kare çizilmedi: durum "yükleniyor"
        // kalsa da, ilk kare bir kez çizilmiş olsa da yakalanır (XviD/MPEG-4 gibi bozuk çıkışlar).
        // Çözücü ancak veri geldikten sonra açıldığı için bu, yavaş ağ ile karışmaz.
        if (firstFrame && videoInitAt != 0) {
            if (!playing) {
                videoInitAt = now;
            } else if (now - videoInitAt >= 7000 && rendered < 2) {
                sendVideoProblem();
            }
        }
    }

    // 1080p üstü video hiç kare vermediyse: uyarıdan önce bir kez "uyumlu mod"da
    // (donanıma sınırı içinde boyut bildirerek, bkz. clampSize) baştan denenir.
    private boolean retryBigVideo() {
        final String url = currentUrl;
        Format vf = player == null ? null : player.getVideoFormat();
        if (vf == null || url == null || (vf.width <= 1920 && vf.height <= 1080)
                || "sw".equals(videoDec) || url.equals(compatUrl) || url.equals(clampFailedUrl)
                || reopenLast == null) return false;
        compatUrl = url;
        long pos = player.getCurrentPosition();
        releasePlayer();
        reopenLast.run();
        if (pos > 0 && player != null) player.seekTo(pos);
        return true;
    }

    private void sendVideoProblem() {
        if (retryBigVideo()) return;
        videoProblemSent = true;
        DecoderCounters c = player == null ? null : player.getVideoDecoderCounters();
        problemRendered = c == null ? 0 : c.renderedOutputBufferCount;
        Map<String, Object> m = new HashMap<>();
        m.put("t", "videoProblem");
        m.put("mime", videoMime);
        Format vf = player == null ? null : player.getVideoFormat();
        m.put("h", vf == null ? 0 : vf.height);
        emit(m);
    }

    private void emitTracks() {
        if (player == null) return;
        List<Map<String, Object>> audio = new ArrayList<>();
        List<Map<String, Object>> text = new ArrayList<>();
        List<Tracks.Group> groups = player.getCurrentTracks().getGroups();
        boolean audioSeen = false;
        boolean audioSelected = false;
        String audioMime = "";
        int videoGroups = 0;
        boolean videoSelected = false;
        int videoH = 0;
        for (int gi = 0; gi < groups.size(); gi++) {
            Tracks.Group g = groups.get(gi);
            int type = g.getType();
            if (type == C.TRACK_TYPE_VIDEO && g.length > 0) {
                videoSeen = true;
                videoGroups++;
                if (g.isSelected()) videoSelected = true;
                if (videoH == 0) videoH = g.getTrackFormat(0).height;
                if (videoMime.isEmpty()) videoMime = shortMime(g.getTrackFormat(0).sampleMimeType);
                continue;
            }
            if (type != C.TRACK_TYPE_AUDIO && type != C.TRACK_TYPE_TEXT) continue;
            for (int ti = 0; ti < g.length; ti++) {
                Format f = g.getTrackFormat(ti);
                if (type == C.TRACK_TYPE_AUDIO) {
                    audioSeen = true;
                    if (audioMime.isEmpty()) audioMime = shortMime(f.sampleMimeType);
                    if (g.isTrackSelected(ti)) audioSelected = true;
                }
                if (!g.isTrackSupported(ti, true)) continue;
                Map<String, Object> t = new HashMap<>();
                t.put("id", gi + ":" + ti);
                t.put("title", titleOf(f, type));
                t.put("lang", f.language == null ? "" : f.language);
                t.put("sel", g.isTrackSelected(ti));
                if (type == C.TRACK_TYPE_AUDIO) audio.add(t); else text.add(t);
            }
        }
        // Ses parçası var ama hiçbiri çalınmıyor: cihaz bu ses biçimini çözemiyor (sessiz yayın).
        audioProblem = (audioSeen && !audioSelected) ? audioMime : "";
        // Video izi var ama hiçbiri seçilmedi (cihazda bu biçim için çözücü yok): ses çalar, görüntü gelmez.
        videoUnsupported = videoGroups > 0 && !videoSelected && videoEnabled;
        if (videoUnsupported && !videoProblemSent) {
            videoProblemSent = true;
            Map<String, Object> vp = new HashMap<>();
            vp.put("t", "videoProblem");
            vp.put("mime", videoMime);
            vp.put("h", videoH);
            emit(vp);
        }
        Map<String, Object> m = new HashMap<>();
        m.put("t", "tracks");
        m.put("audio", audio);
        m.put("text", text);
        m.put("audioProblem", audioProblem);
        emit(m);
    }

    private void selectTrack(String type, String id) {
        if (player == null || type == null || id == null) return;
        int tt = "audio".equals(type) ? C.TRACK_TYPE_AUDIO : C.TRACK_TYPE_TEXT;
        TrackSelectionParameters.Builder b = player.getTrackSelectionParameters().buildUpon();
        if ("no".equals(id)) {
            b.setTrackTypeDisabled(tt, true);
        } else if ("auto".equals(id)) {
            b.setTrackTypeDisabled(tt, false);
            b.clearOverridesOfType(tt);
        } else {
            String[] p = id.split(":");
            if (p.length != 2) return;
            int gi = Integer.parseInt(p[0]);
            int ti = Integer.parseInt(p[1]);
            List<Tracks.Group> groups = player.getCurrentTracks().getGroups();
            if (gi < 0 || gi >= groups.size()) return;
            Tracks.Group g = groups.get(gi);
            b.setTrackTypeDisabled(tt, false);
            b.setOverrideForType(new TrackSelectionOverride(g.getMediaTrackGroup(), ti));
        }
        player.setTrackSelectionParameters(b.build());
    }

    // ------------------------------------------------------------ bilgi

    private boolean ffmpegAvailable() {
        try {
            Class.forName("androidx.media3.decoder.ffmpeg.FfmpegAudioRenderer");
            return true;
        } catch (Throwable t) {
            return false;
        }
    }

    private void setTunnel(boolean on) {
        if (player == null || !(player.getTrackSelector()
                instanceof androidx.media3.exoplayer.trackselection.DefaultTrackSelector)) return;
        androidx.media3.exoplayer.trackselection.DefaultTrackSelector dts =
                (androidx.media3.exoplayer.trackselection.DefaultTrackSelector) player.getTrackSelector();
        dts.setParameters(dts.getParameters().buildUpon().setTunnelingEnabled(on));
    }

    private android.content.SharedPreferences tunnelPrefs() {
        return appContext.getSharedPreferences("media3_tunnel", Context.MODE_PRIVATE);
    }

    private double snapFps(double f) {
        double[] common = {23.976, 24, 25, 29.97, 30, 50, 59.94, 60};
        for (double c : common) {
            if (Math.abs(f - c) / c < 0.025) return c;
        }
        return 0;
    }

    // ---- istatistik paneli (satır: "Etiket\tDeğer") -------------------------
    private final java.util.concurrent.atomic.AtomicLong netBytes =
            new java.util.concurrent.atomic.AtomicLong();
    private volatile long contentBytes = 0;
    private long rateBytes = 0, rateTime = 0;
    private double rateMbps = 0;

    private final androidx.media3.datasource.TransferListener netListener =
            new androidx.media3.datasource.TransferListener() {
        @Override
        public void onTransferInitializing(androidx.media3.datasource.DataSource src,
                androidx.media3.datasource.DataSpec spec, boolean network) {}

        @Override
        public void onTransferStart(androidx.media3.datasource.DataSource src,
                androidx.media3.datasource.DataSpec spec, boolean network) {
            // Baştan açılan isteğin boyutu = dosya boyutu (ortalama bit hızı için).
            if (spec.position != 0 || !(src instanceof androidx.media3.datasource.HttpDataSource)) return;
            for (Map.Entry<String, List<String>> h :
                    ((androidx.media3.datasource.HttpDataSource) src).getResponseHeaders().entrySet()) {
                if (h.getKey() != null && h.getKey().equalsIgnoreCase("Content-Length")
                        && !h.getValue().isEmpty()) {
                    try { contentBytes = Long.parseLong(h.getValue().get(0).trim()); }
                    catch (NumberFormatException ignored) {}
                }
            }
        }

        @Override
        public void onBytesTransferred(androidx.media3.datasource.DataSource src,
                androidx.media3.datasource.DataSpec spec, boolean network, int bytes) {
            if (network) netBytes.addAndGet(bytes);
        }

        @Override
        public void onTransferEnd(androidx.media3.datasource.DataSource src,
                androidx.media3.datasource.DataSpec spec, boolean network) {}
    };

    private static String codecName(String mime) {
        if (mime == null) return "-";
        switch (mime) {
            case "video/avc": return "H.264";
            case "video/hevc": return "H.265";
            case "video/av01": return "AV1";
            case "video/x-vnd.on2.vp9": return "VP9";
            case "video/mpeg2": return "MPEG-2";
            case "video/mp4v-es": return "MPEG-4";
            case "audio/mp4a-latm": return "AAC";
            case "audio/ac3": return "Dolby Digital";
            case "audio/eac3":
            case "audio/eac3-joc": return "Dolby Digital Plus";
            case "audio/true-hd": return "Dolby TrueHD";
            case "audio/vnd.dts": return "DTS";
            case "audio/vnd.dts.hd": return "DTS-HD";
            case "audio/mpeg": return "MP3";
            case "audio/mpeg-L2": return "MP2";
            case "audio/opus": return "Opus";
            case "audio/flac": return "FLAC";
            default: return mime.substring(mime.indexOf('/') + 1).toUpperCase(java.util.Locale.US);
        }
    }

    private static String decoderLabel(String n) {
        if (n == null || n.equals("-")) return "-";
        String l = n.toLowerCase(java.util.Locale.US);
        boolean soft = l.startsWith("omx.google.") || l.startsWith("c2.android.")
                || l.startsWith("c2.google.") || l.contains("ffmpeg");
        return n + (soft ? " (software)" : " (hardware)");
    }

    private static String language(Format f) {
        if (f == null || f.language == null || f.language.equals("und")) return "";
        return new java.util.Locale(f.language).getDisplayLanguage(java.util.Locale.ENGLISH);
    }

    // {seçili sıra (1'den), toplam}; seçili yoksa sıra 0.
    private int[] trackPos(int type) {
        int total = 0, sel = 0;
        for (Tracks.Group g : player.getCurrentTracks().getGroups()) {
            if (g.getType() != type) continue;
            for (int i = 0; i < g.length; i++) {
                total++;
                if (g.isTrackSelected(i)) sel = total;
            }
        }
        return new int[] {sel, total};
    }

    private static String num(double v) {
        return new java.text.DecimalFormat("0.###",
                java.text.DecimalFormatSymbols.getInstance(java.util.Locale.US)).format(v);
    }

    private String statsPanel(Format vf, Format af, DecoderCounters dc) {
        java.util.Locale us = java.util.Locale.US;
        StringBuilder b = new StringBuilder();

        String video = "-";
        if (vf != null) {
            video = codecName(vf.sampleMimeType);
            if (vf.codecs != null) video += " (" + vf.codecs + ")";
            video += ", " + vf.width + "×" + vf.height;
            double fps = vf.frameRate > 0 ? vf.frameRate : sourceFps;
            if (fps > 0) video += ", " + num(fps) + " fps";
            int[] p = trackPos(C.TRACK_TYPE_VIDEO);
            video += ", " + p[0] + " of " + p[1];
        }
        row(b, "Video", video);
        row(b, "Video decoder", decoderLabel(decoderName));
        if (vf != null && !"sw".equals(videoDec) && decoderLabel(decoderName).endsWith("(software)")) {
            row(b, "Hardware support", hardwareSupport(vf));
            if (!hwError.isEmpty()) row(b, "Hardware error", hwError);
        }

        long drop = dc == null ? dropped : Math.max(dropped, dc.droppedBufferCount);
        long shown = dc == null ? 0 : dc.renderedOutputBufferCount;
        row(b, "Dropped frames", drop + " of " + (shown + drop));

        String audio = "-";
        if (af != null) {
            audio = codecName(af.sampleMimeType);
            if (af.codecs != null) audio += " (" + af.codecs + ")";
            int ch = af.channelCount;
            if (ch > 0) audio += ", " + (ch == 1 ? "Mono" : ch == 2 ? "Stereo"
                    : ch == 6 ? "5.1" : ch == 8 ? "7.1" : ch + " ch");
            if (af.sampleRate > 0) audio += ", " + num(af.sampleRate / 1000.0) + " kHz";
            String lang = language(af);
            if (!lang.isEmpty()) audio += ", " + lang;
            int[] p = trackPos(C.TRACK_TYPE_AUDIO);
            audio += ", " + p[0] + " of " + p[1];
        }
        row(b, "Audio", audio);
        row(b, "Audio decoder", decoderLabel(audioDecoder));
        // Ses her zaman PCM'e çözülür, float çıkış kapalı.
        row(b, "Audio output", af == null ? "-" : "PCM 16-bit");

        String sub = "Off";
        int subs = trackPos(C.TRACK_TYPE_TEXT)[1];
        for (Tracks.Group g : player.getCurrentTracks().getGroups()) {
            if (g.getType() != C.TRACK_TYPE_TEXT) continue;
            for (int i = 0; i < g.length; i++) {
                if (!g.isTrackSelected(i)) continue;
                String lang = language(g.getTrackFormat(i));
                sub = lang.isEmpty() ? "On" : lang;
            }
        }
        row(b, "Subtitles", sub + ", " + subs + (subs == 1 ? " track" : " tracks"));

        String display = "-";
        android.hardware.display.DisplayManager dm = (android.hardware.display.DisplayManager)
                appContext.getSystemService(Context.DISPLAY_SERVICE);
        android.view.Display d = dm == null ? null : dm.getDisplay(android.view.Display.DEFAULT_DISPLAY);
        if (d != null && android.os.Build.VERSION.SDK_INT >= 23) {
            display = d.getMode().getPhysicalWidth() + "×" + d.getMode().getPhysicalHeight()
                    + ", " + String.format(us, "%.2f Hz", d.getRefreshRate());
        }
        row(b, "Display", display);

        String mime = vf == null ? null : vf.containerMimeType;
        String box = "-";
        if (currentUrl != null && currentUrl.contains(".m3u8")) box = "HLS";
        else if (mime != null && (mime.contains("matroska") || mime.contains("webm"))) box = "Matroska";
        else if (mime != null && mime.contains("mp2t")) box = "MPEG-TS";
        else if (mime != null && mime.contains("mp4")) box = "MP4";
        long dur = player.getDuration();
        if (!liveMode && contentBytes > 0 && dur > 0 && dur != C.TIME_UNSET && !"HLS".equals(box)) {
            box += String.format(us, ", %.1f Mbps", contentBytes * 8.0 / dur / 1000.0);
        } else if (vf != null && vf.bitrate > 0) {
            int total = vf.bitrate + (af != null && af.bitrate > 0 ? af.bitrate : 0);
            box += String.format(us, ", %.1f Mbps", total / 1e6);
        }
        row(b, "Stream", box);

        long now = SystemClock.elapsedRealtime();
        long bytes = netBytes.get();
        if (rateTime == 0 || now - rateTime > 15000) {
            rateTime = now;
            rateBytes = bytes;
        } else if (now - rateTime >= 3000) {
            rateMbps = (bytes - rateBytes) * 8.0 / (now - rateTime) / 1000.0;
            rateTime = now;
            rateBytes = bytes;
        }
        row(b, "Data rate", String.format(us, "%.1f Mbps", rateMbps));
        row(b, "Buffer", Math.round(player.getTotalBufferedDuration() / 1000.0) + " s");
        return b.toString().trim();
    }

    private static void row(StringBuilder b, String label, String value) {
        b.append(label).append('\t').append(value).append('\n');
    }

    private Map<String, Object> stats() {
        Map<String, Object> m = new HashMap<>();
        if (player == null) return m;
        Format vf = player.getVideoFormat();
        Format af = player.getAudioFormat();
        m.put("decoder", decoderName);
        m.put("codec", vf == null ? "-" : shortMime(vf.sampleMimeType));
        m.put("w", vf == null ? 0 : vf.width);
        m.put("h", vf == null ? 0 : vf.height);
        double fmtFps = vf == null || vf.frameRate <= 0 ? 0.0 : (double) vf.frameRate;
        long dropCount = dropped;
        DecoderCounters dc = player.getVideoDecoderCounters();
        if (dc != null) {
            dc.ensureUpdated();
            long now = SystemClock.elapsedRealtime();
            long r = dc.renderedOutputBufferCount;
            if (lastRenderTime > 0 && now - lastRenderTime >= 900) {
                measuredFps = (r - lastRendered) * 1000.0 / (now - lastRenderTime);
                lastRendered = r;
                lastRenderTime = now;
            } else if (lastRenderTime == 0) {
                lastRendered = r;
                lastRenderTime = now;
            }
            dropCount = Math.max(dropCount, dc.droppedBufferCount);
        }
        m.put("fps", measuredFps > 0 ? measuredFps : fmtFps);
        m.put("srcfps", sourceFps > 0 ? sourceFps : fmtFps > 0 ? fmtFps : snapFps(measuredFps));
        m.put("dropped", dropCount);
        if (dc != null) {
            m.put("ddropped", "kf" + dc.droppedToKeyframeCount);
            m.put("delayed", "atl" + dc.skippedOutputBufferCount + " seri" + dc.maxConsecutiveDroppedBufferCount);
        }
        m.put("avsync", liveMode ? String.valueOf(lateAvgUs / 1e6) : "-");
        m.put("buffer", player.getTotalBufferedDuration() / 1000.0);
        m.put("ach", af == null || af.channelCount <= 0 ? 0 : af.channelCount);
        m.put("aunsup", audioProblem);
        m.put("vunsup", videoUnsupported ? (videoMime.isEmpty() ? "?" : videoMime) : "");
        m.put("adec", audioDecoder);
        m.put("ffmpeg", ffmpegAvailable());
        m.put("vfmt", vf == null ? "" : shortMime(vf.sampleMimeType));
        m.put("hdr", currentHdr());
        m.put("hdrinfo", hdrInfo);
        m.put("acodec", af == null ? "" : shortMime(af.sampleMimeType).toLowerCase().replace("-", ""));
        m.put("asr", af == null || af.sampleRate <= 0 ? 0 : af.sampleRate);
        m.put("live", liveMode);
        String ps = "?";
        switch (player.getPlaybackState()) {
            case Player.STATE_IDLE: ps = "boşta"; break;
            case Player.STATE_BUFFERING: ps = "yükleniyor"; break;
            case Player.STATE_READY: ps = "hazır"; break;
            case Player.STATE_ENDED: ps = "bitti"; break;
        }
        m.put("pstate", ps + (player.getPlayWhenReady() ? "/çalıyor" : "/duraklatıldı")
                + (silentActive ? " • boş ses izi" : ""));
        m.put("ff", firstFrame);
        m.put("panel", statsPanel(vf, af, dc));
        return m;
    }

    // ------------------------------------------------------------ gorunum

    private void applyResize(PlayerView v) {
        int mode = AspectRatioFrameLayout.RESIZE_MODE_FIT;
        if ("fill".equals(resizeMode)) mode = AspectRatioFrameLayout.RESIZE_MODE_FILL;
        else if ("zoom".equals(resizeMode)) mode = AspectRatioFrameLayout.RESIZE_MODE_ZOOM;
        v.setResizeMode(mode);
    }

    private class ViewFactory extends PlatformViewFactory {
        ViewFactory() {
            super(StandardMessageCodec.INSTANCE);
        }

        @NonNull
        @Override
        public PlatformView create(Context context, int viewId, @Nullable Object args) {
            boolean tex = false;
            if (args instanceof Map) {
                Object r = ((Map<?, ?>) args).get("resize");
                if (r instanceof String) resizeMode = (String) r;
                Object t = ((Map<?, ?>) args).get("texture");
                if (t instanceof Boolean) tex = (Boolean) t;
            }
            return new Media3View(context, tex);
        }
    }

    private class Media3View implements PlatformView {
        private final PlayerView pv;

        Media3View(Context context, boolean texture) {
            // texture=true: TextureView (Flutter ile uyumlu, eski/zayıf TV kutularında akıcı olabilir).
            pv = (PlayerView) LayoutInflater.from(context).inflate(
                    texture ? R.layout.media3_player_view_texture : R.layout.media3_player_view, null);
            pv.setFocusable(false);
            pv.setFocusableInTouchMode(false);
            pv.setDescendantFocusability(ViewGroup.FOCUS_BLOCK_DESCENDANTS);
            pv.setKeepContentOnPlayerReset(true); // yeniden açılırken son kare kalsın (siyah ekran/titreme yok)
            pv.setKeepScreenOn(true); // yayın izlerken ekran kapanmasın / kilitlenmesin
            applyResize(pv);
            views.add(pv);
            if (player != null) pv.setPlayer(player);
        }

        @Override
        public View getView() {
            return pv;
        }

        @Override
        public void dispose() {
            views.remove(pv);
            pv.setPlayer(null);
        }
    }
}
