part of 'main.dart';

// ======================================================================
//  SQLite KATMANI (TiviMate tarzı)
//
//  Tek dosya: <uygulama dizini>/iptv.db  (WAL modu)
//   - channels  : çalma listesi (hesap başına). Açılışta ayrıştırma YOK.
//   - ch_meta   : listenin ne zaman / kaç öğeyle yazıldığı
//   - epg_src   : her XMLTV kaynağının geçerli sürümü (gen) ve zamanı
//   - epg_chan  : XMLTV kanalları (kimlik -> normalleştirilmiş ad)
//   - epg_prog  : program kayıtları (yalnızca yakın zaman penceresi)
//   - epg_short : kanal bazlı kısa EPG önbelleği (Xtream / Stalker)
//
//  Ağır yazma/okuma işleri ayrı isolate'ta kendi bağlantısıyla yapılır
//  (sqlite3 FFI her isolate'ta çalışır, WAL sayesinde okuyucular bloklanmaz).
//  Ana isolate yalnızca küçük, indeksli sorgular çalıştırır.
// ======================================================================

const int _kDbVersion = 1;

const List<String> _kSchema = [
  '''CREATE TABLE IF NOT EXISTS channels(
    acc TEXT NOT NULL,
    ord INTEGER NOT NULL,
    name TEXT NOT NULL,
    url TEXT NOT NULL,
    logo TEXT,
    grp TEXT NOT NULL,
    kind INTEGER NOT NULL,
    cid TEXT NOT NULL,
    rating REAL NOT NULL,
    added INTEGER NOT NULL,
    tvg TEXT NOT NULL,
    ep TEXT NOT NULL
  )''',
  'CREATE INDEX IF NOT EXISTS ix_ch_main ON channels(acc, ep, kind, ord)',
  'CREATE INDEX IF NOT EXISTS ix_ch_url ON channels(acc, url)',
  '''CREATE TABLE IF NOT EXISTS ch_meta(
    acc TEXT PRIMARY KEY,
    ts INTEGER NOT NULL,
    n INTEGER NOT NULL
  )''',
  '''CREATE TABLE IF NOT EXISTS epg_src(
    src TEXT PRIMARY KEY,
    gen INTEGER NOT NULL,
    ts INTEGER NOT NULL,
    lang TEXT NOT NULL,
    n INTEGER NOT NULL
  )''',
  '''CREATE TABLE IF NOT EXISTS epg_chan(
    src TEXT NOT NULL,
    gen INTEGER NOT NULL,
    cid TEXT NOT NULL,
    ckey TEXT NOT NULL,
    cc TEXT NOT NULL,
    nname TEXT NOT NULL,
    PRIMARY KEY(src, gen, cid)
  ) WITHOUT ROWID''',
  'CREATE INDEX IF NOT EXISTS ix_epg_chan_key ON epg_chan(src, gen, ckey)',
  'CREATE INDEX IF NOT EXISTS ix_epg_chan_name ON epg_chan(src, gen, nname)',
  '''CREATE TABLE IF NOT EXISTS epg_prog(
    src TEXT NOT NULL,
    gen INTEGER NOT NULL,
    cid TEXT NOT NULL,
    st INTEGER NOT NULL,
    en INTEGER NOT NULL,
    title TEXT NOT NULL,
    descr TEXT NOT NULL,
    lang TEXT NOT NULL,
    PRIMARY KEY(src, gen, cid, st)
  ) WITHOUT ROWID''',
  'CREATE INDEX IF NOT EXISTS ix_epg_prog_en ON epg_prog(en)',
  '''CREATE TABLE IF NOT EXISTS epg_short(
    url TEXT PRIMARY KEY,
    ts INTEGER NOT NULL,
    data TEXT NOT NULL
  )''',
];

class ChMeta {
  final int ts; // yazıldığı an (ms)
  final int n; // üst düzey öğe sayısı
  const ChMeta(this.ts, this.n);
}

// Sütun sırası: ord, name, url, logo, grp, kind, cid, rating, added, tvg
const String _kChCols = 'ord, name, url, logo, grp, kind, cid, rating, added, tvg';

Channel _chOfRow(List<Object?> r) => Channel(
      r[1] as String,
      r[2] as String,
      r[3] as String?,
      r[4] as String,
      Kind.values[r[5] as int],
      id: r[6] as String,
      rating: (r[7] as num).toDouble(),
      added: (r[8] as num).toInt(),
      tvgId: r[9] as String,
    );

class AppDb {
  static String path = '';
  static sq.Database? _db;

  static bool get ok => _db != null;
  static sq.Database? get db => _db;

  /// Uygulama açılışında bir kez çağrılır (main). Hata verirse uygulama
  /// yine çalışır; yalnızca önbellek/EPG veritabanı devre dışı kalır.
  static Future<void> init() async {
    try {
      if (Platform.isAndroid) {
        // Android 6'da yerel kütüphane yükleme sorununu önler (tek sefer, ana isolate).
        await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
      }
    } catch (_) {}
    try {
      final d = await getApplicationSupportDirectory();
      path = '${d.path}/iptv.db';
    } catch (_) {
      return;
    }
    try {
      _db = openAt(path, migrate: true);
    } catch (_) {
      // Bozuk dosya: veritabanı yalnızca önbellek olduğu için silip yeniden kur.
      try {
        _db?.dispose();
      } catch (_) {}
      _db = null;
      try {
        for (final s in const ['', '-wal', '-shm']) {
          final f = File('$path$s');
          if (f.existsSync()) f.deleteSync();
        }
        _db = openAt(path, migrate: true);
      } catch (_) {
        _db = null;
      }
    }
    // Açılışta hafif bakım: eski kısa EPG ve geçmiş programlar silinir.
    final now = DateTime.now().millisecondsSinceEpoch;
    exec('DELETE FROM epg_short WHERE ts < ?', [now - 2 * 3600 * 1000]);
    exec('DELETE FROM epg_prog WHERE en < ?', [now - 6 * 3600 * 1000]);
  }

  /// Bağlantı açar. Isolate'lar da bunu kullanır (migrate: false).
  static sq.Database openAt(String p, {bool migrate = false}) {
    final db = sq.sqlite3.open(p);
    try {
      db.execute('PRAGMA journal_mode = WAL');
      db.execute('PRAGMA synchronous = NORMAL');
      // Ana isolate'ı uzun süre bekletmemek için kısa; isolate'lar daha sabırlı.
      db.execute('PRAGMA busy_timeout = ${migrate ? 500 : 8000}');
      db.execute('PRAGMA temp_store = MEMORY');
      if (migrate) _migrate(db);
    } catch (_) {
      db.dispose();
      rethrow;
    }
    return db;
  }

  static void _migrate(sq.Database db) {
    final v = db.select('PRAGMA user_version').first['user_version'] as int;
    if (v >= _kDbVersion) return;
    db.execute('BEGIN');
    try {
      for (final s in _kSchema) {
        db.execute(s);
      }
      db.execute('PRAGMA user_version = $_kDbVersion');
      db.execute('COMMIT');
    } catch (_) {
      try {
        db.execute('ROLLBACK');
      } catch (_) {}
      rethrow;
    }
  }

  /// Hata yutan kısa yazma/silme (ana isolate).
  static void exec(String sql, [List<Object?> params = const []]) {
    final d = _db;
    if (d == null) return;
    try {
      d.execute(sql, params);
    } catch (_) {}
  }

  static ChMeta? chMeta(String acc) {
    final d = _db;
    if (d == null) return null;
    try {
      final rs = d.select('SELECT ts, n FROM ch_meta WHERE acc = ?', [acc]);
      if (rs.isEmpty) return null;
      final n = (rs.first['n'] as num).toInt();
      if (n <= 0) return null;
      return ChMeta((rs.first['ts'] as num).toInt(), n);
    } catch (_) {
      return null;
    }
  }

  /// Bir dizinin bölümleri (yalnızca istendiğinde, küçük sorgu).
  static List<Channel> episodes(String acc, String key) {
    final d = _db;
    if (d == null) return const <Channel>[];
    try {
      final rs = d.select(
          'SELECT $_kChCols FROM channels '
          'WHERE acc = ? AND ep = ? AND kind = ? ORDER BY ord',
          [acc, key, Kind.series.index]);
      return [for (final r in rs.rows) _chOfRow(r)];
    } catch (_) {
      return const <Channel>[];
    }
  }

  /// Tüm EPG verisini siler (fabrika ayarına dönüşte).
  static void clearEpg() {
    exec('DELETE FROM epg_prog');
    exec('DELETE FROM epg_chan');
    exec('DELETE FROM epg_src');
    exec('DELETE FROM epg_short');
  }
}

// ----------------------------------------------------------------------
//  Isolate işlevleri (compute ile çağrılır)
// ----------------------------------------------------------------------

/// args: [dbYolu, hesapId, List<Channel> gruplu liste, Map<String,List<Channel>> bölümler, ts]
/// Tek işlemde eskisini silip yenisini yazar: okuyucular işlem bitene kadar eski listeyi görür.
int dbSaveChannels(List<Object?> args) {
  final path = args[0] as String;
  final acc = args[1] as String;
  final list = args[2] as List<Channel>;
  final eps = args[3] as Map<String, List<Channel>>;
  final ts = args[4] as int;
  final db = AppDb.openAt(path);
  try {
    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute('DELETE FROM channels WHERE acc = ?', [acc]);
      final ins = db.prepare(
          'INSERT INTO channels(acc, ord, name, url, logo, grp, kind, cid, '
          'rating, added, tvg, ep) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)');
      var ord = 0;
      try {
        for (final c in list) {
          ins.execute([
            acc, ord++, c.name, c.url, c.logo, c.group, c.kind.index, c.id,
            c.rating, c.added, c.tvgId, '' //
          ]);
        }
        for (final e in eps.entries) {
          for (final c in e.value) {
            ins.execute([
              acc, ord++, c.name, c.url, c.logo, c.group, c.kind.index, c.id,
              c.rating, c.added, c.tvgId, e.key //
            ]);
          }
        }
      } finally {
        ins.dispose();
      }
      db.execute('INSERT OR REPLACE INTO ch_meta(acc, ts, n) VALUES(?,?,?)',
          [acc, ts, list.length]);
      db.execute('COMMIT');
    } catch (_) {
      try {
        db.execute('ROLLBACK');
      } catch (_) {}
      rethrow;
    }
    try {
      db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {}
    return list.length;
  } finally {
    db.dispose();
  }
}

/// args: [dbYolu, hesapId, List<int> türler]
/// Üst düzey öğeleri (bölümler hariç) tür tür, sayfa sayfa okur: bellek tepe noktası küçük kalır.
GroupedList dbLoadChannels(List<Object?> args) {
  final sw = Stopwatch()..start();
  final path = args[0] as String;
  final acc = args[1] as String;
  final kinds = (args[2] as List).cast<int>();
  final db = AppDb.openAt(path);
  final out = <Channel>[];
  try {
    final sel = db.prepare('SELECT $_kChCols FROM channels '
        "WHERE acc = ? AND ep = '' AND kind = ? AND ord > ? "
        'ORDER BY ord LIMIT 4000');
    try {
      for (final k in kinds) {
        var last = -1;
        while (true) {
          final rs = sel.select([acc, k, last]);
          if (rs.isEmpty) break;
          final rows = rs.rows;
          for (final r in rows) {
            out.add(_chOfRow(r));
          }
          last = (rows.last[0] as num).toInt();
          if (rows.length < 4000) break;
        }
      }
    } finally {
      sel.dispose();
    }
  } finally {
    db.dispose();
  }
  final g = GroupedList(out, <String, List<Channel>>{});
  g.tParse = sw.elapsedMilliseconds;
  g.fromV3 = true;
  return g;
}

/// args: [dbYolu, hesapId]
void dbDeleteAccount(List<Object?> args) {
  final db = AppDb.openAt(args[0] as String);
  try {
    db.execute('DELETE FROM channels WHERE acc = ?', [args[1]]);
    db.execute('DELETE FROM ch_meta WHERE acc = ?', [args[1]]);
  } finally {
    db.dispose();
  }
}
