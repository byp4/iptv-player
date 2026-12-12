// FFmpeg (LGPL) MPEG-4 Part 2 video cozucu koprusu.
#include <android/native_window.h>
#include <android/native_window_jni.h>
#include <jni.h>
#include <stdint.h>
#include <string.h>

#include <functional>
#include <queue>
#include <vector>

extern "C" {
#include <libavcodec/avcodec.h>
}

namespace {
struct Ctx {
  AVCodecContext *c = nullptr;
  AVFrame *f = nullptr;
  AVPacket *p = nullptr;
  // AVI'de zamanlar cozme sirasiyla gelir: her kareye en kucuk bekleyen zaman verilir.
  std::priority_queue<int64_t, std::vector<int64_t>, std::greater<int64_t>> times;
};

void plane(uint8_t *dst, int dstStride, const uint8_t *src, int srcStride, int w, int h) {
  for (int y = 0; y < h; y++) memcpy(dst + y * dstStride, src + y * srcStride, w);
}

void destroy(Ctx *x) {
  avcodec_free_context(&x->c);
  av_frame_free(&x->f);
  av_packet_free(&x->p);
  delete x;
}
}  // namespace

#define FN(ret, name) \
  extern "C" JNIEXPORT ret JNICALL Java_com_iptvplayer_media3_Mpeg4Renderer_##name

FN(jlong, nativeOpen)(JNIEnv *env, jclass, jbyteArray extra) {
  const AVCodec *codec = avcodec_find_decoder(AV_CODEC_ID_MPEG4);
  if (!codec) return 0;
  Ctx *x = new Ctx();
  x->c = avcodec_alloc_context3(codec);
  x->f = av_frame_alloc();
  x->p = av_packet_alloc();
  if (extra) {
    int n = env->GetArrayLength(extra);
    x->c->extradata = (uint8_t *)av_mallocz(n + AV_INPUT_BUFFER_PADDING_SIZE);
    env->GetByteArrayRegion(extra, 0, n, (jbyte *)x->c->extradata);
    x->c->extradata_size = n;
  }
  x->c->thread_count = 2;
  x->c->thread_type = FF_THREAD_SLICE;
  if (avcodec_open2(x->c, codec, nullptr) < 0) {
    destroy(x);
    return 0;
  }
  return (jlong)x;
}

FN(void, nativeFlush)(JNIEnv *, jclass, jlong h) {
  Ctx *x = (Ctx *)h;
  avcodec_flush_buffers(x->c);
  x->times = {};
}

FN(void, nativeClose)(JNIEnv *, jclass, jlong h) {
  if (h) destroy((Ctx *)h);
}

FN(jint, nativeSend)(JNIEnv *env, jclass, jlong h, jobject data, jint size, jlong timeUs) {
  Ctx *x = (Ctx *)h;
  if (av_new_packet(x->p, size) < 0) return -1;
  memcpy(x->p->data, env->GetDirectBufferAddress(data), size);
  int r = avcodec_send_packet(x->c, x->p);
  av_packet_unref(x->p);
  // Tek bozuk kare filmi durdurmasin.
  if (r == AVERROR_INVALIDDATA) return 0;
  if (r < 0) return -2;
  x->times.push(timeUs);
  return 0;
}

// 1: kare hazir, 0: henuz yok, <0: hata
FN(jint, nativeReceive)(JNIEnv *env, jclass, jlong h, jintArray size, jlongArray time) {
  Ctx *x = (Ctx *)h;
  int r = avcodec_receive_frame(x->c, x->f);
  if (r == AVERROR(EAGAIN) || r == AVERROR_EOF || r == AVERROR_INVALIDDATA) return 0;
  if (r < 0 || x->times.empty()) return -3;
  if (x->f->format != AV_PIX_FMT_YUV420P) return -4;
  while (x->times.size() > 4) x->times.pop();
  jlong t = x->times.top();
  x->times.pop();
  jint wh[2] = {x->f->width, x->f->height};
  env->SetIntArrayRegion(size, 0, 2, wh);
  env->SetLongArrayRegion(time, 0, 1, &t);
  return 1;
}

FN(void, nativeCopy)(JNIEnv *env, jclass, jlong h, jobject out) {
  AVFrame *f = ((Ctx *)h)->f;
  uint8_t *d = (uint8_t *)env->GetDirectBufferAddress(out);
  int w = f->width, ht = f->height, cw = (w + 1) / 2, ch = (ht + 1) / 2;
  plane(d, w, f->data[0], f->linesize[0], w, ht);
  plane(d + w * ht, cw, f->data[1], f->linesize[1], cw, ch);
  plane(d + w * ht + cw * ch, cw, f->data[2], f->linesize[2], cw, ch);
  av_frame_unref(f);
}

FN(jboolean, nativeRender)(JNIEnv *env, jclass, jobject surface, jobject data, jint w, jint h) {
  ANativeWindow *win = ANativeWindow_fromSurface(env, surface);
  if (!win) return JNI_FALSE;
  const int YV12 = 0x32315659;
  ANativeWindow_Buffer b;
  if (ANativeWindow_setBuffersGeometry(win, w, h, YV12) != 0 ||
      ANativeWindow_lock(win, &b, nullptr) != 0) {
    ANativeWindow_release(win);
    return JNI_FALSE;
  }
  const uint8_t *s = (const uint8_t *)env->GetDirectBufferAddress(data);
  int cw = (w + 1) / 2, ch = (h + 1) / 2;
  int cs = ((b.stride / 2) + 15) & ~15;
  int copyH = h < b.height ? h : b.height;
  uint8_t *y = (uint8_t *)b.bits;
  uint8_t *v = y + b.stride * b.height;
  uint8_t *u = v + cs * ((b.height + 1) / 2);
  plane(y, b.stride, s, w, w < b.stride ? w : b.stride, copyH);
  plane(u, cs, s + w * h, cw, cw < cs ? cw : cs, ch);
  plane(v, cs, s + w * h + cw * ch, cw, cw < cs ? cw : cs, ch);
  ANativeWindow_unlockAndPost(win);
  ANativeWindow_release(win);
  return JNI_TRUE;
}
