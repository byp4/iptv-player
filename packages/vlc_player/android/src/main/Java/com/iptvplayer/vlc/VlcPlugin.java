package com.iptvplayer.vlc;

import android.app.Activity;
import android.content.Context;
import android.graphics.SurfaceTexture;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.view.Surface;
import android.view.WindowManager;

import androidx.annotation.NonNull;

import org.videolan.libvlc.LibVLC;
import org.videolan.libvlc.Media;
import org.videolan.libvlc.MediaPlayer;
import org.videolan.libvlc.interfaces.IVLCVout;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.embedding.engine.plugins.activity.ActivityAware;
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.view.TextureRegistry;

/**
 * IPTV Player icin LibVLC koprusu. Her oynatici bir id ile tutulur;
 * goruntu Flutter dokusuna (SurfaceTexture) cizilir, altyazilari VLC kendisi cizer.
 */
public class VlcPlugin implements FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private Context appContext;
    private TextureRegistry textures;
    private Activity activity;
    private MethodChannel channel;
    private EventChannel events;
    private EventChannel.EventSink sink;
    private final Handler main = new Handler(Looper.getMainLooper());
    private final Map<Integer, Inst> insts = new HashMap<>();

    private final Runnable ticker = new Runnable() {
        @Override
        public void run() {
            for (Inst i : new ArrayList<>(insts.values())) i.tick();
            main.postDelayed(this, 500);
        }
    };

    // ------------------------------------------------------------ eklenti

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        appContext = binding.getApplicationContext();
        textures = binding.getTextureRegistry();
        channel = new MethodChannel(binding.getBinaryMessenger(), "iptv/vlc");
        channel.setMethodCallHandler(this);
        events = new EventChannel(binding.getBinaryMessenger(), "iptv/vlc/events");
        events.setStreamHandler(this);
        main.postDelayed(ticker, 500);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        main.removeCallbacks(ticker);
        for (Inst i : new ArrayList<>(insts.values())) i.release();
        insts.clear();
        if (channel != null) channel.setMethodCallHandler(null);
        if (events != null) events.setStreamHandler(null);
        channel = null;
        events = null;
    }

    @Override
    public void onAttachedToActivity(@NonNull ActivityPluginBinding binding) {
        activity = binding.getActivity();
    }

    @Override
    public void onDetachedFromActivityForConfigChanges() {
        activity = null;
    }

    @Override
    public void onReattachedToActivityForConfigChanges(@NonNull ActivityPluginBinding binding) {
        activity = binding.getActivity();
    }

    @Override
    public void onDetachedFromActivity() {
        activity = null;
    }

    @Override
    public void onListen(Object args, EventChannel.EventSink s) {
        sink = s;
    }

    @Override
    public void onCancel(Object args) {
        sink = null;
    }

    private void send(Map<String, Object> m) {
        final EventChannel.EventSink s = sink;
        if (s == null) return;
        if (Looper.myLooper() == Looper.getMainLooper()) {
            s.success(m);
        } else {
            main.post(() -> {
                EventChannel.EventSink s2 = sink;
                if (s2 != null) s2.success(m);
            });
        }
    }

    private void keepAwake(boolean on) {
        if (activity == null) return;
        if (on) activity.getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        else activity.getWindow().clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
    }

    // ------------------------------------------------------------ kanal

    @Override
    @SuppressWarnings("unchecked")
    public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
        try {
            Integer idArg = call.argument("id");
            int id = idArg == null ? -1 : idArg;
            switch (call.method) {
                case "create": {
                    List<String> opts = call.argument("options");
                    Inst old = insts.remove(id);
                    if (old != null) old.release();
                    Inst i = new Inst(id, opts == null ? new ArrayList<String>() : opts);
                    insts.put(id, i);
                    result.success(i.entry == null ? null : i.entry.id());
                    break;
                }
                case "open": {
                    Inst i = insts.get(id);
                    if (i != null) {
                        Map<String, String> h = call.argument("headers");
                        Boolean live = call.argument("live");
                        Integer cache = call.argument("cacheMs");
                        String hw = call.argument("hw");
                        String al = call.argument("audioLang");
                        String sl = call.argument("subLang");
                        i.open((String) call.argument("url"), h, live != null && live,
                                cache == null ? 3000 : cache, hw == null ? "auto" : hw,
                                al == null ? "" : al, sl == null ? "" : sl);
                    }
                    result.success(null);
                    break;
                }
                case "playPause": {
                    Inst i = insts.get(id);
                    if (i != null) i.playPause();
                    result.success(null);
                    break;
                }
                case "seek": {
                    Inst i = insts.get(id);
                    Number ms = call.argument("ms");
                    if (i != null && ms != null) i.seek(ms.longValue());
                    result.success(null);
                    break;
                }
                case "setRate": {
                    Inst i = insts.get(id);
                    Number r = call.argument("rate");
                    if (i != null && r != null) i.setRate(r.floatValue());
                    result.success(null);
                    break;
                }
                case "selectTrack": {
                    Inst i = insts.get(id);
                    if (i != null) i.selectTrack((String) call.argument("type"), (String) call.argument("track"));
                    result.success(null);
                    break;
                }
                case "stats": {
                    Inst i = insts.get(id);
                    result.success(i == null ? new HashMap<String, Object>() : i.stats());
                    break;
                }
                case "keepAwake": {
                    Boolean on = call.argument("on");
                    keepAwake(on != null && on);
                    result.success(null);
                    break;
                }
                case "stop": {
                    Inst i = insts.get(id);
                    if (i != null) i.stop();
                    result.success(null);
                    break;
                }
                case "release": {
                    Inst i = insts.remove(id);
                    if (i != null) i.release();
                    result.success(null);
                    break;
                }
                default:
                    result.notImplemented();
            }
        } catch (Throwable t) {
            result.error("vlc", String.valueOf(t), null);
        }
    }

    // ------------------------------------------------------------ oynatici ornegi

    private static String lower(String s) {
        return s == null ? "" : s.toLowerCase(Locale.ROOT);
    }

    /** "Track 1 - [Turkish]" -> "Turkish" */
    private static String langOf(String name) {
        if (name == null) return "";
        int a = name.lastIndexOf('[');
        int b = name.lastIndexOf(']');
        if (a >= 0 && b > a) return name.substring(a + 1, b).trim();
        return "";
    }

    private static String langName(String code) {
        switch (code) {
            case "tur": return "turkish";
            case "eng": return "english";
            case "ger": case "deu": return "german";
            case "fre": case "fra": return "french";
            case "ara": return "arabic";
            case "rus": return "russian";
            default: return code;
        }
    }

    /** Ayardaki dil kodu ("tur", "ger,deu") parca adiyla eslesiyor mu? */
    private static boolean matchLang(String trackName, String pref) {
        if (pref == null || pref.isEmpty()) return false;
        String n = lower(trackName);
        for (String c : pref.split(",")) {
            String code = c.trim().toLowerCase(Locale.ROOT);
            if (code.isEmpty()) continue;
            if (n.contains(langName(code)) || n.contains("[" + code + "]")) return true;
            if (code.length() == 3) {
                String two = code.equals("tur") ? "tr" : code.equals("eng") ? "en" : code.equals("ger") || code.equals("deu") ? "de"
                        : code.equals("fre") || code.equals("fra") ? "fr" : code.equals("ara") ? "ar" : code.equals("rus") ? "ru" : "";
                if (!two.isEmpty() && n.contains("[" + two + "]")) return true;
            }
        }
        return false;
    }

    private static Object call(Object o, String name, Class<?>[] types, Object... args) {
        try {
            return o.getClass().getMethod(name, types).invoke(o, args);
        } catch (Throwable t) {
            return null;
        }
    }

    private static Object fld(Object o, String name) {
        try {
            return o.getClass().getField(name).get(o);
        } catch (Throwable t) {
            return null;
        }
    }

    private class Inst implements MediaPlayer.EventListener, IVLCVout.OnNewVideoLayoutListener {
        final int id;
        LibVLC lib;
        MediaPlayer mp;
        TextureRegistry.SurfaceTextureEntry entry;
        SurfaceTexture st;
        Surface surface;
        boolean live = false;
        boolean playing = false;
        boolean buffering = false;
        boolean ended = false;
        boolean released = false;
        int vw = 0, vh = 0;
        String hwMode = "auto";
        String audioLang = "", subLang = "";
        boolean audioPicked = false, subPicked = false;
        String lastTracksKey = "";
        long lastTracksAt = 0;

        Inst(int id, List<String> opts) {
            this.id = id;
            ArrayList<String> o = new ArrayList<>(opts);
            try {
                lib = new LibVLC(appContext, o);
            } catch (Throwable t) {
                // Bilinmeyen secenek yuzunden baslamazsa en sade ayarla dene.
                ArrayList<String> min = new ArrayList<>();
                min.add("--http-reconnect");
                try {
                    lib = new LibVLC(appContext, min);
                } catch (Throwable t2) {
                    lib = new LibVLC(appContext, new ArrayList<String>());
                }
            }
            mp = new MediaPlayer(lib);
            mp.setEventListener(this);
            entry = textures.createSurfaceTexture();
            st = entry.surfaceTexture();
            st.setDefaultBufferSize(1280, 720);
            surface = new Surface(st);
            IVLCVout vout = mp.getVLCVout();
            vout.setVideoSurface(surface, null);
            vout.attachViews(this);
            vout.setWindowSize(1280, 720);
        }

        void emit(Map<String, Object> m) {
            m.put("id", id);
            send(m);
        }

        void open(String url, Map<String, String> hdr, boolean live, int cacheMs, String hw,
                  String aLang, String sLang) {
            if (released) return;
            this.live = live;
            this.hwMode = hw;
            this.audioLang = aLang;
            this.subLang = sLang;
            audioPicked = false;
            subPicked = false;
            lastTracksKey = "";
            playing = false;
            ended = false;
            buffering = true;
            vw = 0;
            vh = 0;
            try {
                mp.stop();
            } catch (Throwable ignored) {
            }
            Media m = new Media(lib, Uri.parse(url));
            boolean hwOn = !"no".equals(hw);
            m.setHWDecoderEnabled(hwOn, "force".equals(hw));
            m.addOption(":network-caching=" + cacheMs);
            m.addOption(":live-caching=" + cacheMs);
            m.addOption(":http-reconnect");
            if (hdr != null) {
                for (Map.Entry<String, String> e : hdr.entrySet()) {
                    String k = lower(e.getKey());
                    String v = e.getValue();
                    if (v == null || v.isEmpty()) continue;
                    if (k.equals("user-agent")) m.addOption(":http-user-agent=" + v);
                    else if (k.equals("referer") || k.equals("referrer")) m.addOption(":http-referrer=" + v);
                }
            }
            mp.setMedia(m);
            m.release();
            mp.play();
            sendState();
        }

        void playPause() {
            if (released) return;
            if (mp.isPlaying()) mp.pause();
            else mp.play();
        }

        void seek(long ms) {
            if (released) return;
            mp.setTime(Math.max(0, ms));
        }

        void setRate(float r) {
            if (released) return;
            mp.setRate(r);
        }

        void stop() {
            if (released) return;
            playing = false;
            try {
                mp.stop();
            } catch (Throwable ignored) {
            }
            sendState();
        }

        void selectTrack(String type, String track) {
            if (released) return;
            int tid;
            if (track == null || track.equals("no")) tid = -1;
            else {
                try {
                    tid = Integer.parseInt(track);
                } catch (Throwable t) {
                    return;
                }
            }
            if ("audio".equals(type)) mp.setAudioTrack(tid);
            else mp.setSpuTrack(tid);
            main.postDelayed(this::sendTracks, 300);
        }

        void release() {
            if (released) return;
            released = true;
            final MediaPlayer p = mp;
            final LibVLC l = lib;
            try {
                p.setEventListener(null);
            } catch (Throwable ignored) {
            }
            try {
                p.getVLCVout().detachViews();
            } catch (Throwable ignored) {
            }
            try {
                if (surface != null) surface.release();
            } catch (Throwable ignored) {
            }
            try {
                if (entry != null) entry.release();
            } catch (Throwable ignored) {
            }
            // Durdurma/serbest birakma bazen bloke olur: arayuzu dondurmamak icin ayri is parcacigi.
            new Thread(() -> {
                try {
                    p.stop();
                } catch (Throwable ignored) {
                }
                try {
                    p.release();
                } catch (Throwable ignored) {
                }
                try {
                    l.release();
                } catch (Throwable ignored) {
                }
            }).start();
        }

        // ---------------------------------------------------------- olaylar

        void sendState() {
            Map<String, Object> m = new HashMap<>();
            m.put("t", "state");
            m.put("playing", playing);
            m.put("buffering", buffering);
            m.put("ended", ended);
            emit(m);
        }

        void tick() {
            if (released) return;
            try {
                Map<String, Object> m = new HashMap<>();
                m.put("t", "pos");
                m.put("p", Math.max(0L, mp.getTime()));
                m.put("d", live ? 0L : Math.max(0L, mp.getLength()));
                emit(m);
                long now = System.currentTimeMillis();
                if (now - lastTracksAt > 3000) sendTracks();
            } catch (Throwable ignored) {
            }
        }

        void sendTracks() {
            if (released) return;
            lastTracksAt = System.currentTimeMillis();
            try {
                MediaPlayer.TrackDescription[] a = mp.getAudioTracks();
                MediaPlayer.TrackDescription[] s = mp.getSpuTracks();
                int asel = mp.getAudioTrack();
                int ssel = mp.getSpuTrack();
                // Tercih edilen dil: parcalar geldiginde bir kez uygula.
                if (!audioPicked && a != null && a.length > 1) {
                    audioPicked = true;
                    if (!audioLang.isEmpty()) {
                        for (MediaPlayer.TrackDescription t : a) {
                            if (t.id >= 0 && matchLang(t.name, audioLang)) {
                                if (t.id != asel) {
                                    mp.setAudioTrack(t.id);
                                    asel = t.id;
                                }
                                break;
                            }
                        }
                    }
                }
                if (!subPicked && s != null && s.length > 1) {
                    subPicked = true;
                    if (!subLang.isEmpty()) {
                        for (MediaPlayer.TrackDescription t : s) {
                            if (t.id >= 0 && matchLang(t.name, subLang)) {
                                if (t.id != ssel) {
                                    mp.setSpuTrack(t.id);
                                    ssel = t.id;
                                }
                                break;
                            }
                        }
                    }
                }
                List<Map<String, Object>> al = new ArrayList<>();
                List<Map<String, Object>> sl = new ArrayList<>();
                StringBuilder key = new StringBuilder();
                if (a != null) {
                    for (MediaPlayer.TrackDescription t : a) {
                        if (t.id < 0) continue;
                        Map<String, Object> x = new HashMap<>();
                        x.put("id", String.valueOf(t.id));
                        x.put("title", t.name == null ? "" : t.name);
                        x.put("lang", langOf(t.name));
                        x.put("sel", t.id == asel);
                        al.add(x);
                        key.append('a').append(t.id).append(t.id == asel ? '*' : '.');
                    }
                }
                if (s != null) {
                    for (MediaPlayer.TrackDescription t : s) {
                        if (t.id < 0) continue;
                        Map<String, Object> x = new HashMap<>();
                        x.put("id", String.valueOf(t.id));
                        x.put("title", t.name == null ? "" : t.name);
                        x.put("lang", langOf(t.name));
                        x.put("sel", t.id == ssel);
                        sl.add(x);
                        key.append('s').append(t.id).append(t.id == ssel ? '*' : '.');
                    }
                }
                String k = key.toString();
                if (k.equals(lastTracksKey)) return;
                lastTracksKey = k;
                Map<String, Object> m = new HashMap<>();
                m.put("t", "tracks");
                m.put("audio", al);
                m.put("text", sl);
                m.put("audioProblem", "");
                emit(m);
            } catch (Throwable ignored) {
            }
        }

        @Override
        public void onEvent(MediaPlayer.Event e) {
            if (released) return;
            switch (e.type) {
                case MediaPlayer.Event.Opening:
                    buffering = true;
                    sendState();
                    break;
                case MediaPlayer.Event.Buffering:
                    buffering = e.getBuffering() < 100f;
                    sendState();
                    break;
                case MediaPlayer.Event.Playing:
                    playing = true;
                    ended = false;
                    buffering = false;
                    sendState();
                    main.postDelayed(this::sendTracks, 800);
                    break;
                case MediaPlayer.Event.Paused:
                    playing = false;
                    sendState();
                    break;
                case MediaPlayer.Event.Stopped:
                    playing = false;
                    buffering = false;
                    sendState();
                    break;
                case MediaPlayer.Event.EndReached:
                    playing = false;
                    buffering = false;
                    ended = true;
                    sendState();
                    break;
                case MediaPlayer.Event.EncounteredError: {
                    playing = false;
                    buffering = false;
                    sendState();
                    Map<String, Object> m = new HashMap<>();
                    m.put("t", "error");
                    m.put("code", 0);
                    m.put("msg", "VLC oynatma hatasi");
                    emit(m);
                    break;
                }
                case MediaPlayer.Event.ESAdded:
                case MediaPlayer.Event.ESDeleted:
                case MediaPlayer.Event.ESSelected:
                    main.postDelayed(this::sendTracks, 400);
                    break;
                default:
                    break;
            }
        }

        @Override
        public void onNewVideoLayout(IVLCVout v, int width, int height, int visibleWidth, int visibleHeight,
                                     int sarNum, int sarDen) {
            if (released) return;
            int w = visibleWidth > 0 ? visibleWidth : width;
            int h = visibleHeight > 0 ? visibleHeight : height;
            if (w <= 0 || h <= 0) return;
            double dw = w;
            if (sarNum > 0 && sarDen > 0) dw = w * (double) sarNum / (double) sarDen;
            int bw = (int) Math.round(dw);
            int bh = h;
            if (bw > 4096) {
                bh = (int) Math.round(bh * 4096.0 / bw);
                bw = 4096;
            }
            if (bw < 2 || bh < 2) return;
            try {
                st.setDefaultBufferSize(bw, bh);
                v.setWindowSize(bw, bh);
            } catch (Throwable ignored) {
            }
            vw = bw;
            vh = bh;
            Map<String, Object> m = new HashMap<>();
            m.put("t", "size");
            m.put("w", bw);
            m.put("h", bh);
            m.put("par", 1.0);
            emit(m);
        }

        Map<String, Object> stats() {
            Map<String, Object> m = new HashMap<>();
            m.put("w", vw > 0 ? vw : "-");
            m.put("h", vh > 0 ? vh : "-");
            m.put("decoder", "no".equals(hwMode) ? "VLC yazilim" : ("force".equals(hwMode) ? "VLC donanim (zorunlu)" : "VLC otomatik (donanim/yazilim)"));
            m.put("pstate", playing ? "oynuyor" : (buffering ? "tamponlaniyor" : "duraklatildi"));
            m.put("ach", "0");
            m.put("asr", "0");
            m.put("dropped", "0");
            try {
                Object med = mp.getMedia();
                if (med != null) {
                    Object stt = call(med, "getStats", new Class<?>[0]);
                    if (stt != null) {
                        Object lost = fld(stt, "lostPictures");
                        if (lost != null) m.put("dropped", String.valueOf(lost));
                        Object dec = fld(stt, "decodedVideo");
                        if (dec != null) m.put("ddropped", "-");
                    }
                    Object cnt = call(med, "getTrackCount", new Class<?>[0]);
                    int n = cnt instanceof Integer ? (Integer) cnt : 0;
                    for (int i = 0; i < n; i++) {
                        Object tr = call(med, "getTrack", new Class<?>[]{int.class}, i);
                        if (tr == null) continue;
                        Object type = fld(tr, "type");
                        Object codec = fld(tr, "codec");
                        int ty = type instanceof Integer ? (Integer) type : -9;
                        if (ty == 1) { // video
                            if (codec != null) m.put("codec", String.valueOf(codec));
                            Object fn = fld(tr, "frameRateNum");
                            Object fd = fld(tr, "frameRateDen");
                            if (fn instanceof Integer && fd instanceof Integer && (Integer) fd > 0) {
                                double fps = (Integer) fn / (double) (Integer) fd;
                                m.put("srcfps", String.format(Locale.US, "%.2f", fps));
                                m.put("fps", String.format(Locale.US, "%.2f", fps));
                            }
                        } else if (ty == 0) { // ses
                            if (codec != null) m.put("acodec", String.valueOf(codec));
                            Object ch = fld(tr, "channels");
                            Object rate = fld(tr, "rate");
                            if (ch != null) m.put("ach", String.valueOf(ch));
                            if (rate != null) m.put("asr", String.valueOf(rate));
                        }
                    }
                }
            } catch (Throwable ignored) {
            }
            return m;
        }
    }
}
