package com.iptvplayer.media3;

import android.content.Context;
import android.net.Uri;
import android.view.View;

import org.videolan.libvlc.LibVLC;
import org.videolan.libvlc.Media;
import org.videolan.libvlc.MediaPlayer;
import org.videolan.libvlc.util.VLCVideoLayout;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.StandardMessageCodec;
import io.flutter.plugin.platform.PlatformView;
import io.flutter.plugin.platform.PlatformViewFactory;

/** Uygulama içi libVLC motoru: tek oynatıcı, görüntüsü "media3/vlc" platform görünümünde. */
final class VlcBridge {
    private static LibVLC vlc;
    private static MediaPlayer player;
    private static VLCVideoLayout layout;
    // Açık video görünümleri (rehber önizlemesi + tam ekran); en yenisi görüntüyü alır.
    private static final ArrayList<VLCVideoLayout> views = new ArrayList<>();
    private static float percent;
    private static boolean pendingPlay, buffering, ended;
    private static long pendingSeek;
    private static String error = "";
    private static String scale = "contain", ratio;

    static PlatformViewFactory factory() {
        return new PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            @Override
            public PlatformView create(Context context, int id, Object args) {
                final VLCVideoLayout view = new VLCVideoLayout(context);
                views.add(view);
                attach(view);
                return new PlatformView() {
                    @Override
                    public View getView() {
                        return view;
                    }

                    @Override
                    public void dispose() {
                        views.remove(view);
                        if (layout == view) {
                            if (player != null) player.detachViews();
                            layout = null;
                            // Bir önceki görünüm (ör. önizleme) görüntüyü geri alır.
                            if (!views.isEmpty()) attach(views.get(views.size() - 1));
                        }
                    }
                };
            }
        };
    }

    private static void attach(VLCVideoLayout view) {
        if (player != null && layout != null) player.detachViews();
        layout = view;
        // Görünüm pencereye eklendikten sonra bağlanır.
        view.post(() -> {
            if (player == null || layout != view) return;
            player.attachViews(view, null, true, true); // TextureView
            applyScale();
            if (pendingPlay) {
                pendingPlay = false;
                player.play();
            }
        });
    }

    private static void open(Context context, String url, String agent, String referer,
            boolean live) {
        release();
        ArrayList<String> options = new ArrayList<>();
        options.add(live ? "--network-caching=1500" : "--network-caching=5000");
        options.add("--http-reconnect");
        vlc = new LibVLC(context, options);
        player = new MediaPlayer(vlc);
        error = "";
        ended = false;
        buffering = true;
        pendingSeek = 0;
        player.setEventListener(e -> {
            if (e.type == MediaPlayer.Event.Buffering) {
                percent = e.getBuffering();
                buffering = percent < 100f;
            } else if (e.type == MediaPlayer.Event.Playing) {
                if (pendingSeek > 0 && player != null) {
                    player.setTime(pendingSeek);
                    pendingSeek = 0;
                }
            } else if (e.type == MediaPlayer.Event.EndReached) {
                ended = true;
            } else if (e.type == MediaPlayer.Event.EncounteredError) {
                error = "libVLC: oynatılamadı";
            }
        });
        Media media = new Media(vlc, Uri.parse(url));
        if (agent != null) media.addOption(":http-user-agent=" + agent);
        if (referer != null) media.addOption(":http-referrer=" + referer);
        // Film/dizide donanım çözücü, cihaz 4K bildirmese de denenir (VLC "Tam hızlandırma" gibi).
        if (!live) media.setHWDecoderEnabled(true, true);
        player.setMedia(media);
        media.release();
        pendingPlay = true;
        if (layout != null) attach(layout);
        // Görünüm gecikirse yayın beklemede kalmasın.
        final MediaPlayer opened = player;
        new android.os.Handler(android.os.Looper.getMainLooper()).postDelayed(() -> {
            if (player == opened && pendingPlay) {
                pendingPlay = false;
                opened.play();
            }
        }, 1500);
    }

    private static void release() {
        pendingPlay = false;
        if (player != null) {
            player.setEventListener(null);
            player.stop();
            player.detachViews();
            player.release();
            player = null;
        }
        if (vlc != null) {
            vlc.release();
            vlc = null;
        }
    }

    private static void applyScale() {
        if (player == null) return;
        player.setVideoScale("cover".equals(scale) ? MediaPlayer.ScaleType.SURFACE_FIT_SCREEN
                : "fill".equals(scale) ? MediaPlayer.ScaleType.SURFACE_FILL
                : MediaPlayer.ScaleType.SURFACE_BEST_FIT);
        if (ratio != null) player.setAspectRatio(ratio);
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

    private static Map<String, Object> state() {
        Map<String, Object> m = new HashMap<>();
        if (player == null) return m;
        m.put("pos", Math.max(0L, player.getTime()));
        m.put("dur", Math.max(0L, player.getLength()));
        m.put("playing", player.isPlaying());
        m.put("buffering", buffering);
        m.put("ended", ended);
        m.put("error", error);
        m.put("diag", "durum " + player.getPlayerState() + " · tampon %" + (int) percent
                + " · görünüm " + views.size()
                + (player.getVLCVout().areViewsAttached() ? " bağlı" : " bağlı değil"));
        var video = player.getCurrentVideoTrack();
        m.put("w", video == null ? 0 : video.width);
        m.put("h", video == null ? 0 : video.height);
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
                        Boolean.TRUE.equals(call.argument("live")));
            } else if ("state".equals(op)) {
                result.success(state());
                return;
            } else if ("scale".equals(op)) {
                scale = call.argument("fit");
                ratio = call.argument("ratio");
                applyScale();
            } else if ("stop".equals(op)) {
                release();
            } else if (player != null) {
                if ("playPause".equals(op)) {
                    if (player.isPlaying()) player.pause();
                    else player.play();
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
        } catch (Exception e) {
            result.error("vlc", e.getMessage(), null);
        }
    }

    private VlcBridge() {
    }
}
