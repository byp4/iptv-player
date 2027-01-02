package com.iptvplayer.media3;

import android.app.Activity;
import android.net.Uri;
import android.os.Bundle;
import android.view.WindowManager;
import android.widget.Toast;

import org.videolan.libvlc.LibVLC;
import org.videolan.libvlc.Media;
import org.videolan.libvlc.MediaPlayer;
import org.videolan.libvlc.util.VLCVideoLayout;

import java.util.ArrayList;

/** Deneme ekranı: videoyu libVLC ile, yazılım çözümüyle oynatır. Dokun: duraklat/devam. */
public class VlcTestActivity extends Activity {
    private LibVLC vlc;
    private MediaPlayer player;

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        getWindow().addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
        String url = getIntent().getStringExtra("url");
        if (url == null) {
            finish();
            return;
        }
        VLCVideoLayout video = new VLCVideoLayout(this);
        setContentView(video);
        ArrayList<String> options = new ArrayList<>();
        options.add("--network-caching=1500");
        options.add("--http-reconnect");
        vlc = new LibVLC(this, options);
        player = new MediaPlayer(vlc);
        player.setEventListener(event -> {
            if (event.type == MediaPlayer.Event.EncounteredError) {
                Toast.makeText(this, "libVLC: oynatılamadı", Toast.LENGTH_LONG).show();
            }
        });
        // false: TextureView değil SurfaceView (daha az kopyalama).
        player.attachViews(video, null, false, false);
        Media media = new Media(vlc, Uri.parse(url));
        media.setHWDecoderEnabled(false, false);
        player.setMedia(media);
        media.release();
        video.setOnClickListener(v -> {
            if (player.isPlaying()) player.pause();
            else player.play();
        });
        player.play();
    }

    @Override
    protected void onPause() {
        super.onPause();
        if (player != null && player.isPlaying()) player.pause();
    }

    @Override
    protected void onDestroy() {
        if (player != null) {
            player.stop();
            player.detachViews();
            player.release();
        }
        if (vlc != null) vlc.release();
        super.onDestroy();
    }
}
