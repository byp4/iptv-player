import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// LibVLC oynatıcısına köprü. Her örnek bir `id` ile ayrılır; video Flutter dokusu (Texture) olarak çizilir.
class VlcPlayer {
  static const MethodChannel _ch = MethodChannel('iptv/vlc');
  static const EventChannel _ev = EventChannel('iptv/vlc/events');
  static Stream<Map<dynamic, dynamic>>? _events;
  static int _next = 1;

  static int newId() => _next++;

  /// Oynatıcıdan gelen olaylar (her olayda 'id' vardır): pos, state, tracks, size, error.
  static Stream<Map<dynamic, dynamic>> get events => _events ??= _ev
      .receiveBroadcastStream()
      .where((e) => e is Map)
      .map((e) => Map<dynamic, dynamic>.from(e as Map));

  /// Yeni oynatıcı ve Flutter dokusu oluşturur; doku kimliğini döner.
  static Future<int?> create(int id, List<String> options) =>
      _ch.invokeMethod<int>('create', <String, dynamic>{'id': id, 'options': options});

  static Future<void> open(
    int id, {
    required String url,
    Map<String, String> headers = const <String, String>{},
    required bool live,
    required int cacheMs,
    required String hw, // 'auto' | 'no' | 'force'
    String audioLang = '',
    String subLang = '',
  }) =>
      _ch.invokeMethod<void>('open', <String, dynamic>{
        'id': id,
        'url': url,
        'headers': headers,
        'live': live,
        'cacheMs': cacheMs,
        'hw': hw,
        'audioLang': audioLang,
        'subLang': subLang,
      });

  static Future<void> playPause(int id) =>
      _ch.invokeMethod<void>('playPause', <String, dynamic>{'id': id});

  static Future<void> seek(int id, int ms) =>
      _ch.invokeMethod<void>('seek', <String, dynamic>{'id': id, 'ms': ms});

  static Future<void> setRate(int id, double rate) =>
      _ch.invokeMethod<void>('setRate', <String, dynamic>{'id': id, 'rate': rate});

  /// type: 'audio' | 'text'; trackId: parça kimliği ya da 'no' (kapat).
  static Future<void> selectTrack(int id, String type, String trackId) =>
      _ch.invokeMethod<void>('selectTrack',
          <String, dynamic>{'id': id, 'type': type, 'track': trackId});

  static Future<Map<String, String>> stats(int id) async {
    final m = await _ch.invokeMethod<Map<dynamic, dynamic>>(
        'stats', <String, dynamic>{'id': id});
    final out = <String, String>{};
    if (m != null) {
      m.forEach((k, v) => out['$k'] = '$v');
    }
    return out;
  }

  static Future<void> keepAwake(bool on) =>
      _ch.invokeMethod<void>('keepAwake', <String, dynamic>{'on': on});

  static Future<void> stop(int id) =>
      _ch.invokeMethod<void>('stop', <String, dynamic>{'id': id});

  static Future<void> release(int id) =>
      _ch.invokeMethod<void>('release', <String, dynamic>{'id': id});
}

/// VLC videosunu Flutter dokusu olarak gösterir (platform view yok: arayüz video üstünde akıcı kalır).
class VlcTextureView extends StatefulWidget {
  final ValueListenable<int?> texture;
  final BoxFit fit;
  final ValueListenable<Size> size; // videonun gerçek (görünen) boyutu
  const VlcTextureView(
      {super.key, required this.texture, required this.fit, required this.size});

  @override
  State<VlcTextureView> createState() => _VlcTextureViewState();
}

class _VlcTextureViewState extends State<VlcTextureView> {
  static int _awake = 0; // ekranı açık tutan görünüm sayısı

  @override
  void initState() {
    super.initState();
    _awake++;
    VlcPlayer.keepAwake(true).catchError((_) {});
  }

  @override
  void dispose() {
    if (--_awake <= 0) {
      _awake = 0;
      VlcPlayer.keepAwake(false).catchError((_) {});
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int?>(
      valueListenable: widget.texture,
      builder: (context, id, _) {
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
      },
    );
  }
}
