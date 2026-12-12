#!/usr/bin/env bash
# Media3'un FFmpeg SES eklentisini LGPL olarak derler (--enable-gpl / nonfree YOK).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
NDK_VER=26.1.10909125
SDK="${ANDROID_HOME:-$ANDROID_SDK_ROOT}"
yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" "ndk;$NDK_VER" >/dev/null || true
NDK="$SDK/ndk/$NDK_VER"
test -d "$NDK"

git clone --depth=1 --branch 1.4.1 https://github.com/androidx/media.git "$WORK/media"
MOD="$WORK/media/libraries/decoder_ffmpeg/src/main"
git clone --depth=1 --branch release/6.0 https://github.com/FFmpeg/FFmpeg.git "$MOD/jni/ffmpeg"

DECODERS=(aac ac3 eac3 dca mlp truehd mp3 mp2 flac alac vorbis opus pcm_mulaw pcm_alaw mpeg4)
ARGS=("$MOD" "$NDK" linux-x86_64)
grep -q 'ANDROID_ABI=\$4' "$MOD/jni/build_ffmpeg.sh" && ARGS+=(21)
(cd "$MOD/jni" && bash ./build_ffmpeg.sh "${ARGS[@]}" "${DECODERS[@]}")

# MPEG-4 Part 2 video koprusu ayni kutuphaneye eklenir.
cp "$ROOT/tools/mpeg4_jni.cc" "$MOD/jni/"
cat >> "$MOD/jni/CMakeLists.txt" <<'CMAKE'
target_sources(ffmpegJNI PRIVATE mpeg4_jni.cc)
target_link_libraries(ffmpegJNI PRIVATE android)
CMAKE

# Google Play: 16 KB sayfa destegi
echo 'target_link_options(ffmpegJNI PRIVATE "-Wl,-z,max-page-size=16384")' >> "$MOD/jni/CMakeLists.txt"
(cd "$WORK/media" && ./gradlew --no-daemon :lib-decoder-ffmpeg:assembleRelease)

AAR="$(find "$WORK/media" -name 'lib-decoder-ffmpeg-release.aar' | head -n1)"
test -n "$AAR"
DEST="$ROOT/packages/media3_player/android/maven/local/media3/ffmpeg-audio/1.4.1"
mkdir -p "$DEST"
cp "$AAR" "$DEST/ffmpeg-audio-1.4.1.aar"
echo "Hazir: $DEST"
