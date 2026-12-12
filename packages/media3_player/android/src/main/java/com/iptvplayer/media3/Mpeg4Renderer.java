package com.iptvplayer.media3;

import android.os.Handler;
import android.view.Surface;

import androidx.annotation.Nullable;
import androidx.media3.common.C;
import androidx.media3.common.Format;
import androidx.media3.common.MimeTypes;
import androidx.media3.common.util.UnstableApi;
import androidx.media3.decoder.CryptoConfig;
import androidx.media3.decoder.DecoderException;
import androidx.media3.decoder.DecoderInputBuffer;
import androidx.media3.decoder.SimpleDecoder;
import androidx.media3.decoder.VideoDecoderOutputBuffer;
import androidx.media3.exoplayer.RendererCapabilities;
import androidx.media3.exoplayer.video.DecoderVideoRenderer;
import androidx.media3.exoplayer.video.VideoRendererEventListener;

import java.nio.ByteBuffer;

/** ExoPlayer icin FFmpeg ile MPEG-4 Part 2 (XviD/DivX) yazilim cozucusu. */
@UnstableApi
final class Mpeg4Renderer extends DecoderVideoRenderer {

    private static final boolean LOADED = load();

    private static boolean load() {
        try {
            System.loadLibrary("ffmpegJNI");
            return true;
        } catch (UnsatisfiedLinkError e) {
            return false;
        }
    }

    static boolean available() {
        return LOADED;
    }

    Mpeg4Renderer(long joinMs, Handler handler, VideoRendererEventListener listener) {
        super(joinMs, handler, listener, 50);
    }

    @Override
    public String getName() {
        return "Mpeg4Renderer";
    }

    @Override
    public int supportsFormat(Format format) {
        boolean ok = LOADED && MimeTypes.VIDEO_MP4V.equals(format.sampleMimeType)
                && format.cryptoType == C.CRYPTO_TYPE_NONE;
        return RendererCapabilities.create(ok ? C.FORMAT_HANDLED : C.FORMAT_UNSUPPORTED_TYPE);
    }

    @Override
    protected Decoder createDecoder(Format format, @Nullable CryptoConfig crypto)
            throws DecoderException {
        return new Decoder(format);
    }

    @Override
    protected void renderOutputBufferToSurface(VideoDecoderOutputBuffer out, Surface surface)
            throws DecoderException {
        ByteBuffer data = out.data;
        if (data == null || !nativeRender(surface, data, out.width, out.height)) {
            out.release();
            throw new DecoderException("MPEG-4 kare cizilemedi");
        }
        out.release();
    }

    @Override
    protected void setDecoderOutputMode(int outputMode) {
        // Yalnizca Surface'e cizilir.
    }

    static final class Decoder
            extends SimpleDecoder<DecoderInputBuffer, VideoDecoderOutputBuffer, DecoderException> {
        private long ctx;

        Decoder(Format format) throws DecoderException {
            super(new DecoderInputBuffer[8], new VideoDecoderOutputBuffer[6]);
            byte[] extra = format.initializationData.isEmpty()
                    ? null : format.initializationData.get(0);
            ctx = nativeOpen(extra);
            if (ctx == 0) throw new DecoderException("MPEG-4 cozucu acilamadi");
            setInitialInputBufferSize(
                    format.maxInputSize != Format.NO_VALUE ? format.maxInputSize : 1024 * 1024);
        }

        @Override
        public String getName() {
            return "ffmpeg-mpeg4";
        }

        @Override
        protected DecoderInputBuffer createInputBuffer() {
            return new DecoderInputBuffer(
                    DecoderInputBuffer.BUFFER_REPLACEMENT_MODE_DIRECT, 64);
        }

        @Override
        protected VideoDecoderOutputBuffer createOutputBuffer() {
            return new VideoDecoderOutputBuffer(this::releaseOutputBuffer);
        }

        @Override
        protected DecoderException createUnexpectedDecodeException(Throwable error) {
            return new DecoderException("MPEG-4 beklenmeyen hata", error);
        }

        @Override
        @Nullable
        protected DecoderException decode(DecoderInputBuffer in, VideoDecoderOutputBuffer out,
                                          boolean reset) {
            if (reset) nativeFlush(ctx);
            ByteBuffer data = in.data;
            if (data == null) return new DecoderException("Bos veri");
            int[] size = new int[2];
            long[] time = new long[1];
            int r = nativeSend(ctx, data, data.limit(), in.timeUs);
            if (r == 0) r = nativeReceive(ctx, size, time);
            if (r < 0) return new DecoderException("MPEG-4 cozme hatasi " + r);
            if (r == 0) {
                out.shouldBeSkipped = true;
                return null;
            }
            out.init(time[0], C.VIDEO_OUTPUT_MODE_SURFACE_YUV, null);
            int cw = (size[0] + 1) / 2;
            int ch = (size[1] + 1) / 2;
            int bytes = size[0] * size[1] + 2 * cw * ch;
            if (out.data == null || out.data.capacity() < bytes) {
                out.data = ByteBuffer.allocateDirect(bytes);
            }
            out.width = size[0];
            out.height = size[1];
            out.format = in.format;
            nativeCopy(ctx, out.data);
            return null;
        }

        @Override
        public void release() {
            super.release(); // once cozucu is parcacigi durur
            nativeClose(ctx);
            ctx = 0;
        }
    }

    private static native long nativeOpen(@Nullable byte[] extra);
    private static native void nativeFlush(long ctx);
    private static native void nativeClose(long ctx);
    private static native int nativeSend(long ctx, ByteBuffer data, int size, long timeUs);
    private static native int nativeReceive(long ctx, int[] size, long[] timeUs);
    private static native void nativeCopy(long ctx, ByteBuffer out);
    private static native boolean nativeRender(Surface s, ByteBuffer data, int w, int h);
}
