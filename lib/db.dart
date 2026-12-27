part of 'main.dart';

// ======================================================================
//  SQLite: YALNIZCA EPG (rehber) için.
//  Kanal listesi eskisi gibi dosya önbelleğinde kalır (kanal/film/dizi
//  satırlarını veritabanına koymak 290 bin satır, 200+ MB dosya ve yavaşlık
//  getirdi). Burada yalnızca XMLTV programları tutulur.
//
//   epg_src   : kaynak (xmltv adresi karması) -> geçerli sürüm (gen)
//   epg_chan  : XMLTV kanalları (kimlik -> normalleştirilmiş ad)
//   epg_prog  : program kayıtları (yakın zaman penceresi)
//   epg_short : kanal bazlı kısa EPG önbelleği (Xtream / Stalker)
// ======================================================================

const int _kDbVersion = 2;

const List<String> _kSchema = [
  '''CREATE TABLE IF NOT EXISTS epg_src(
    src TEXT PRIMARY KEY,
    gen INTEGER NOT NULL,
    ts INTEGER NOT NULL,
    lang TEXT NOT NULL,
    n INTEGER NOT NULL
  )''',
  '''CREATE TABLE IF NOT EXISTS epg_chan(
    gen INTEGER NOT NULL,
    cid TEXT NOT NULL,
    ckey TEXT NOT NULL,
    cc TEXT NOT NULL,
    nname TEXT NOT NULL,
    PRIMARY KEY(gen, cid, ckey)
  ) WITHOUT ROWID''',
  'CREATE INDEX IF NOT EXISTS ix_epg_chan_key ON epg_chan(gen, ckey)',
  'CREATE INDEX IF NOT EXISTS ix_epg_chan_name ON epg_chan(gen, nname)',
  '''CREATE TABLE IF NOT EXISTS epg_prog(
    gen INTEGER NOT NULL,
    cid TEXT NOT NULL,
    st INTEGER NOT NULL,
    en INTEGER NOT NULL,
    title TEXT NOT NULL,
    descr TEXT NOT NULL,
    lang TEXT NOT NULL,
    PRIMARY KEY(gen, cid, st)
  ) WITHOUT ROWID''',
  '''CREATE TABLE IF NOT EXISTS epg_short(
    url TEXT PRIMARY KEY,
    ts INTEGER NOT NULL,
    data TEXT NOT NULL
  )''',
];

class AppDb {
  static String path = '';
  static String lastError = ''; // teşhis için (Ayarlar > Hakkında)
  static sq.Database? _db;

  static bool get ok => _db != null;
  static sq.Database? get db => _db;

  /// Açılışta bir kez (main). Hata verirse uygulama çalışır; yalnızca EPG veritabanı kapanır.
  /// WorkManager isolate'ı için: hiçbir dosyayı silmeden veritabanını açar
  /// (uygulama aynı anda açık olabilir).
  static Future<void> initBackground() async {
    try {
      if (Platform.isAndroid) {
        await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
      }
      final dir = await getApplicationSupportDirectory();
      path = '${dir.path}/epg.db';
      final td = Directory('${dir.path}/sqlite_tmp');
      if (!td.existsSync()) td.createSync(recursive: true);
      sq.sqlite3.tempDirectory ??= td.path;
      _db ??= openAt(path, migrate: true);
      _db!.execute('PRAGMA busy_timeout = 60000');
    } catch (e) {
      lastError = 'arka plan açılış: $e';
    }
  }

  static Future<void> init() async {
    try {
      if (Platform.isAndroid) {
        await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
      }
    } catch (_) {}
    Directory dir;
    try {
      dir = await getApplicationSupportDirectory();
    } catch (_) {
      return;
    }
    // Önceki denemelerden kalan büyük dosyaları temizle (yer açar, ayrıştırma gerektirmez).
    for (final n in const [
      'iptv.db',
      'iptv.db-wal',
      'iptv.db-shm',
      'epg_xmltv.json',
      'epg_ch.json'
    ]) {
      try {
        final f = File('${dir.path}/$n');
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
    path = '${dir.path}/epg.db';
    // Android'de SQLite'ın varsayılan geçici klasörü yok. temp_store=FILE iken (içe aktarma
    // isolate'ı) büyük alt sorgular "disk I/O error (6410 = GETTEMPPATH)" verir. Süreç genelinde
    // (tüm isolate'lar için) geçerli bir geçici klasör veriyoruz; HİÇBİR bağlantı açılmadan önce.
    // Arka plan güncellemesi şu an çalışıyorsa dosyalarına dokunma.
    final bgBusy = _freshFile('$path.running', const Duration(minutes: 15));
    try {
      final td = Directory('${dir.path}/sqlite_tmp');
      if (!td.existsSync()) td.createSync(recursive: true);
      for (final e in bgBusy ? const <FileSystemEntity>[] : td.listSync()) {
        try {
          e.deleteSync(recursive: true); // önceki oturumdan kalan geçici dosyalar
        } catch (_) {}
      }
      sq.sqlite3.tempDirectory = td.path;
    } catch (_) {}
    // Uygulama içe aktarma sırasında kapandıysa geçici EPG dosyaları kalır (50+ MB).
    try {
      for (final e in bgBusy ? const <FileSystemEntity>[] : dir.listSync()) {
        final n = e.path.split('/').last;
        if (e is File && n.startsWith('epg_dl_') && n.endsWith('.tmp')) {
          e.deleteSync();
        }
      }
    } catch (_) {}
    try {
      final sf = File('$path.slow');
      if (sf.existsSync()) sf.deleteSync();
    } catch (_) {}
    try {
      final pf = File('$path.pause'); // çökmeden kalan duraklatma işareti
      if (pf.existsSync()) pf.deleteSync();
    } catch (_) {}
    try {
      _db = openAt(path, migrate: true);
    } catch (e) {
      lastError = 'açılış: $e';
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
    final now = DateTime.now().millisecondsSinceEpoch;
    exec('DELETE FROM epg_short WHERE ts < ?', [now - 2 * 3600 * 1000]);
  }

  /// Bağlantı açar. Isolate de bunu kullanır (migrate: false).
  static sq.Database openAt(String p, {bool migrate = false}) {
    final db = sq.sqlite3.open(p);
    try {
      db.execute('PRAGMA journal_mode = WAL');
      db.execute('PRAGMA synchronous = NORMAL');
      db.execute('PRAGMA journal_size_limit = 16777216');
      db.execute('PRAGMA busy_timeout = ${migrate ? 300 : 60000}');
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
      // Sürüm 2: epg_chan bir kimlik için birden çok kanal adı tutar.
      db.execute('DROP TABLE IF EXISTS epg_chan');
      for (final s in _kSchema) {
        db.execute(s);
      }
      // Eski rehberde adlar eksik: yeniden indirilsin.
      db.execute('DELETE FROM epg_src');
      db.execute('DELETE FROM epg_prog');
      db.execute('DELETE FROM epg_short');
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

  static void clearEpg() {
    exec('DELETE FROM epg_prog');
    exec('DELETE FROM epg_chan');
    exec('DELETE FROM epg_src');
    exec('DELETE FROM epg_short');
  }

  /// Ayarlar'daki teşhis satırı.
  static String diag() {
    final d = _db;
    if (d == null) {
      return 'EPG veritabanı AÇILAMADI${lastError.isEmpty ? '' : ': $lastError'}';
    }
    try {
      // Not: epg_prog WITHOUT ROWID tablosunda COUNT(*) tüm tabloyu tarar ve milyonlarca
      // satırda arayüzü saniyelerce dondurur (Hakkında sekmesi her yenilenişte çağırır).
      // Bu yüzden satır sayısı sorgulanmaz, yalnızca dosya boyutu gösterilir.
      var size = 0;
      for (final s in const ['', '-wal']) {
        final f = File('$path$s');
        if (f.existsSync()) size += f.lengthSync();
      }
      return 'EPG veritabanı tamam • dosya ${(size / 1048576).toStringAsFixed(1)} MB'
          '${lastError.isEmpty ? '' : '\nSon hata: $lastError'}';
    } catch (e) {
      return 'EPG veritabanı okunamadı: $e';
    }
  }
}
