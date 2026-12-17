import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:crypto/crypto.dart' show md5;
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Afişleri diske kaydeden basit önbellek: aynı afiş bir daha ağdan inmez
/// (kategori değiştirirken / uygulamayı yeniden açınca anında gelir).
class DiskImageCache {
  static Directory? _dir;
  static Future<Directory?>? _dirF;
  static final http.Client _client = http.Client();
  static final Map<String, Future<Uint8List>> _pending = {};
  static int _active = 0;
  static final List<Completer<void>> _waiters = [];
  static const int _maxParallel = 12;
  static const int _maxBytes = 250 * 1024 * 1024;
  static bool _pruned = false;

  static Future<Directory?> _dirGet() {
    return _dirF ??= () async {
      try {
        final base = await getTemporaryDirectory();
        final d = Directory('${base.path}/posters');
        if (!d.existsSync()) d.createSync(recursive: true);
        _dir = d;
        return d;
      } catch (_) {
        return null;
      }
    }();
  }

  static String _name(String url) => md5.convert(url.codeUnits).toString();

  static Future<void> _acquire() async {
    if (_active < _maxParallel) {
      _active++;
      return;
    }
    final c = Completer<void>();
    _waiters.add(c);
    await c.future;
  }

  static void _release() {
    if (_waiters.isNotEmpty) {
      // LIFO: en son istenen (şu an ekranda olan) afiş önce iner; hızlı kaydırırken
      // ekrandan çıkmış eski afişler kuyrukta öne geçmez. Sayaç aynı kalır.
      _waiters.removeLast().complete();
    } else {
      _active--;
    }
  }

  /// Düşük öncelikli ön yükleme: indirme yuvaları doluysa atlanır (ekrandaki afişlerin
  /// yerini almaz). Sonraki satırlar / kategori gezinirken boş kutu görünmesin diye.
  static void prefetch(String url) {
    if (_active >= _maxParallel - 4 || _pending.containsKey(url)) return;
    get(url).then((_) {}, onError: (_) {});
  }

  static Future<void> remove(String url) async {
    try {
      final d = _dir;
      if (d != null) await File('${d.path}/${_name(url)}').delete();
    } catch (_) {}
  }

  static Future<Uint8List> get(String url) {
    return _pending.putIfAbsent(url, () => _fetch(url)).whenComplete(() {
      _pending.remove(url);
    });
  }

  static Future<Uint8List> _fetch(String url) async {
    final d = _dir ?? await _dirGet();
    File? f;
    if (d != null) {
      f = File('${d.path}/${_name(url)}');
      try {
        if (f.existsSync()) {
          final b = await f.readAsBytes();
          if (b.isNotEmpty) return b;
        }
      } catch (_) {}
    }
    await _acquire();
    try {
      final r = await _client
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200 || r.bodyBytes.isEmpty) {
        throw Exception('HTTP ${r.statusCode}');
      }
      final bytes = r.bodyBytes;
      if (f != null) {
        try {
          final tmp = File('${f.path}.tmp');
          await tmp.writeAsBytes(bytes, flush: false);
          await tmp.rename(f.path);
        } catch (_) {}
        _pruneOnce(d!);
      }
      return bytes;
    } finally {
      _release();
    }
  }

  // Oturumda bir kez: klasör sınırı aşıldıysa en eski dosyaları siler.
  static void _pruneOnce(Directory d) {
    if (_pruned) return;
    _pruned = true;
    Future.delayed(const Duration(seconds: 45), () async {
      try {
        final files = <File>[];
        var total = 0;
        await for (final e in d.list()) {
          if (e is File) {
            files.add(e);
            total += await e.length();
          }
        }
        if (total <= _maxBytes) return;
        final stats = <File, DateTime>{};
        for (final f in files) {
          stats[f] = (await f.stat()).modified;
        }
        files.sort((a, b) => stats[a]!.compareTo(stats[b]!));
        for (final f in files) {
          if (total <= _maxBytes * 0.8) break;
          final n = await f.length();
          await f.delete();
          total -= n;
        }
      } catch (_) {}
    });
  }
}

/// Diskte önbelleklenen ağ görüntüsü. ResizeImage ile sarılarak kullanılır.
class DiskImage extends ImageProvider<DiskImage> {
  final String url;
  const DiskImage(this.url);

  @override
  Future<DiskImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<DiskImage>(this);

  @override
  ImageStreamCompleter loadImage(DiskImage key, ImageDecoderCallback decode) {
    return MultiFrameImageStreamCompleter(
      codec: _load(key, decode),
      scale: 1.0,
      debugLabel: url,
    );
  }

  Future<ui.Codec> _load(DiskImage key, ImageDecoderCallback decode) async {
    final bytes = await DiskImageCache.get(key.url);
    try {
      final buf = await ui.ImmutableBuffer.fromUint8List(bytes);
      return await decode(buf);
    } catch (_) {
      // Bozuk / resim olmayan yanıt diskte kalmasın; sonraki istekte yeniden insin.
      await DiskImageCache.remove(key.url);
      rethrow;
    }
  }

  @override
  bool operator ==(Object other) => other is DiskImage && other.url == url;

  @override
  int get hashCode => url.hashCode;
}
