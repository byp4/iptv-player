package com.iptvplayer.media3;

import android.content.Context;
import android.net.Uri;

import org.videolan.libvlc.LibVLC;
import org.videolan.libvlc.Media;
import org.videolan.libvlc.MediaPlayer;
import org.videolan.libvlc.interfaces.IVLCVout;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.view.TextureRegistry;

/** Uygulama içi libVLC motoru: görüntü, ExoPlayer gibi bir Flutter dokusuna çizilir. */
final class VlcBridge {
    static TextureRegistry textures;
    private static TextureRegistry.SurfaceTextureEntry entry;
    // Donanım çözücü görüntüye dokunamaz: libVLC altyazıyı ayrı bir yüzeye çizer.
    private static TextureRegistry.SurfaceTextureEntry subEntry;
    private static LibVLC vlc;
    private static MediaPlayer player;
    private static int videoW, videoH; // görüntü (arabellek) boyutu
    private static double sar = 1; // piksel en-boy oranı
    private static float percent;
    private static boolean buffering, ended, pauseOnStart;
    private static long pendingSeek;
    private static String error = "";

    private static void open(Context context, String url, String agent, String referer,
            boolean live, boolean software, String audioLang, String subLang, long start) {
        release();
        ArrayList<String> options = new ArrayList<>();
        options.add(live ? "--network-caching=1500" : "--network-caching=5000");
        options.add("--http-reconnect");
        if (audioLang != null && !audioLang.isEmpty()) options.add("--audio-language=" + audioLang);
        // Altyazı dili seçilmemişse altyazı kapalı başlar.
        options.add("--sub-language="
                + (subLang == null || subLang.isEmpty() ? "none" : subLang + ",none"));
        vlc = new LibVLC(context, options);
        player = new MediaPlayer(vlc);
        error = "";
        videoW = videoH = 0;
        sar = 1;
        ended = false;
        buffering = true;
        pendingSeek = start;
        pauseOnStart = false;
        player.setEventListener(e -> {
            if (e.type == MediaPlayer.Event.Buffering) {
                percent = e.getBuffering();
                buffering = percent < 100f;
            } else if (e.type == MediaPlayer.Event.Playing) {
                if (pendingSeek > 0 && player != null) {
                    player.setTime(pendingSeek);
                    pendingSeek = 0;
                }
                if (pauseOnStart && player != null) {
                    pauseOnStart = false;
                    player.pause();
                }
            } else if (e.type == MediaPlayer.Event.EndReached) {
                ended = true;
            } else if (e.type == MediaPlayer.Event.EncounteredError) {
                error = "VLC: oynatılamadı";
            }
        });
        Media media = new Media(vlc, Uri.parse(url));
        if (agent != null) media.addOption(":http-user-agent=" + agent);
        if (referer != null) media.addOption(":http-referrer=" + referer);
        // Film/dizide donanım çözücü, cihaz 4K bildirmese de denenir (VLC "Tam hızlandırma" gibi).
        if (software) media.setHWDecoderEnabled(false, false);
        else if (!live) media.setHWDecoderEnabled(true, true);
        player.setMedia(media);
        media.release();
        entry = textures.createSurfaceTexture();
        entry.surfaceTexture().setDefaultBufferSize(1920, 1080);
        IVLCVout vout = player.getVLCVout();
        vout.setVideoSurface(entry.surfaceTexture());
        subEntry = textures.createSurfaceTexture();
        subEntry.surfaceTexture().setDefaultBufferSize(1920, 1080);
        vout.setSubtitlesSurface(subEntry.surfaceTexture());
        vout.setWindowSize(1920, 1080);
        final MediaPlayer opened = player;
        vout.attachViews((v, width, height, visibleWidth, visibleHeight, sarNum, sarDen) -> {
            if (visibleWidth <= 0 || visibleHeight <= 0) return;
            new android.os.Handler(android.os.Looper.getMainLooper()).post(() -> {
                if (player != opened || entry == null || subEntry == null) return;
                sar = sarNum > 0 && sarDen > 0 ? (double) sarNum / sarDen : 1;
                if (videoW == visibleWidth && videoH == visibleHeight) return;
                videoW = visibleWidth;
                videoH = visibleHeight;
                entry.surfaceTexture().setDefaultBufferSize(videoW, videoH);
                subEntry.surfaceTexture().setDefaultBufferSize(videoW, videoH);
                player.getVLCVout().setWindowSize(videoW, videoH);
            });
        });
        player.play();
    }

    static void release() {
        if (player != null) {
            player.setEventListener(null);
            player.stop();
            player.getVLCVout().detachViews();
            player.release();
            player = null;
        }
        if (vlc != null) {
            vlc.release();
            vlc = null;
        }
        if (entry != null) {
            entry.release();
            entry = null;
        }
        if (subEntry != null) {
            subEntry.release();
            subEntry = null;
        }
    }

    private static List<Map<String, Object>> tracks(MediaPlayer.TrackDescription[] all, int selected) {
        List<Map<String, Object>> out = new ArrayList<>();
        if (all == null) return out;
        for (MediaPlayer.TrackDescription t : all) {
            if (t.id < 0) continue;
            Map<String, Object> m = new HashMap<>();
            m.put("id", String.valueOf(t.id));
            m.put("title", t.name);
            m.put("sel", t.id == selected);
            out.add(m);
        }
        return out;
    }

    // Sürümler arası fark derlemeyi bozmasın diye alanlar adıyla okunur.
    private static Object field(Object o, String name) {
        if (o == null) return null;
        try {
            return o.getClass().getField(name).get(o);
        } catch (Exception e) {
            return null;
        }
    }

    private static double number(Object o, String name) {
        Object v = field(o, name);
        return v instanceof Number ? ((Number) v).doubleValue() : 0;
    }

    private static String text(Object o, String name) {
        Object v = field(o, name);
        return v instanceof String ? (String) v : "";
    }

    // libVLC iz listesini ilk okuyuşta saklar: canlı yayında o an boşsa hep boş kalır.
    // Saklanan liste silinince bir sonraki okumada yeniden alınır.
    private static void forgetTracks(Object media) {
        for (Class<?> c = media.getClass(); c != null; c = c.getSuperclass()) {
            for (java.lang.reflect.Field f : c.getDeclaredFields()) {
                Class<?> type = f.getType();
                if (!type.isArray() || !type.getComponentType().getName().endsWith("Track")) continue;
                try {
                    f.setAccessible(true);
                    f.set(media, null);
                } catch (Exception ignored) {
                }
            }
        }
    }

    /** Oynatma bilgisi: kodek, kare hızı, ses, atlanan kare, veri hızı. */
    private static void details(Map<String, Object> m) {
        var media = player.getMedia();
        var video = player.getCurrentVideoTrack();
        if (video == null && media != null) {
            forgetTracks(media);
            video = player.getCurrentVideoTrack();
        }
        double den = number(video, "frameRateDen");
        m.put("fps", den > 0 ? number(video, "frameRateNum") / den : 0d);
        m.put("vcodec", text(video, "codec"));
        // İz bilgisi yoksa çözünürlük, ekrana gelen görüntüden alınır.
        if (number(video, "width") > 0) {
            m.put("w", (int) number(video, "width"));
            m.put("h", (int) number(video, "height"));
        }
        // Ses izinin adı (kodek bilgisi alınamazsa gösterilir).
        var names = player.getAudioTracks();
        if (names != null) {
            for (var t : names) {
                if (t.id == player.getAudioTrack()) m.put("aname", t.name);
            }
        }
        if (media == null) return;
        try {
            int selected = player.getAudioTrack();
            for (int i = 0; i < media.getTrackCount(); i++) {
                Object t = media.getTrack(i);
                if (number(t, "channels") <= 0) continue; // yalnızca ses izleri
                boolean current = (int) number(t, "id") == selected;
                if (current || !m.containsKey("acodec")) {
                    m.put("acodec", text(t, "codec"));
                    m.put("ach", (int) number(t, "channels"));
                    m.put("asr", (int) number(t, "rate"));
                    m.put("alang", text(t, "language"));
                }
                if (current) break;
            }
            Object stats = media.getClass().getMethod("getStats").invoke(media);
            m.put("lost", (int) number(stats, "lostPictures"));
            m.put("shown", (int) number(stats, "displayedPictures"));
            m.put("mbps", number(stats, "inputBitrate") * 8); // bayt/µs -> Mbit/sn
        } catch (Exception ignored) {
        } finally {
            media.release();
        }
    }

    private static Map<String, Object> state() {
        Map<String, Object> m = new HashMap<>();
        if (player == null) return m;
        m.put("state", player.getPlayerState());
        if (subEntry != null) m.put("subTex", subEntry.id());
        m.put("out", player.getVLCVout().areViewsAttached());
        m.put("vw", videoW * sar);
        m.put("vh", videoH);
        m.put("pos", Math.max(0L, player.getTime()));
        m.put("dur", Math.max(0L, player.getLength()));
        m.put("playing", player.isPlaying());
        m.put("buffering", buffering);
        m.put("ended", ended);
        m.put("error", error);
        m.put("w", videoW);
        m.put("h", videoH);
        m.put("percent", (int) percent);
        details(m);
        m.put("audio", tracks(player.getAudioTracks(), player.getAudioTrack()));
        m.put("subs", tracks(player.getSpuTracks(), player.getSpuTrack()));
        return m;
    }

    static void handle(Context context, MethodCall call, MethodChannel.Result result) {
        String op = call.argument("op");
        Number n = call.argument("value");
        try {
            if ("open".equals(op)) {
                open(context, call.argument("url"), call.argument("agent"), call.argument("referer"),
                        Boolean.TRUE.equals(call.argument("live")),
                        Boolean.TRUE.equals(call.argument("software")),
                        call.argument("audioLang"), call.argument("subLang"),
                        call.argument("start") == null ? 0L
                                : ((Number) call.argument("start")).longValue());
                result.success(entry.id());
                return;
            } else if ("state".equals(op)) {
                result.success(state());
                return;
            } else if ("stop".equals(op)) {
                release();
            } else if (player != null) {
                if ("playPause".equals(op)) {
                    if (player.isPlaying()) player.pause();
                    else player.play();
                } else if ("pause".equals(op)) {
                    if (player.isPlaying()) player.pause();
                    else pauseOnStart = true;
                } else if ("seek".equals(op)) {
                    if (player.isPlaying()) player.setTime(n.longValue());
                    else {
                        pendingSeek = n.longValue();
                        player.setTime(n.longValue());
                    }
                } else if ("rate".equals(op)) {
                    player.setRate(n.floatValue());
                } else if ("delay".equals(op)) {
                    player.setAudioDelay(n.longValue() * 1000);
                } else if ("audio".equals(op)) {
                    player.setAudioTrack(n.intValue());
                } else if ("sub".equals(op)) {
                    player.setSpuTrack(n.intValue());
                }
            }
            result.success(null);
        } catch (Throwable e) {
            release();
            result.error("vlc", "VLC: " + e, null);
        }
    }

    private VlcBridge() {
    }
}
