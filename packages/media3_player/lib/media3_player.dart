import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// AndroidX Media3 (ExoPlayer) oynatıcısına köprü. Tek bir oynatıcı örneği vardır.
class Media3Player {
  static const MethodChannel _ch = MethodChannel('iptv/media3');
  static const EventChannel _ev = EventChannel('iptv/media3/events');
  static Stream<Map<dynamic, dynamic>>? _events;

  /// Oynatıcıdan gelen olaylar: pos, state, tracks, size, error.
  static Stream<Map<dynamic, dynamic>> get events => _events ??= _ev
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => Map<dynamic, dynamic>.from(e as Map));

  static Future<void> open({
    required String url,
    Map<String, String> headers = const <String, String>{},
    required bool live,
    int bufferMb = 64,
    String audioLang = '',
    String subLang = '',
    int liveStartMs = 1500,
    String videoDecoder = 'auto',
    String audioDecoder = 'auto',
  }) async {
    _videoOff = 0; // yeni oynatma: native taraf da videoyu açık başlatır
    await _ch.invokeMethod<void>('open', <String, dynamic>{
      'url': url,
      'headers': headers,
      'live': live,
      'bufferMb': bufferMb,
      'audioLang': audioLang,
      'subLang': subLang,
      'liveStartMs': liveStartMs,
      'videoDecoder': videoDecoder,
      'audioDecoder': audioDecoder,
    });
  }

  static Future<void> playPause() async {
    await _ch.invokeMethod<void>('playPause');
  }

  static Future<void> seek(int ms) async {
    await _ch.invokeMethod<void>('seek', <String, dynamic>{'ms': ms});
  }

  static Future<void> setRate(double rate) async {
    await _ch.invokeMethod<void>('setRate', <String, dynamic>{'rate': rate});
  }

  /// type: 'audio' | 'text'; id: 'g:t', 'auto' veya 'no'.
  static Future<void> selectTrack(String type, String id) async {
    await _ch.invokeMethod<void>(
        'selectTrack', <String, dynamic>{'type': type, 'id': id});
  }

  /// mode: 'fit' | 'fill' | 'zoom'
  static Future<void> setResize(String mode) async {
    await _ch.invokeMethod<void>('setResize', <String, dynamic>{'mode': mode});
  }

  static Future<Map<String, String>> stats() async {
    final m = await _ch.invokeMethod<Map<dynamic, dynamic>>('stats');
    final out = <String, String>{};
    if (m != null) {
      m.forEach((k, v) => out['$k'] = '$v');
    }
    return out;
  }

  /// Flutter Texture modu: oynatıcının video çıkışını Flutter dokusuna bağlar, doku kimliğini döner.
  static Future<int?> createTexture() async {
    return _ch.invokeMethod<int>('createTexture');
  }

  /// Videoyu Flutter'ın arkasındaki SurfaceView'a alır / geri verir (piksel).
  static Future<void> underlay(bool on, [Rect r = Rect.zero]) =>
      _ch.invokeMethod<void>('underlay', <String, dynamic>{
        'on': on,
        'l': r.left.round(),
        't': r.top.round(),
        'w': r.width.round(),
        'h': r.height.round(),
      });

  static int _videoOff = 0;

  /// Arama gibi ekranlar açılırken video çözücüyü durdurur (ses devam eder).
  /// Sayaçlıdır: her `suspendVideo()` çağrısı bir `resumeVideo()` ile eşlenmelidir.
  static Future<void> suspendVideo() async {
    if (_videoOff++ == 0) {
      try {
        await _ch.invokeMethod<void>('setVideoEnabled', <String, dynamic>{'on': false});
      } catch (_) {}
    }
  }

  static Future<void> resumeVideo() async {
    if (_videoOff == 0) return;
    if (--_videoOff == 0) {
      try {
        await _ch.invokeMethod<void>('setVideoEnabled', <String, dynamic>{'on': true});
      } catch (_) {}
    }
  }

  /// Donanım çözücü 4K destekliyor mu?
  static Future<bool> can4k() async =>
      await _ch.invokeMethod<bool>('can4k') ?? true;

  /// Donanım çözücünün en büyük video genişliği (bilinmiyorsa 0).
  static Future<int> maxVideoWidth() async =>
      await _ch.invokeMethod<int>('maxVideoWidth') ?? 0;

  /// Yüklü VLC / MX Player paket adları.
  static Future<List<String>> installedPlayers() async =>
      await _ch.invokeListMethod<String>('installedPlayers') ?? <String>[];

  /// libVLC deneme ekranını açar.
  static Future<void> vlcTest(String url) =>
      _ch.invokeMethod<void>('vlcTest', {'url': url});

  /// libVLC motoru komutları.
  static Future<T?> vlc<T>(String op, [Map<String, Object?> args = const {}]) =>
      _ch.invokeMethod<T>('vlc', {'op': op, ...args});

  /// libVLC görüntüsü (SurfaceView, hibrit birleştirme).
  static Widget vlcView() => PlatformViewLink(
        viewType: 'media3/vlc',
        surfaceFactory: (context, controller) => AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        ),
        onCreatePlatformView: (params) =>
            PlatformViewsService.initExpensiveAndroidView(
          id: params.id,
          viewType: 'media3/vlc',
          layoutDirection: TextDirection.ltr,
        )
              ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
              ..create(),
      );

  /// Ekranın gerçek fiziksel modu: {w, h, hz}. Alınamazsa boş harita.
  static Future<Map<dynamic, dynamic>> displayMode() async {
    final r = await _ch.invokeMethod<Map<dynamic, dynamic>>('displayMode');
    return r ?? <dynamic, dynamic>{};
  }

  static Future<void> setAudioDelay(int ms) =>
      _ch.invokeMethod<void>('audioDelay', <String, dynamic>{'ms': ms});

  /// Açıkken ses tuşları Android tarafında yakalanır, sistem çubuğu çıkmaz ve
  /// yeni seviye [onChanged] ile bildirilir. null verilince tuşlar sisteme döner.
  static Future<void> captureVolume(void Function(int level, int max)? onChanged) {
    _ch.setMethodCallHandler(onChanged == null
        ? null
        : (call) async {
            if (call.method == 'volumeChanged') {
              final v = call.arguments as Map;
              onChanged(v['level'] as int, v['max'] as int);
            }
          });
    return _ch.invokeMethod<void>(
        'captureVolume', <String, dynamic>{'on': onChanged != null});
  }

  /// Play Integrity token'i; alınamazsa null.
  static Future<String?> integrityToken(int project, String hash) =>
      _ch.invokeMethod<String>(
          'integrityToken', <String, dynamic>{'project': project, 'hash': hash});

  /// Fragman oynatıcısını önceden hazırlar (basınca daha çabuk açılsın).
  static Future<void> warmTrailer() => _ch.invokeMethod<void>('warmTrailer');

  /// Fragmanı uygulama içi pencerede oynatır. Pencere kapanınca döner;
  /// false ise oynatılamamıştır.
  static Future<bool> trailer(String id) async =>
      await _ch.invokeMethod<bool>('trailer', <String, dynamic>{'id': id}) ?? false;

  static Future<void> keepAwake(bool on) async {
    await _ch.invokeMethod<void>('keepAwake', <String, dynamic>{'on': on});
  }

  static Future<void> stop() async {
    await _ch.invokeMethod<void>('stop');
  }

  static Future<void> release() async {
    await _ch.invokeMethod<void>('release');
  }
}

/// Media3'ün SurfaceView'ını Flutter içine gömer (Hybrid Composition).
class Media3View extends StatefulWidget {
  /// 'fit' | 'fill' | 'zoom'
  final String resize;

  /// true: TextureView ile çizer (varsayılan SurfaceView).
  final bool texture;
  const Media3View({super.key, this.resize = 'fit', this.texture = false});

  @override
  State<Media3View> createState() => _Media3ViewState();
}

class _Media3ViewState extends State<Media3View> {
  static const String _viewType = 'iptv/media3_view';

  @override
  void didUpdateWidget(covariant Media3View oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.resize != widget.resize) {
      Media3Player.setResize(widget.resize).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return PlatformViewLink(
      viewType: _viewType,
      surfaceFactory: (context, controller) {
        return AndroidViewSurface(
          controller: controller as AndroidViewController,
          gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
        );
      },
      onCreatePlatformView: (params) {
        return PlatformViewsService.initSurfaceAndroidView(
          id: params.id,
          viewType: _viewType,
          layoutDirection: TextDirection.ltr,
          creationParams: <String, dynamic>{
            'resize': widget.resize,
            'texture': widget.texture,
          },
          creationParamsCodec: const StandardMessageCodec(),
          onFocus: () {
            params.onFocusChanged(true);
          },
        )
          ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
          ..create();
      },
    );
  }
}

/// Platform view kullanmadan, videoyu Flutter dokusu (Texture) olarak gösterir.
/// Zayıf cihazlarda arayüzün video üstünde akıcı kalmasını sağlar.
class Media3TextureView extends StatefulWidget {
  final BoxFit fit;
  final ValueListenable<Size> size; // videonun gerçek boyutu (en-boy oranı için)
  const Media3TextureView({super.key, required this.fit, required this.size});

  @override
  State<Media3TextureView> createState() => _Media3TextureViewState();
}

class _Media3TextureViewState extends State<Media3TextureView> {
  static int _awake = 0; // ekranı açık tutan görünüm sayısı
  int? _id;

  @override
  void initState() {
    super.initState();
    _awake++;
    Media3Player.keepAwake(true).catchError((_) {});
    Media3Player.createTexture().then((v) {
      if (mounted) setState(() => _id = v);
    }).catchError((_) {});
  }

  @override
  void dispose() {
    if (--_awake <= 0) {
      _awake = 0;
      Media3Player.keepAwake(false).catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = _id;
    if (id == null) return const ColoredBox(color: Color(0xFF000000));
    return ClipRect(
      child: ValueListenableBuilder<Size>(
        valueListenable: widget.size,
        builder: (context, s, _) {
          if (s.width <= 0 || s.height <= 0) {
            return Texture(textureId: id);
          }
          return SizedBox.expand(
            child: FittedBox(
              fit: widget.fit,
              child: SizedBox(
                width: s.width,
                height: s.height,
                child: Texture(textureId: id),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Alt katman etkinken oynatıcı ekranının arka planı şeffaf olmalıdır.
final ValueNotifier<bool> media3UnderlayActive = ValueNotifier<bool>(false);

/// Videonun yerini boş bırakır; görüntü arkadaki SurfaceView'dan gelir (HDR).
class Media3Underlay extends StatefulWidget {
  final BoxFit fit;
  final ValueListenable<Size> size;
  const Media3Underlay({super.key, required this.fit, required this.size});

  @override
  State<Media3Underlay> createState() => _Media3UnderlayState();
}

class _Media3UnderlayState extends State<Media3Underlay> {
  // Ölçek/oran değişince eski ve yeni görünüm kısa süre iç içe yaşar: canlı sayısı tutulur.
  static int _live = 0;
  Rect? _sent;

  @override
  void initState() {
    super.initState();
    widget.size.addListener(_changed);
    _live++;
    _Media3TextureViewState._awake++; // ortak sayaç
    Media3Player.keepAwake(true).catchError((_) {});
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  void _place() {
    if (!mounted) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final s = widget.size.value;
    final video = s.width > 0 && s.height > 0 ? s : box.size;
    final f = applyBoxFit(widget.fit, video, box.size);
    // BoxFit.cover kaynağı kırpar; alt katmanda görünüm ekrandan taşırılır.
    final k = f.destination.width / f.source.width;
    final dst = Alignment.center
        .inscribe(Size(video.width * k, video.height * (f.destination.height / f.source.height)),
            Offset.zero & box.size);
    final px = MediaQuery.of(context).devicePixelRatio;
    final o = box.localToGlobal(dst.topLeft);
    final r = Rect.fromLTWH(
        o.dx * px, o.dy * px, dst.width * px, dst.height * px);
    if (r == _sent) return;
    _sent = r;
    Media3Player.underlay(true, r).catchError((_) {});
    media3UnderlayActive.value = true;
  }

  @override
  Widget build(BuildContext context) {
    MediaQuery.of(context); // ekran değişince yeniden yerleştir
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
    return LayoutBuilder(builder: (context, _) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _place());
      return const SizedBox.expand();
    });
  }

  @override
  void dispose() {
    widget.size.removeListener(_changed);
    _live--;
    // Yerine yenisi geldiyse alt katmanı kaldırma; yeni görünüm yerini günceller.
    if (_live <= 0) {
      _live = 0;
      Media3Player.underlay(false).catchError((_) {});
    }
    if (--_Media3TextureViewState._awake <= 0) {
      _Media3TextureViewState._awake = 0;
      Media3Player.keepAwake(false).catchError((_) {});
    }
    // Saydam zemin yalnızca hiç alt katman kalmadıysa kapanır (aksi halde ekran siyaha döner).
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => media3UnderlayActive.value = _live > 0);
    super.dispose();
  }
}
