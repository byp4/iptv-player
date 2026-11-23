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
  }) async {
    await _ch.invokeMethod<void>('open', <String, dynamic>{
      'url': url,
      'headers': headers,
      'live': live,
      'bufferMb': bufferMb,
      'audioLang': audioLang,
      'subLang': subLang,
      'liveStartMs': liveStartMs,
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
  const Media3View({super.key, this.resize = 'fit'});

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
          creationParams: <String, dynamic>{'resize': widget.resize},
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
