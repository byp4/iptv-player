part of 'main.dart';

class Programme {
  final String title;
  final DateTime start;
  final DateTime stop;
  final String desc;
  Programme(this.title, this.start, this.stop, [this.desc = '']);
}

String normName(String s) {
  var t = s.toLowerCase();
  const map = {
    'ı': 'i',
    'İ': 'i',
    'ş': 's',
    'ğ': 'g',
    'ü': 'u',
    'ö': 'o',
    'ç': 'c'
  };
  map.forEach((k, v) => t = t.replaceAll(k, v));
  t = t.replaceAll(RegExp(r'^\s*\|?[a-z]{2,3}\s*[|:\-]\s*'), '');
  t = t.replaceAll(RegExp(r'\b(hd|fhd|uhd|sd|4k|hevc|h265)\b'), '');
  return t.replaceAll(RegExp(r'[^a-z0-9]'), '');
}

String _unesc(String s) => s
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&apos;', "'")
    .replaceAll('&#39;', "'");

final RegExp _xmlTimeRe =
    RegExp(r'^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})?\s*([+-]\d{4})?');
final RegExp _langRe = RegExp(r'lang="([^"]*)"');

int? _xmlTime(String s) {
  final m = _xmlTimeRe.firstMatch(s.trim());
  if (m == null) return null;
  var t = DateTime.utc(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
    int.parse(m.group(4)!),
    int.parse(m.group(5)!),
    int.parse(m.group(6) ?? '0'),
  ).millisecondsSinceEpoch;
  final z = m.group(7);
  if (z != null) {
    final sign = z[0] == '-' ? -1 : 1;
    final h = int.parse(z.substring(1, 3));
    final mi = int.parse(z.substring(3, 5));
    t -= sign * (h * 60 + mi) * 60000;
  }
  return t;
}

// Kanal adındaki ülke ön eki (TR:, DE| ...) -> dil. Aynı isimli farklı ülke kanalları karışmasın.
const Map<String, String> _epgCcLang = {
  'tr': 'tr', 'de': 'de', 'at': 'de', 'ch': 'de', 'en': 'en', 'uk': 'en',
  'us': 'en', 'fr': 'fr', 'it': 'it', 'es': 'es', 'pt': 'pt', 'nl': 'nl',
  'ar': 'ar', 'ru': 'ru', 'pl': 'pl', 'ro': 'ro', 'az': 'az', 'gr': 'el',
  'bg': 'bg', 'rs': 'sr', 'hr': 'hr', 'al': 'sq', 'se': 'sv', 'no': 'no',
  'dk': 'da', 'fi': 'fi', 'ir': 'fa', 'kr': 'ko', 'jp': 'ja', 'cn': 'zh',
};

// Dili eşlemediğimiz ama ülke olduğunu bildiğimiz kodlar (ör. ATV.lv Letonya'nın ATV'si).
const Set<String> _epgOtherCc = {
  'lv', 'lt', 'ee', 'hu', 'cz', 'sk', 'si', 'ua', 'by', 'be', 'il', 'sa',
  'ae', 'eg', 'ma', 'dz', 'tn', 'ie', 'pk', 'in', 'th', 'vn', 'id', 'my',
  'sg', 'ph', 'br', 'mx', 'ca', 'au', 'nz', 'za', 'cy', 'mt', 'lu', 'is',
  'ge', 'am', 'kz', 'uz', 'mk', 'ba', 'me', 'md', 'xk', 'cl', 'co', 'pe',
};

bool _epgValidCc(String c) =>
    _epgCcLang.containsKey(c) || _epgOtherCc.contains(c);

/// "TR: TRT 1 FHD" -> "tr", "TRT 1" -> "" (ön ek yok / bilinmiyor).
String epgCcOf(String name) {
  final m = RegExp(r'^\s*\|?([A-Za-z]{2,3})\s*[|:\-]').firstMatch(name);
  final cc = m?.group(1)?.toLowerCase() ?? '';
  return _epgValidCc(cc) ? cc : '';
}

/// Önce kanal adındaki ön ek, yoksa grup adı ("TR ☀ ULUSAL" -> "tr").
String epgCcOfChannel(Channel c) {
  final a = epgCcOf(c.name);
  if (a.isNotEmpty) return a;
  final m = RegExp(r'^\s*\|?([A-Za-z]{2,3})(?![A-Za-z])').firstMatch(c.group);
  final g = m?.group(1)?.toLowerCase() ?? '';
  return _epgValidCc(g) ? g : '';
}

/// Boş / anlamsız / "program yok" türü yer tutucu başlıklar çizelgede görünmesin.
bool epgJunkTitle(String t) {
  final s = t.trim().toLowerCase();
  if (s.length < 2) return true;
  if (RegExp(r'^[\s\-_.…•*?!]+$').hasMatch(s)) return true;
  const bad = [
    'nav pieejama', 'programma nav', 'no information', 'no program',
    'no epg', 'not available', 'program yok', 'program bilgisi yok',
    'bilgi yok', 'yayın akışı yok', 'epg yok', 'keine information',
    'kein programm', 'sin información', 'pas de programme',
  ];
  for (final b in bad) {
    if (s.contains(b)) return true;
  }
  return false;
}

String _epgKey(String displayName, String id) {
  var cc = epgCcOf(displayName);
  if (cc.isEmpty) {
    final m = RegExp(r'\.([A-Za-z]{2})$').firstMatch(id.trim());
    final c = m?.group(1)?.toLowerCase() ?? '';
    if (_epgValidCc(c)) cc = c;
  }
  return '$cc|${normName(displayName)}';
}

List<String> _xmlPick(List<RegExpMatch> ms, List<String> prefs, bool strict) {
  String val(RegExpMatch m) => _unesc(m.group(2) ?? m.group(3) ?? '').trim();
  String lang(RegExpMatch m) =>
      (_langRe.firstMatch(m.group(1) ?? '')?.group(1) ?? '')
          .toLowerCase();
  for (final p in prefs) {
    for (final m in ms) {
      final l = lang(m);
      if (l.isNotEmpty &&
          (l == p || l.startsWith('$p-') || l.startsWith('${p}_'))) {
        final v = val(m);
        if (v.isNotEmpty) return [v, l];
      }
    }
  }
  for (final m in ms) {
    if (lang(m).isEmpty) {
      final v = val(m);
      if (v.isNotEmpty) return [v, ''];
    }
  }
  if (!strict) {
    for (final m in ms) {
      final v = val(m);
      if (v.isNotEmpty) return [v, lang(m)];
    }
  }
  return ['', ''];
}

// ---- XMLTV akış (stream) ayrıştırıcı -> SQLite ----
// Dosya diskten parça parça okunur (gzip ise akarken açılır); bellekte yalnızca küçük bir
// tampon tutulur. Pencere dışı programlar gövdesine bakılmadan atlanır. Sonuç doğrudan
// veritabanına yazılır; ana isolate'a hiçbir şey kopyalanmaz.
final RegExp _reStart = RegExp(r'\sstart="([^"]*)"');
final RegExp _reStop = RegExp(r'\sstop="([^"]*)"');
final RegExp _reChanAttr = RegExp(r'\schannel="([^"]*)"');
final RegExp _reIdAttr = RegExp(r'\sid="([^"]*)"');
final RegExp _reDisp = RegExp(
    r'<display-name[^>]*>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</display-name>',
    dotAll: true);
final RegExp _reTitle = RegExp(
    r'<title([^>]*)>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</title>',
    dotAll: true);
final RegExp _reDesc = RegExp(
    r'<desc([^>]*)>\s*(?:<!\[CDATA\[(.*?)\]\]>|([^<]*))\s*</desc>',
    dotAll: true);

/// args: [dbYolu, src, gen, uygulamaDili, dosyaYolu]. Saklanan program sayısını döner.
Future<List<int>> epgImportFile(List<Object> args) async {
  final dbPath = args[0] as String;
  final src = args[1] as String;
  final gen = args[2] as int;
  final appLang = args[3] as String;
  final filePath = args[4] as String;

  final fast = args.length > 5; // uygulama kapalı: arayüz için dinlenmeye gerek yok

  final db = AppDb.openAt(dbPath);
  try {
    db.execute('PRAGMA temp_store = FILE'); // zayıf kutuda RAM'i şişirme
    // Yarıda kalmış önceki aktarımların satırlarını temizle (veritabanı büyümesin).
    try {
      db.execute('DELETE FROM epg_prog WHERE gen NOT IN (SELECT gen FROM epg_src)');
      db.execute('DELETE FROM epg_chan WHERE gen NOT IN (SELECT gen FROM epg_src)');
    } catch (_) {}
    // Elde rehber varken yapılan yenileme acele etmez.
    final hasData = db
        .select('SELECT 1 FROM epg_src WHERE src = ?', [src]).isNotEmpty;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final from = nowMs - 3 * 3600 * 1000;
    final to = nowMs + 36 * 3600 * 1000;
    // Ucuz ön eleme: başlangıç günü pencerenin ±1 gün dışındaysa program hiç ayrıştırılmaz
    // (XMLTV çoğunlukla 7+ günlük veri taşır; programların çoğu burada elenir).
    String ymd(int ms) {
      final d = DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
      return '${d.year.toString().padLeft(4, '0')}'
          '${d.month.toString().padLeft(2, '0')}'
          '${d.day.toString().padLeft(2, '0')}';
    }

    final dayFrom = ymd(from - 24 * 3600 * 1000);
    final dayTo = ymd(to + 24 * 3600 * 1000);
    // Zayıf (≤4 çekirdek) TV kutularında arayüze daha çok pay bırak.
    final weak = Platform.numberOfProcessors <= 4;
    final rest = (weak ? 2 : 1) * (hasData ? 2 : 1);
    final slowPath = '$dbPath.slow'; // küçük ekranda yayın oynuyor

    final f = File(filePath);
    final raf = await f.open();
    final magic = await raf.read(2);
    await raf.close();
    final isGz = magic.length == 2 && magic[0] == 0x1f && magic[1] == 0x8b;
    Stream<List<int>> bytes = f.openRead();
    if (isGz) bytes = bytes.transform(gzip.decoder);
    final text = bytes.transform(const Utf8Decoder(allowMalformed: true));

    final insCh = db.prepare('INSERT OR REPLACE INTO epg_chan'
        '(gen, cid, ckey, cc, nname) VALUES(?,?,?,?,?)');
    final insPr = db.prepare('INSERT OR IGNORE INTO epg_prog'
        '(gen, cid, st, en, title, descr, lang) VALUES(?,?,?,?,?,?,?)');

    var pending = 0;
    var total = 0;
    // Satırlar önce bellekte birikir; yazma kilidi yalnızca kısa toplu yazma sırasında tutulur
    // (eskiden ayrıştırma boyunca tutuluyordu ve diğer yazarlar "database is locked" alıyordu).
    final chRows = <List<Object?>>[];
    final prRows = <List<Object?>>[];
    // Tanı: toplam, yazma ve bekleme süreleri ayrı ölçülür.
    final swAll = Stopwatch()..start();
    final swWrite = Stopwatch();
    var workUs = 0;
    var waitUs = 0;
    void flush() {
      if (chRows.isEmpty && prRows.isEmpty) {
        pending = 0;
        return;
      }
      swWrite.start();
      db.execute('BEGIN IMMEDIATE');
      try {
        for (final r in chRows) {
          insCh.execute(r);
        }
        for (final r in prRows) {
          insPr.execute(r);
        }
        db.execute('COMMIT');
      } catch (_) {
        try {
          db.execute('ROLLBACK');
        } catch (_) {}
        rethrow;
      }
      chRows.clear();
      prRows.clear();
      pending = 0;
      swWrite.stop();
    }

    void bump() {
      if (++pending >= 1000) flush();
    }
    final pausePath = '$dbPath.pause';

    final idToKey = <String, String>{};

    void addChannel(String id, String display) {
      final key = _epgKey(display, id);
      final bar = key.indexOf('|');
      // Aynı kimlik birçok yayında geçebilir (TR, DE, FHD...): her ad saklanır.
      // Programların dili için uygulama dilindeki ad önceliklidir.
      if (!idToKey.containsKey(id) || key.startsWith('$appLang|')) {
        idToKey[id] = key;
      }
      chRows.add(
          [gen, id, key, key.substring(0, bar), key.substring(bar + 1)]);
      bump();
      // Bazı panellerde programlar "KANAL.D.HD.tr" gibi ikinci bir kimlikte durur:
      // kimlikten de ad türetilir ("KANAL D HD"), dolu olan kimlik okurken seçilir.
      final im = RegExp(r'^(.+)\.[A-Za-z]{2}$').firstMatch(id);
      if (im != null) {
        final alias = _epgKey(im.group(1)!.replaceAll(RegExp(r'[._]+'), ' '), id);
        final ab = alias.indexOf('|');
        if (alias != key && ab < alias.length - 1) {
          chRows.add(
              [gen, id, alias, alias.substring(0, ab), alias.substring(ab + 1)]);
          bump();
        }
      }
    }

    try {
      var buf = '';
      final sw = Stopwatch();
      await for (final chunk in text) {
        sw.reset();
        sw.start();
        buf = buf.isEmpty ? chunk : buf + chunk;
        var pos = 0;
        // Konumlar önbelleğe alınır: bulunamayan etiket için tamponun tamamını her
        // programda yeniden taramak (O(n²)) içe aktarmayı dakikalarca uzatıyordu.
        var cs = -2, ps = -2; // -2: hesaplanmadı, -1: bu tamponda yok
        while (true) {
          if (cs != -1 && cs < pos) cs = buf.indexOf('<channel ', pos);
          if (ps != -1 && ps < pos) ps = buf.indexOf('<programme ', pos);
          if (cs < 0 && ps < 0) {
            final lt = buf.lastIndexOf('<');
            pos = lt >= pos ? lt : buf.length; // yarım kalmış etiketi sakla
            break;
          }
          final isProg = cs < 0 || (ps >= 0 && ps < cs);
          final s = isProg ? ps : cs;
          final oe = buf.indexOf('>', s);
          if (oe < 0) {
            pos = s;
            break;
          }
          if (isProg) {
            final i = buf.indexOf(' start="', s);
            if (i >= 0 && i < oe && i + 16 <= buf.length) {
              final sd = buf.substring(i + 8, i + 16);
              if (sd.compareTo(dayFrom) < 0 || sd.compareTo(dayTo) > 0) {
                pos = oe + 1; // gövdeyi taramadan sonraki etikete geç
                continue;
              }
            }
          }
          final selfClosed = buf.codeUnitAt(oe - 1) == 0x2F; // '/>'
          int bodyEnd;
          int end;
          if (selfClosed) {
            bodyEnd = oe;
            end = oe + 1;
          } else {
            final tag = isProg ? '</programme>' : '</channel>';
            final ce = buf.indexOf(tag, oe);
            if (ce < 0) {
              pos = s;
              break; // kapanış henüz gelmedi
            }
            bodyEnd = ce;
            end = ce + tag.length;
          }
          final open = buf.substring(s, oe);
          if (!isProg) {
            final id = _reIdAttr.firstMatch(open)?.group(1) ?? '';
            if (id.isNotEmpty) {
              var dn = '';
              if (!selfClosed) {
                final m = _reDisp.firstMatch(buf.substring(oe, bodyEnd));
                dn = _unesc(m?.group(1) ?? m?.group(2) ?? '').trim();
              }
              addChannel(id, dn.isEmpty ? id : dn);
            }
            pos = end;
            continue;
          }
          // ---- program
          final st = _xmlTime(_reStart.firstMatch(open)?.group(1) ?? '');
          final en = _xmlTime(_reStop.firstMatch(open)?.group(1) ?? '');
          pos = end;
          if (selfClosed || st == null || en == null || en < from || st > to) {
            continue; // pencere dışı: gövde hiç ayrıştırılmaz
          }
          final chId = _reChanAttr.firstMatch(open)?.group(1) ?? '';
          if (chId.isEmpty) continue;
          var key = idToKey[chId];
          if (key == null) {
            addChannel(chId, chId); // bildirilmemiş kanal: kimlikten türet
            key = idToKey[chId]!;
          }
          final cc = key.substring(0, key.indexOf('|'));
          final chLang = _epgCcLang[cc];
          final prefs = <String>[if (chLang != null) chLang, appLang];
          final body = buf.substring(oe + 1, bodyEnd);
          final tp = _xmlPick(_reTitle.allMatches(body).toList(), prefs, false);
          if (epgJunkTitle(tp[0])) continue;
          var desc = _xmlPick(
              _reDesc.allMatches(body).toList(), prefs, chLang != null)[0];
          if (desc.length > 500) desc = desc.substring(0, 500);
          prRows.add([gen, chId, st, en, tp[0], desc, tp[1]]);
          total++;
          bump();
        }
        buf = pos >= buf.length ? '' : (pos > 0 ? buf.substring(pos) : buf);
        if (buf.length > 8 * 1024 * 1024) buf = ''; // bozuk/dev tek parça: vazgeç
        // Arayüzü boğmamak için görev döngüsü: her parçanın işlenme süresinin
        // 1× (güçlü cihaz) / 2× (≤4 çekirdek) kadarı (en çok 60 ms) dinlen.
        final spent = sw.elapsedMicroseconds;
        workUs += spent;
        final us = fast ? 0 : spent * rest;
        var wait = us > 200000 ? 200000 : us;
        if (!fast && File(slowPath).existsSync()) wait = wait * 2 + 50000;
        // Tam ekran yayın açıkken durmaz, çok yavaş ilerler (yayına pay kalsın).
        if (!fast && File(pausePath).existsSync()) {
          wait = spent * 8 > 150000 ? spent * 8 : 150000;
          // Performans modu ('2'): oynatıcı kapanana kadar tamamen bekle (en çok 30 dk).
          var held = 0;
          while (held < 1800) {
            final pf = File(pausePath);
            String c = '';
            try {
              if (!pf.existsSync()) break;
              c = pf.readAsStringSync();
            } catch (_) {
              break;
            }
            if (c != '2') break;
            await Future.delayed(const Duration(seconds: 1));
            held++;
          }
        }
        final swWait = Stopwatch()..start();
        await Future.delayed(Duration(microseconds: wait));
        waitUs += swWait.elapsedMicroseconds;
      }
      flush();
    } catch (_) {
      rethrow;
    } finally {
      insCh.dispose();
      insPr.dispose();
    }

    // Yeni sürümü yayına al, eskisini ve yetim kayıtları temizle (tek işlem).
    final loopWriteMs = swWrite.elapsedMilliseconds;
    swWrite.start();
    db.execute('BEGIN IMMEDIATE');
    try {
      db.execute(
          'INSERT OR REPLACE INTO epg_src(src, gen, ts, lang, n) VALUES(?,?,?,?,?)',
          [src, gen, nowMs, appLang, total]);
      db.execute('COMMIT');
    } catch (_) {
      try {
        db.execute('ROLLBACK');
      } catch (_) {}
      rethrow;
    }
    // Eski sürüm temizliği YAYINDAN AYRI: burada hata olsa bile yeni rehber yayında kalır
    // (eskiden aynı işlemdeydi; temizlik düşünce yayın da geri alınıp rehber boş kalıyordu).
    try {
      db.execute('DELETE FROM epg_src WHERE ts < ?', [nowMs - 48 * 3600 * 1000]);
      db.execute(
          'DELETE FROM epg_src WHERE src NOT IN '
          '(SELECT src FROM epg_src ORDER BY ts DESC LIMIT 8)');
      db.execute(
          'DELETE FROM epg_prog WHERE gen NOT IN (SELECT gen FROM epg_src)');
      db.execute(
          'DELETE FROM epg_chan WHERE gen NOT IN (SELECT gen FROM epg_src)');
    } catch (_) {}
    try {
      final free = db.select('PRAGMA freelist_count').first.values.first as int;
      final pages = db.select('PRAGMA page_count').first.values.first as int;
      if (free * 3 > pages) db.execute('VACUUM');
    } catch (_) {}
    try {
      db.execute('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {}
    swWrite.stop();
    final writeMs = swWrite.elapsedMilliseconds;
    // Son temizlik döngü dışında olduğundan ayrıştırma payı sıfırın altına inmesin.
    var parseMs = workUs ~/ 1000 - loopWriteMs;
    if (parseMs < 0) parseMs = 0;
    return [total, swAll.elapsedMilliseconds, parseMs, writeMs, waitUs ~/ 1000];
  } finally {
    db.dispose();
  }
}

class _NotXtream implements Exception {}

/// get_live_streams yanıtından stream_id -> epg_channel_id eşlemesi çıkarır (isolate).
Map<String, String> parseXtEpgIds(Uint8List bytes) {
  final j = jsonDecode(utf8.decode(bytes, allowMalformed: true));
  final out = <String, String>{};
  if (j is! List) return out;
  for (final e in j) {
    if (e is! Map) continue;
    final eid = '${e['epg_channel_id'] ?? ''}'.trim();
    if (eid.isEmpty || eid == 'null') continue;
    out['${e['stream_id']}'] = eid;
  }
  return out;
}

class EpgService {
  static final Map<String, List<Programme>> _cache = {};
  static final Map<String, DateTime> _cacheAt = {};
  // XMLTV artık bellekte tutulmaz: yalnızca hangi kaynağın / sürümün geçerli olduğu bilinir.
  static String? _xmltvUrl;
  static DateTime? _xmltvAt;
  static int _gen = 0;
  static bool _importing = false;
  static String status = ''; // teşhis: Ayarlar'da gösterilir
  // Her başarılı XMLTV içe aktarmasından sonra artar; ekrandaki satırlar dinleyip yenilenir.
  static final ValueNotifier<int> ready = ValueNotifier<int>(0);
  static int _warmTries = 0;
  static Future<void>? _loading;

  // ---- Liste ayrımı: her oynatma listesinin rehberi, ayarı ve önbelleği ayrıdır.
  static String _hash(String v) =>
      sha256.convert(utf8.encode(v)).toString().substring(0, 16);

  /// Etkin listenin kimliği. Liste düzenlenirse (adres/MAC/kullanıcı) kimlik de değişir.
  static String get _tag {
    final a = app.active;
    if (a == null) return '';
    return _hash(
        '${a.id}|${a.type}|${a.url}|${a.server}|${a.user}|${a.portal}|${a.mac}');
  }

  // Aynı adresin rehberi bir kez saklanır; bütün listeler ortak kullanır.
  static String _srcOf(String url) => _hash(url);

  static String _ownTag = '';

  // Liste değiştiyse önceki listeden kalan bellek durumu atılır.
  static void _check() {
    _migrate();
    final t = _tag;
    if (t == _ownTag) return;
    _ownTag = t;
    _xmltvUrl = null;
    _xmltvAt = null;
    _gen = 0;
    _loading = null;
    _badHosts.clear();
    _hostFails.clear();
    _xtIds = null;
    _xtIdsFor = null;
    _xtIdsLoading = null;
    _votes.clear();
    _calDone = false;
    _calN = 0;
  }

  // Eskiden tüm listelere ortak olan ayarlar, o an etkin listeye taşınır (bir kez).
  // notifyListeners çağrılmaz: ekran çizilirken de güvenle çalışır.
  static void _migrate() {
    final a = app.active;
    if (a == null) return;
    for (final k in const ['epg_url', 'epg_shift_min']) {
      final old = app._s[k] ?? '';
      if (old.isEmpty) continue;
      final nk = '${k}_${a.id}';
      app._s[nk] = old;
      app._s[k] = '';
      SharedPreferences.getInstance().then((p) async {
        await p.setString('s_$nk', old);
        await p.setString('s_$k', '');
      });
    }
  }

  static String _key(String k) {
    _migrate();
    return '${k}_${app.active?.id ?? ''}';
  }

  /// Etkin listeye elle girilmiş XMLTV adresi.
  static String get manualUrl => app.s(_key('epg_url')).trim();
  static Future<void> setManualUrl(String v) =>
      app.setS(_key('epg_url'), v.trim());

  // StalkerProxy istemcisi gerçekten etkin listeye mi ait?
  static bool _isActiveStalker(StalkerClient cl) {
    final a = app.active;
    return a != null &&
        a.type == 'stalker' &&
        cl.portal == a.portal &&
        cl.mac == a.mac;
  }

  static void reset() {
    _badHosts.clear();
    _hostFails.clear();
    _cache.clear();
    _cacheAt.clear();
    _xmltvUrl = null; // sonraki istekte veritabanından yeniden bağlanır (indirme yok)
    _xmltvAt = null;
    _gen = 0;
    _xtIds = null;
    _xtIdsFor = null;
    _inflight.clear();
    _votes.clear();
    _calDone = false;
    _calN = 0;
    AppDb.exec('DELETE FROM epg_short');
  }

  // ---- Kanal bazlı kısa EPG önbelleği (Xtream / Stalker): epg_short tablosu
  static List<Programme>? _readShort(String url) {
    final db = AppDb.db;
    if (db == null) return null;
    try {
      final rs = db.select('SELECT ts, data FROM epg_short WHERE url = ?', ['$url#v3']);
      if (rs.isEmpty) return null;
      final at =
          DateTime.fromMillisecondsSinceEpoch((rs.first['ts'] as num).toInt());
      final j = jsonDecode(rs.first['data'] as String) as List;
      final list = <Programme>[
        for (final r in j)
          Programme(
              r[0] as String,
              DateTime.fromMillisecondsSinceEpoch((r[1] as num).toInt()),
              DateTime.fromMillisecondsSinceEpoch((r[2] as num).toInt()),
              r[3] as String)
      ];
      if (!_usable(list, at)) return null;
      _cache[url] = list;
      _cacheAt[url] = at;
      return list;
    } catch (_) {
      return null;
    }
  }

  static void _writeShort(String url, List<Programme> l, DateTime at) {
    if (_importing) return; // içe aktarma sürerken yazma kilidini bekleyip UI'ı takma
    AppDb.exec('INSERT OR REPLACE INTO epg_short(url, ts, data) VALUES(?,?,?)', [
      '$url#v3', // v3: eski (saat kaymalı / yanlış düzeltilmiş) önbellek kayıtları yok sayılır
      at.millisecondsSinceEpoch,
      jsonEncode([
        for (final p in l)
          [
            p.title,
            p.start.millisecondsSinceEpoch,
            p.stop.millisecondsSinceEpoch,
            p.desc.length > 400 ? p.desc.substring(0, 400) : p.desc
          ]
      ])
    ]);
  }

  // Kayıt hâlâ kullanılabilir mi? Şu an yayında bir program içermeli ve çok eski olmamalı.
  static bool _usable(List<Programme> hit, DateTime at) {
    final now = DateTime.now();
    final age = now.difference(at);
    if (hit.isEmpty) return age.inMinutes < 1; // geçici hata kalıcı "bilgi yok" olmasın
    if (age.inMinutes >= 45) return false;
    return hit.any((p) => !p.start.isAfter(now) && p.stop.isAfter(now));
  }

  // Bazı portallar (Stalker / Xtream) program saatlerini gerçek UTC yerine "duvar saati"
  // gibi (yerel saat UTC sanılarak) gönderir; her şey cihazın UTC farkı kadar (ör. Türkiye
  // için +3 saat) ileri görünür ve şu anki program yerine bir öncekisi "şimdi" olur.
  // Kısa EPG'nin ilk kaydı normalde yayındaki programdır: ilk kayıt gelecekte görünüyor
  // ama cihazın saat farkı kadar geri alınınca şu anı kapsıyorsa tüm liste kaydırılır.
  static List<Programme> _unskew(List<Programme> l) {
    if (l.isEmpty) return l;
    final now = DateTime.now();
    final tz = now.timeZoneOffset;
    if (tz == Duration.zero) return l;
    final sorted = [...l]..sort((a, b) => a.start.compareTo(b.start));
    final first = sorted.first;
    if (!first.start.isAfter(now)) return l;
    final d = -tz;
    final ok = sorted.any(
        (p) => !p.start.add(d).isAfter(now) && p.stop.add(d).isAfter(now));
    if (!ok) return l;
    return [
      for (final p in l) Programme(p.title, p.start.add(d), p.stop.add(d), p.desc)
    ];
  }

  // Kaynakta bazı programların bitişi yanlış gelir (ör. 19:00-02:00 haber, içinde 20:00'de
  // başlayan dizi var). Sonraki program başlayınca öncekini orada bitir; aynı başlangıçlı
  // kopyalardan yalnızca en kısa olanı tut. Böylece rehber satırı yanlış programı göstermez.
  static List<Programme> _fixOverlaps(List<Programme> l) {
    if (l.length < 2) return l;
    final out = <Programme>[];
    for (final p in l) {
      if (out.isNotEmpty && out.last.start == p.start) continue; // sıralı: ilki en kısa
      if (out.isNotEmpty && p.start.isBefore(out.last.stop)) {
        final q = out.removeLast();
        out.add(Programme(q.title, q.start, p.start, q.desc));
      }
      out.add(p);
    }
    return out;
  }

  // Arka arkaya gelen aynı isimli kayıtlar (ör. "Gözleri KaraDeniz 04:00-05:00" +
  // "Gözleri KaraDeniz 05:00-05:30") rehberde çift görünmesin diye tek programa birleşir.
  static List<Programme> _mergeSame(List<Programme> l) {
    if (l.length < 2) return l;
    String k(String t) => normName(t);
    final out = <Programme>[];
    for (final p in l) {
      if (out.isNotEmpty) {
        final q = out.last;
        final gap = p.start.difference(q.stop).inMinutes;
        if (k(q.title) == k(p.title) && gap <= 5 && gap >= -5) {
          out[out.length - 1] = Programme(
              q.title,
              q.start,
              p.stop.isAfter(q.stop) ? p.stop : q.stop,
              q.desc.isNotEmpty ? q.desc : p.desc);
          continue;
        }
      }
      out.add(p);
    }
    return out;
  }

  // EPG saat farkı: 'auto' (varsayılan) ya da elle girilmiş dakika.
  // Otomatik: XMLTV verisi, panelin kısa EPG'si (zaman damgası) ile karşılaştırılıp
  // aradaki fark (ör. rehber +3 saat ileride) kendiliğinden bulunur ve geri alınır.
  static String get _shiftMode => app.s(_key('epg_shift_min'), 'auto');
  static bool get isAuto => _shiftMode == 'auto';
  static int get autoShiftMin => int.tryParse(app.s(_key('epg_auto_shift'), '0')) ?? 0;
  static int get shiftMin =>
      isAuto ? autoShiftMin : (int.tryParse(_shiftMode) ?? 0);

  static List<Programme> _shiftBy(List<Programme> l, int m) {
    if (m == 0 || l.isEmpty) return l;
    final d = Duration(minutes: m);
    return [
      for (final p in l) Programme(p.title, p.start.add(d), p.stop.add(d), p.desc)
    ];
  }

  // Elle girilen fark her kaynağa uygulanır (okurken; önbelleğe yazılmaz).
  static List<Programme> _applyShift(List<Programme> l) =>
      isAuto ? l : _shiftBy(l, shiftMin);

  // Otomatik fark yalnızca XMLTV kaynaklı verilere uygulanır (kısa EPG zaten düzeltiliyor).
  static List<Programme> _xmlAuto(List<Programme> l) =>
      isAuto ? _shiftBy(l, autoShiftMin) : l;

  static Future<void> setShift(String mode) async {
    await app.setS(_key('epg_shift_min'), mode); // 'auto' ya da dakika
    _dropCaches();
    ready.value++; // açık satırlar / paneller yeniden okusun
  }

  static void _dropCaches() {
    _cache.clear();
    _cacheAt.clear();
    _inflight.clear();
    AppDb.exec('DELETE FROM epg_short');
  }

  // ---- Otomatik saat kalibrasyonu
  static final Map<int, int> _votes = {};
  static bool _calBusy = false;
  static bool _calDone = false;
  static int _calN = 0;

  static Future<List<Programme>?> _reference(Channel c) async {
    final a = app.active;
    try {
      if (a != null && a.type == 'xtream') {
        final id =
            RegExp(r'/(\d+)(?:\.\w+)?(?:\?.*)?$').firstMatch(c.url)?.group(1);
        if (id != null) return await _xtream(a, id);
      }
      final r = await _xtreamFromM3u(a, c);
      if (r != null) return r;
      if (c.url.startsWith('http://127.0.0.1:${StalkerProxy.port}/')) {
        return await _stalker(c);
      }
    } catch (_) {}
    return null;
  }

  // XMLTV'den gelen ham liste [x] ile panelin zaman damgalı kısa EPG'sini karşılaştırır.
  static void _calibrate(Channel c, List<Programme> x) {
    if (!isAuto || _calBusy || _calDone || _calN >= 15 || x.isEmpty) return;
    _calBusy = true;
    _calN++;
    final tag = _tag;
    () async {
      try {
        final ref = await _reference(c);
        if (ref == null || ref.isEmpty || tag != _tag) return;
        for (final r in ref) {
          final k = normName(r.title);
          if (k.isEmpty) continue;
          int? best;
          for (final p in x) {
            if (normName(p.title) != k) continue;
            final d = p.start.difference(r.start).inMinutes;
            if (d.abs() > 14 * 60) continue;
            if (best == null || d.abs() < best.abs()) best = d;
          }
          if (best == null) continue;
          final q = ((best / 15).round()) * 15;
          _votes[q] = (_votes[q] ?? 0) + 1;
        }
        var total = 0, top = 0, topK = 0;
        _votes.forEach((k, v) {
          total += v;
          if (v > top) {
            top = v;
            topK = k;
          }
        });
        if (top >= 3 && top * 2 > total) {
          _calDone = true;
          final want = -topK; // rehber topK dakika ileride -> geri al
          if (want != autoShiftMin) {
            await app.setS(_key('epg_auto_shift'), '$want');
            _dropCaches();
            ready.value++;
          }
          status = 'otomatik saat farkı: ${want >= 0 ? '+' : ''}$want dk';
        }
      } catch (_) {
      } finally {
        _calBusy = false;
      }
    }();
  }

  static String? _pickUrl() {
    final manual = manualUrl;
    if (manual.isNotEmpty) return manual;
    var n = 0;
    for (final c in app.channels) {
      final u = _autoXmltvUrl(c);
      if (u != null) return u;
      if (++n > 60) break;
    }
    return null;
  }

  /// Ayarlar > IPTV > "EPG'yi yenile": önbelleği siler, rehberi baştan indirir.
  static Future<String> refreshNow() async {
    _check();
    if (_importing) return 'EPG zaten güncelleniyor, biraz bekle…';
    reset();
    var url = _pickUrl();
    if (url != null &&
        url != manualUrl &&
        !_attach(url) &&
        _coveredByShared() == true) {
      for (final g in _sharedGuides()) {
        final u = app.s('epgsrc_${g.src}');
        if (u.isNotEmpty) {
          url = u;
          break;
        }
      }
    }
    if (url == null) return 'EPG adresi bulunamadı (M3U için XMLTV adresi ekle)';
    try {
      await _downloadXmltv(url);
    } catch (e) {
      return 'EPG yenilenemedi: $e';
    }
    return status.startsWith('hata')
        ? 'EPG yenilenemedi: $status'
        : 'EPG yenilendi';
  }

  // ---- Kendiliğinden güncelleme: rehber eksik, eski ya da bitmek üzereyse indirir.
  // İndirme başarısız olursa artan aralıklarla yeniden dener; elle yenileme gerekmez.
  static Timer? _auto;
  static DateTime? _lastTry;
  static int _fails = 0;
  static bool _autoBusy = false;

  static DateTime? _startedAt;

  static void startAuto() {
    if (_auto != null) return;
    _startedAt = DateTime.now();
    _auto = Timer.periodic(const Duration(minutes: 1), (_) => ensureFresh());
    // Açılışta ekran otursun, sonra hemen bak.
    Timer(const Duration(seconds: 10), ensureFresh);
  }

  // Rehber durumu. empty: süren ya da gelecek hiç program yok. low: kanalların
  // yarıdan azında 3 saat sonrası için program var. Sayım arka plan isolate'ında.
  static Future<({bool empty, bool low})> _coverage() async {
    const unknown = (empty: false, low: false);
    if (AppDb.db == null || _gen == 0) return unknown;
    final now = DateTime.now().millisecondsSinceEpoch;
    final r = await _EpgReader.run(['cover', _gen, now, now + 3 * 3600 * 1000]);
    if (r.isEmpty) return unknown;
    final total = (r.first[0] as num).toInt();
    final current = (r.first[1] as num?)?.toInt() ?? 0;
    final ahead = (r.first[2] as num?)?.toInt() ?? 0;
    return (empty: current == 0, low: ahead * 2 < total);
  }

  static Future<void> ensureFresh() async {
    if (_autoBusy || headless || _importing || _bgBusy || !AppDb.ok) return;
    final a = app.active;
    if (a == null || app.loading || app.softLoading) return;
    _check();
    final wait = const [2, 5, 15, 30][math.min(_fails, 3)];
    if (_lastTry != null &&
        DateTime.now().difference(_lastTry!).inMinutes < wait) {
      return;
    }
    _autoBusy = true;
    try {
      if (a.type == 'stalker' && !playerActive) {
        await prepareStalker(maxAgeHours: _autoStaleHours);
      }
      var url = _pickUrl() ?? app.s('epg_last2_${a.id}').trim();
      if (url.isEmpty) return;
      var have = _attach(url);
      // Kendi kopyası yoksa ortak rehber kullanılıyor olabilir: o eskidiyse tazele.
      if (!have && url != manualUrl && _coveredByShared() == true) {
        final g = _sharedGuides().first;
        final u = app.s('epgsrc_${g.src}');
        final age = DateTime.now().millisecondsSinceEpoch - g.ts;
        if (u.isEmpty || age < _autoStaleHours * 3600000) return;
        url = u;
      }
      var urgent = !have;
      if (have) {
        final age = DateTime.now().difference(_xmltvAt!).inHours;
        final c = await _coverage();
        urgent = c.empty;
        // Kaynak kısa rehber veriyorsa sürekli indirmesin diye yaş sınırları.
        final due = (c.empty && age >= 1) ||
            (c.low && age >= 3) ||
            age >= _autoStaleHours;
        if (!due) return;
        // Ekranda hâlâ program varken açılışın ilk 5 dakikasında indirme yapılmaz.
        if (!c.empty &&
            _startedAt != null &&
            DateTime.now().difference(_startedAt!).inMinutes < 5) {
          return;
        }
        // İzlerken yalnızca rehber bitmişse / azalmışsa indirilir.
        if (playerActive && !c.empty && !c.low) return;
      }
      if (!urgent && _interrupted(const Duration(hours: 2))) return;
      if (_interrupted(const Duration(minutes: 30))) return;
      _lastTry = DateTime.now();
      _fails++; // başarılı olursa sıfırlanır
      await _downloadXmltv(url);
      if (status.startsWith('hazır')) _fails = 0;
    } catch (_) {
    } finally {
      _autoBusy = false;
    }
  }

  static bool headless = false; // WorkManager isolate'ında çalışıyor

  /// Uygulama kapalıyken: XMLTV (M3U / Xtream / elle adres) ve Stalker toplu rehberi.
  static Future<String> refreshHeadless(Account a) async {
    _check();
    final out = <String>[];
    var url = manualUrl;
    if (url.isEmpty) url = app.s('epg_last2_${a.id}').trim();
    if (url.isEmpty) {
      url = _autoXmltvUrl(Channel('', '', null, '', Kind.live)) ?? '';
    }
    // Kendi kopyası hiç olmayan liste ortak rehberi kullanıyor demektir: onu tazele.
    if (url.isNotEmpty && url != manualUrl && !_attach(url)) {
      for (final g in _sharedGuides()) {
        final u = app.s('epgsrc_${g.src}');
        if (u.isNotEmpty) {
          url = u;
          break;
        }
      }
    }
    if (url.isNotEmpty) {
      if (_attach(url) && DateTime.now().difference(_xmltvAt!).inHours < 5) {
        out.add('rehber güncel');
      } else {
        status = '';
        await _downloadXmltv(url);
        out.add(status.startsWith('hazır') ? 'rehber güncellendi' : 'rehber alınamadı');
      }
    }
    if (a.type == 'stalker') {
      final cl = StalkerClient(a.portal, a.mac);
      await cl.handshake();
      StalkerProxy.client = cl;
      status = '';
      await prepareStalker(maxAgeHours: 5);
      out.add(status.isEmpty ? 'stalker rehberi güncel' : status.split('\n').first);
    }
    return out.isEmpty ? 'EPG adresi bulunamadı' : out.join(' • ');
  }

  /// Arka plan görevi veritabanını yenilediyse ekrandaki rehberi ona bağlar.
  static void syncFromDb() {
    _check();
    final url = _xmltvUrl;
    final db = AppDb.db;
    if (_importing || db == null) return;
    if (url == null) {
      if (app.active?.type == 'stalker') {
        _cache.clear();
        _cacheAt.clear();
        ready.value++;
      }
      return;
    }
    final old = _gen;
    if (!_attach(url) || _gen == old) return;
    _cache.clear();
    _cacheAt.clear();
    AppDb.exec('DELETE FROM epg_short');
    ready.value++;
  }

  static final Map<String, Future<List<Programme>>> _inflight = {};

  static Future<List<Programme>> forChannel(Channel c) async =>
      _applyShift(await _forChannelRaw(c));

  static Future<List<Programme>> _forChannelRaw(Channel c) {
    _check();
    // Stalker kanal adresleri tüm portallarda aynı olabilir: anahtara liste eklenir.
    final tag = _tag;
    final key = '$tag|${c.url}';
    final hit = _cache[key];
    final at = _cacheAt[key];
    if (hit != null && at != null && _usable(hit, at)) {
      return Future.value(hit);
    }
    final d = _readShort(key);
    if (d != null) return Future.value(d);
    // Aynı kanal için satır ve sağ panel aynı isteği paylaşır.
    return _inflight[key] ??= _forChannelNet(c, key, tag).whenComplete(() {
      _inflight.remove(key);
    });
  }

  static Future<List<Programme>> _forChannelNet(
      Channel c, String key, String tag) async {
    List<Programme> out = [];
    try {
      out = await _fetch(c);
      if (out.isEmpty && tag == _tag) out = await _fromShared(c);
    } catch (_) {}
    if (tag != _tag) return []; // bu arada liste değişti: sonucu saklama
    out.removeWhere((p) => epgJunkTitle(p.title));
    out.sort((a, b) {
      final k = a.start.compareTo(b.start);
      return k != 0 ? k : a.stop.compareTo(b.stop);
    });
    out = _mergeSame(_fixOverlaps(out));
    final now = DateTime.now();
    _cache[key] = out;
    _cacheAt[key] = now;
    if (out.isNotEmpty) _writeShort(key, out, now);
    return out;
  }

  // ---- Ortak rehber: başka listenin hazır XMLTV rehberi ülke + kanal adıyla kullanılır.
  static const int _kSharedMaxAge = 36 * 3600 * 1000;

  static List<({String src, int gen, int ts})> _sharedGuides() {
    final db = AppDb.db;
    if (db == null) return const [];
    try {
      final rs = db.select(
          'SELECT src, gen, ts FROM epg_src WHERE lang = ? AND ts > ? '
          'ORDER BY ts DESC LIMIT 4',
          [
            isEn ? 'en' : 'tr',
            DateTime.now().millisecondsSinceEpoch - _kSharedMaxAge
          ]);
      return [
        for (final r in rs)
          (
            src: r['src'] as String,
            gen: (r['gen'] as num).toInt(),
            ts: (r['ts'] as num).toInt()
          )
      ];
    } catch (_) {
      return const [];
    }
  }

  static String _covKey = '';
  static bool _covered = false;

  /// Hazır rehberler bu listenin canlı kanallarının en az %60'ını karşılıyor mu?
  /// null = kanal listesi henüz yüklenmedi (karar sonra verilir).
  static bool? _coveredByShared() {
    final guides = _sharedGuides();
    final db = AppDb.db;
    if (guides.isEmpty || db == null) return false;
    final live = [
      for (final c in app.channels)
        if (c.kind == Kind.live) c
    ];
    if (live.isEmpty) return null;
    final key = '$_tag|${live.length}|${guides.map((g) => g.gen).join(',')}';
    if (key == _covKey) return _covered;
    final step = math.max(1, live.length ~/ 60);
    final now = DateTime.now().millisecondsSinceEpoch;
    var total = 0, hit = 0;
    final used = <String>{};
    try {
      for (var i = 0; i < live.length && total < 60; i += step) {
        final c = live[i];
        final n = normName(c.name);
        if (n.isEmpty) continue;
        total++;
        final cc = epgCcOfChannel(c);
        for (final g in guides) {
          final rs = db.select(
              'SELECT 1 FROM epg_chan c WHERE c.gen = ? AND '
              '${cc.isEmpty ? 'c.nname = ?' : 'c.ckey IN (?, ?)'} AND EXISTS('
              'SELECT 1 FROM epg_prog p WHERE p.gen = c.gen AND p.cid = c.cid '
              'AND p.en > ?) LIMIT 1',
              [g.gen, if (cc.isEmpty) n else ...['$cc|$n', '|$n'], now]);
          if (rs.isNotEmpty) {
            hit++;
            used.add(g.src);
            break;
          }
        }
      }
    } catch (_) {
      return false;
    }
    _covKey = key;
    _covered = total > 0 && hit * 100 >= total * 60;
    // Ödünç alınan rehber eskidiyse sahibi açılmasa da tazelensin.
    if (_covered) {
      for (final g in guides) {
        if (!used.contains(g.src) || now - g.ts < 6 * 3600 * 1000) continue;
        final u = app.s('epgsrc_${g.src}');
        if (u.isNotEmpty) {
          _refreshLater(u);
          break;
        }
      }
    }
    return _covered;
  }

  // Listenin kendi kaynağında programı olmayan kanal için hazır rehberlere bakılır.
  static Future<List<Programme>> _fromShared(Channel c) async {
    final n = normName(c.name);
    if (n.isEmpty) return [];
    final cc = epgCcOfChannel(c);
    for (final g in _sharedGuides()) {
      final rows = await _EpgReader.run(
          ['name', g.gen, _from, n, cc, isEn ? 'en' : 'tr']);
      if (rows.isNotEmpty) return _xmlAuto(_rows(rows));
    }
    return [];
  }

  // Rehber veritabanında hazırsa ağa hiç çıkmadan oradan cevapla.
  static Future<List<Programme>> _fromDbFirst(Channel c) async {
    if (!AppDb.ok) return [];
    final manual = manualUrl;
    final url = manual.isNotEmpty ? manual : _autoXmltvUrl(c);
    if (url == null) return [];
    if (_xmltvUrl != url || _gen == 0) {
      if (!_attach(url)) return [];
    }
    final raw = await _queryProgs(c, url);
    _calibrate(c, raw);
    return _xmlAuto(raw);
  }

  static Future<List<Programme>> _fetch(Channel c) async {
    // M3U: adresten Xtream bilgisi (host/user/pass/id) çıkarılabiliyorsa Xtream gibi davran:
    // önce panelin kısa EPG'si (saat kayması düzeltmesiyle), olmazsa aşağıdaki XMLTV yolu.
    final a0 = app.active;
    if (a0 == null || a0.type != 'xtream') {
      try {
        final x = await _xtreamFromM3u(a0, c);
        if (x != null) {
          final u = _unskew(x);
          if (u.isNotEmpty) return u;
        }
      } catch (_) {}
    }
    // Rehber veritabanında hazırsa önce oradan (ağsız, anında).
    try {
      final l = await _fromDbFirst(c);
      if (l.isNotEmpty) return l;
    } catch (_) {}
    final a = app.active;
    if (a != null && a.type == 'xtream') {
      final id = RegExp(r'/(\d+)(?:\.\w+)?(?:\?.*)?$').firstMatch(c.url)?.group(1);
      if (id != null) {
        // Kısa EPG hata verirse (boş/HTML yanıt, zaman aşımı) XMLTV yedeğine geç.
        try {
          final l = _unskew(await _xtream(a, id));
          if (l.isNotEmpty) return l;
        } catch (_) {}
        // Panelin kendi kanal kimliği (epg_channel_id) ile XMLTV'den ara.
        try {
          final l = await _xtreamViaXmltvId(a, id, '');
          if (l.isNotEmpty) return l;
        } catch (_) {}
      }
    }
    if (c.url.startsWith('http://127.0.0.1:${StalkerProxy.port}/')) {
      final l = await _stalker(c);
      if (l.isNotEmpty) return l;
    }
    // Elle girilmiş XMLTV adresi varsa önce o.
    final manual = manualUrl;
    if (manual.isNotEmpty) {
      final l = await _fromXmltv(c, manual);
      if (l.isNotEmpty) return l;
    }
    // M3U'da bile adres Xtream tarzıysa (host/user/pass/id) doğrudan sor.
    final x0 = await _xtreamFromUrl(c);
    final x = x0 == null ? null : _unskew(x0);
    if (x != null && x.isNotEmpty) return x; // boşsa XMLTV yedeğine geç
    // Aksi hâlde listeden XMLTV adresini kendisi bulur (elle girmek gerekmez).
    final xu = _autoXmltvUrl(c);
    if (xu != null && xu != manual) return _fromXmltv(c, xu);
    return [];
  }

  // M3U hesabı: kanal adresi ya da liste adresi (get.php?username=&password=) Xtream tarzıysa
  // panelin player_api'sinden kısa EPG ister. Xtream değilse null.
  static Future<List<Programme>?> _xtreamFromM3u(Account? a, Channel c) async {
    final r = await _xtreamFromUrl(c);
    if (r != null) return r;
    if (a == null) return null;
    final u = Uri.tryParse(a.url);
    final id = RegExp(r'/(\d+)(?:\.\w+)?(?:\?.*)?$').firstMatch(c.url)?.group(1);
    if (u == null || id == null || !u.path.contains('get.php')) return null;
    final user = u.queryParameters['username'];
    final pass = u.queryParameters['password'];
    if (user == null || pass == null || u.host.isEmpty) return null;
    final base = '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';
    if (_badHosts.contains(base)) return null;
    try {
      final r2 = await _xtreamRaw(base, user, pass, id, strict: true);
      _hostFails.remove(base);
      return r2;
    } catch (err) {
      if (err is _NotXtream || err is FormatException) _hostFail(base);
      return null;
    }
  }

  static final RegExp _xtUrl = RegExp(
      r'^(https?://[^/]+)/(?:live/|movie/|series/)?([^/]+)/([^/]+)/(\d+)(?:\.\w+)?(?:\?.*)?$');
  static final Set<String> _badHosts = {};
  // Tek bozuk yanıt (ör. yoğunlukta HTML sayfası) kısa EPG'yi tamamen kapatmasın.
  static final Map<String, int> _hostFails = {};
  static void _hostFail(String h) {
    final n = (_hostFails[h] ?? 0) + 1;
    _hostFails[h] = n;
    if (n >= 8) _badHosts.add(h);
  }

  // null = bu adres Xtream tarzı değil / sunucu Xtream API'si vermiyor.
  static Future<List<Programme>?> _xtreamFromUrl(Channel c) async {
    final m = _xtUrl.firstMatch(c.url);
    if (m == null) return null;
    final host = m.group(1)!;
    if (_badHosts.contains(host)) return null;
    try {
      final r = await _xtreamRaw(host, Uri.decodeComponent(m.group(2)!),
          Uri.decodeComponent(m.group(3)!), m.group(4)!,
          strict: true);
      _hostFails.remove(host);
      return r;
    } catch (err) {
      // Zaman aşımı / ağ hatası geçici: ana makineyi kalıcı kara listeye alma.
      if (err is _NotXtream || err is FormatException) _hostFail(host);
      return null;
    }
  }

  // XMLTV adresini sırayla dener: M3U başlığındaki url-tvg, get.php'den
  // türetilen xmltv.php, kanal adresinden çıkarılan Xtream bilgileri.
  static String? _autoXmltvUrl(Channel c) {
    final a = app.active;
    if (a != null) {
      final h = app.s('epgh_${a.id}').trim();
      if (h.isNotEmpty) return h;
      // Xtream hesabı: kısa EPG boş dönse bile panelin xmltv.php'si çoğunlukla dolu.
      if (a.type == 'xtream' && a.user.trim().isNotEmpty) {
        return '${a.baseUrl}/xmltv.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
      }
      final u = Uri.tryParse(a.url);
      if (u != null && u.path.contains('get.php')) {
        final user = u.queryParameters['username'];
        final pass = u.queryParameters['password'];
        if (user != null && pass != null && u.host.isNotEmpty) {
          return '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}/xmltv.php?username=${Uri.encodeComponent(user)}&password=${Uri.encodeComponent(pass)}';
        }
      }
    }
    final m = _xtUrl.firstMatch(c.url);
    if (m != null) {
      return '${m.group(1)}/xmltv.php?username=${m.group(2)}&password=${m.group(3)}';
    }
    return null;
  }

  static String _b64(String s) {
    try {
      return utf8.decode(base64.decode(base64.normalize(s)));
    } catch (_) {
      return s;
    }
  }

  static Future<List<Programme>> _xtream(Account a, String id) =>
      _xtreamRaw(a.baseUrl, a.user.trim(), a.pass.trim(), id);

  static Future<List<Programme>> _xtreamRaw(
      String base, String user, String pass, String id,
      {bool strict = false}) async {
    final url =
        '$base/player_api.php?username=${Uri.encodeComponent(user)}&password=${Uri.encodeComponent(pass)}&action=get_short_epg&stream_id=$id&limit=12';
    // Bazı paneller beğenmediği oynatıcı kimliğine boş cevap döner (ör. HTTP 222):
    // bu durumda sıradaki kimlik denenir.
    final http.Response res;
    try {
      res = await withPanelUa(url, (ua) async {
        final r = await http.get(Uri.parse(url), headers: {
          'User-Agent': ua
        }).timeout(const Duration(seconds: 15));
        if (r.bodyBytes.isEmpty) {
          throw http.ClientException('boş cevap ${r.statusCode}');
        }
        return r;
      });
    } on http.ClientException catch (e) {
      // Hiçbir kimlik cevap alamadıysa bu sunucu tekrar tekrar yorulmaz.
      if (e.message.startsWith('boş cevap')) _badHosts.add(base);
      rethrow;
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes, allowMalformed: true));
    final list = j is Map ? j['epg_listings'] : null;
    if (list is! List) {
      if (strict) throw _NotXtream();
      return [];
    }
    final out = <Programme>[];
    for (final e in list) {
      if (e is! Map) continue;
      final s = int.tryParse('${e['start_timestamp']}');
      final t = int.tryParse('${e['stop_timestamp']}');
      if (s == null || t == null) continue;
      out.add(Programme(
        _b64('${e['title']}'),
        DateTime.fromMillisecondsSinceEpoch(s * 1000),
        DateTime.fromMillisecondsSinceEpoch(t * 1000),
        _b64('${e['description'] ?? ''}'),
      ));
    }
    return out;
  }

  // Xtream: stream_id -> epg_channel_id eşlemesi (get_live_streams'ten, bir kez).
  static Map<String, String>? _xtIds;
  static String? _xtIdsFor;
  static Future<void>? _xtIdsLoading;

  static Future<void> _loadXtIds(Account a) async {
    final key = '${a.id}|${a.baseUrl}|${a.user}';
    if (_xtIds != null && _xtIdsFor == key) return;
    final bytes = await XtreamApi(a).raw('get_live_streams');
    _xtIds = await compute(parseXtEpgIds, bytes);
    _xtIdsFor = key;
  }

  static Future<List<Programme>> _xtreamViaXmltvId(
      Account a, String id, String hint) async {
    var epgId = hint.trim();
    if (epgId.isEmpty || epgId == 'null') {
      // Liste kaydında epg kimliği yoksa panelden bir kez (get_live_streams) öğren.
      _xtIdsLoading ??= _loadXtIds(a).whenComplete(() => _xtIdsLoading = null);
      await _xtIdsLoading;
      epgId = _xtIds?[id] ?? '';
    }
    if (epgId.isEmpty) return [];
    final url =
        '${a.baseUrl}/xmltv.php?username=${Uri.encodeComponent(a.user.trim())}&password=${Uri.encodeComponent(a.pass.trim())}';
    await _ensureXmltv(url, wait: false);
    return _xmlAuto(await _progsByCid(url, epgId));
  }

  // ---- Stalker toplu rehber: liste yüklenirken portalın get_epg_info yanıtı SQLite'a yazılır.
  static String _stSrc() {
    final a = app.active;
    return a == null ? '' : _hash('stalker:${a.portal}');
  }

  /// Portal toplu rehber (get_epg_info) destekliyorsa tek istekle tüm kanalların programlarını
  /// alıp epg_prog tablosuna yazar. Desteklemiyorsa sessizce çıkar; kanal bazlı EPG sürer.
  static Future<void> prepareStalker({int maxAgeHours = 6}) async {
    try {
      final a = app.active;
      final db = AppDb.db;
      final cl = StalkerProxy.client;
      if (a == null ||
          a.type != 'stalker' ||
          db == null ||
          cl == null ||
          !_isActiveStalker(cl) ||
          cl._api == null) {
        return;
      }
      final src = _stSrc();
      final now = DateTime.now().millisecondsSinceEpoch;
      final old = db.select('SELECT ts, gen FROM epg_src WHERE src = ?', [src]);
      if (old.isNotEmpty && now - (old.first['ts'] as num).toInt() <
              maxAgeHours * 3600 * 1000) {
        return; // yeterince yeni kayıt var
      }
      status = 'stalker rehberi indiriliyor…';
      final js = await cl._call(cl._api!,
          {'type': 'itv', 'action': 'get_epg_info', 'period': '24'});
      final data = js is Map ? js['data'] : null;
      if (data is! Map || data.isEmpty) {
        status = 'stalker: portal toplu rehber vermedi (kanal bazlı çalışır)';
        return;
      }
      final gen = now;
      var n = 0;
      db.execute('BEGIN');
      try {
        final ins = db.prepare('INSERT OR IGNORE INTO epg_prog'
            '(gen, cid, st, en, title, descr, lang) VALUES(?,?,?,?,?,?,?)');
        data.forEach((k, v) {
          if (v is! List) return;
          for (final e in v) {
            if (e is! Map) continue;
            final s = int.tryParse('${e['start_timestamp'] ?? e['start']}');
            final t = int.tryParse('${e['stop_timestamp'] ?? e['end']}');
            if (s == null || t == null) continue;
            final d = '${e['descr'] ?? e['description'] ?? ''}';
            ins.execute([
              gen,
              '$k',
              s * 1000,
              t * 1000,
              '${e['name'] ?? ''}',
              d.length > 400 ? d.substring(0, 400) : d,
              ''
            ]);
            n++;
          }
        });
        ins.dispose();
        db.execute('INSERT OR REPLACE INTO epg_src(src, gen, ts, lang, n) VALUES(?,?,?,?,?)',
            [src, gen, now, '', n]);
        db.execute('COMMIT');
      } catch (_) {
        try {
          db.execute('ROLLBACK');
        } catch (_) {}
        rethrow;
      }
      if (old.isNotEmpty) {
        db.execute('DELETE FROM epg_prog WHERE gen = ?', [old.first['gen']]);
      }
      status = 'stalker rehberi hazır: $n program';
    } catch (e) {
      status = 'stalker rehberi alınamadı: $e';
    }
  }

  static List<Programme> _stalkerFromDb(String chId) {
    final db = AppDb.db;
    if (db == null) return [];
    try {
      final g = db.select('SELECT gen FROM epg_src WHERE src = ?', [_stSrc()]);
      if (g.isEmpty) return [];
      final rs = db.select(
          'SELECT title, st, en, descr FROM epg_prog WHERE gen = ? AND cid = ? '
          'AND en > ? ORDER BY st LIMIT 60',
          [
            g.first['gen'],
            chId,
            DateTime.now().millisecondsSinceEpoch - 3600 * 1000
          ]);
      return [
        for (final r in rs)
          Programme(
              r['title'] as String,
              DateTime.fromMillisecondsSinceEpoch((r['st'] as num).toInt()),
              DateTime.fromMillisecondsSinceEpoch((r['en'] as num).toInt()),
              r['descr'] as String)
      ];
    } catch (_) {
      return [];
    }
  }

  static Future<List<Programme>> _stalker(Channel c) async {
    final cl = StalkerProxy.client;
    if (cl == null || !_isActiveStalker(cl) || cl._api == null) return [];
    final cmd = Uri.decodeQueryComponent(c.url.split('?c=').last);
    final ids = RegExp(r'\d+').allMatches(cmd).toList();
    if (ids.isEmpty) return [];
    // Toplu rehber veritabanında hazırsa ağsız, anında oradan.
    final fromDb = _stalkerFromDb(ids.last.group(0)!);
    if (fromDb.isNotEmpty) return _unskew(fromDb);
    final js = await cl._call(cl._api!, {
      'type': 'itv',
      'action': 'get_short_epg',
      'ch_id': ids.last.group(0)!,
      'size': '10',
    });
    final list =
        js is List ? js : (js is Map && js['data'] is List ? js['data'] : null);
    if (list is! List) return [];
    final out = <Programme>[];
    for (final e in list) {
      if (e is! Map) continue;
      final s = int.tryParse('${e['start_timestamp'] ?? e['start']}');
      final t = int.tryParse('${e['stop_timestamp'] ?? e['end']}');
      if (s == null || t == null) continue;
      out.add(Programme(
        '${e['name'] ?? ''}',
        DateTime.fromMillisecondsSinceEpoch(s * 1000),
        DateTime.fromMillisecondsSinceEpoch(t * 1000),
        '${e['descr'] ?? e['description'] ?? ''}',
      ));
    }
    return _unskew(out);
  }

  static bool _bgBusy = false;
  // Oynatıcı açıkken büyük XMLTV indirme/içe aktarma yapılmaz (kasmayı önler).
  static bool _playerActive = false;
  static bool get playerActive => _playerActive;
  static set playerActive(bool v) {
    _playerActive = v;
    // Ana thread'i bloklamasın: işaret dosyası eşzamansız yazılır/silinir.
    try {
      final f = File('${AppDb.path}.pause');
      if (v) {
        // '2' = performans modu: içe aktarma oynatıcı açıkken tamamen bekler.
        f.writeAsString(app.b('perf_off') ? '1' : '2').then((_) {}, onError: (_) {});
      } else {
        f.delete().then((_) {}, onError: (_) {});
      }
    } catch (_) {}
  }

  // Rehber ekranındaki küçük oynatıcı açıkken içe aktarma yavaşlar (durmaz).
  static set previewActive(bool v) {
    try {
      final f = File('${AppDb.path}.slow');
      if (v) {
        f.writeAsStringSync('1');
      } else if (f.existsSync()) {
        f.deleteSync();
      }
    } catch (_) {}
  }

  // Önceki aktarım bitmeden uygulama kapandıysa (işaret kalır) hemen yeniden
  // denenmez; aksi halde her açılışta aynı ağır iş tekrar kapanmaya yol açar.
  static File get _runMark => File('${AppDb.path}.running');
  static bool _interrupted(Duration wait) {
    if (_importing) return false;
    try {
      return _runMark.existsSync() &&
          DateTime.now().difference(_runMark.lastModifiedSync()) < wait;
    } catch (_) {
      return false;
    }
  }

  static Timer? _ticker; // uygulama açık kaldıkça bayatlığı denetler
  static bool _scheduled = false;
  // Açılışla yarışmasın: arka plan yenilemesi uygulama oturduktan sonra başlar.
  static void _refreshLater(String url) {
    if (_scheduled) return;
    _scheduled = true;
    final tag = _tag;
    Future.delayed(const Duration(minutes: 5), () {
      _scheduled = false;
      if (tag == _tag) _refreshXmltv(url);
    });
  }

  // Eldeki (bayat) veriyle hemen cevap verip yenisini arkada indirir.
  static void _refreshXmltv(String url) {
    if (_bgBusy || _interrupted(const Duration(hours: 2))) {
      return;
    }
    _bgBusy = true;
    _downloadXmltv(url).catchError((_) {}).whenComplete(() => _bgBusy = false);
  }

  // Veritabanındaki kaynağı belleğe "bağlar" (yalnızca küçük bir SELECT). Veri yoksa false.
  static bool _attach(String url) {
    final db = AppDb.db;
    if (db == null) return false;
    try {
      final rs = db.select(
          'SELECT gen, ts, lang FROM epg_src WHERE src = ?', [_srcOf(url)]);
      if (rs.isEmpty) return false;
      if (rs.first['lang'] != (isEn ? 'en' : 'tr')) return false;
      _gen = (rs.first['gen'] as num).toInt();
      _xmltvAt =
          DateTime.fromMillisecondsSinceEpoch((rs.first['ts'] as num).toInt());
      _xmltvUrl = url;
      return true;
    } catch (_) {
      return false;
    }
  }

  // Uygulama açıkken kendiliğinden yenileme eşiği: arka plan güncellemesi açıksa rehberi o
  // taze tuttuğu için 12 saat (açılışta ağır indirme olmasın), kapalıysa 6 saat.
  static int get _autoStaleHours => app.b('epg_bg') ? 12 : 6;

  static Future<void> _loadXmltv(String url) async {
    // Eski kopya varsa hemen o kullanılır; eşiği geçtiyse yenisi arkada hazırlanır.
    if (_attach(url)) {
      status = 'hazır (kayıtlı rehber)';
      if (DateTime.now().difference(_xmltvAt!).inHours >= _autoStaleHours) {
        _refreshLater(url);
      }
      _ticker ??= Timer.periodic(const Duration(minutes: 15), (_) {
        _check();
        final u = _xmltvUrl, at = _xmltvAt;
        if (u != null &&
            at != null &&
            DateTime.now().difference(at).inHours >= _autoStaleHours) {
          _refreshXmltv(u);
        }
      });
      return;
    }
    // Elle adres verilmediyse ve hazır rehber yetiyorsa ikinci bir kopya indirilmez.
    if (url != manualUrl && _coveredByShared() != false) {
      status = 'başka listenin rehberi kullanılıyor';
      return;
    }
    if (_interrupted(const Duration(minutes: 30))) {
      status = 'yarım kalan indirme var, 30 dk içinde yeniden denenmez';
      return;
    }
    await _downloadXmltv(url);
  }

  // Dosyaya akıtarak indirir (RAM'e almaz), sonra ayrı isolate'ta veritabanına işler.
  static final Map<String, Future<void>> _dlRuns = {};
  static Future<void> _dlChain = Future<void>.value();
  static Future<void> _downloadXmltv(String url) {
    // Aynı liste+adres tek indirme paylaşır. Farklı listeler sırayla işlenir
    // (iki içe aktarma aynı anda çalışırsa birbirinin kayıtlarını siler).
    final src = _srcOf(url);
    final r = _dlRuns[src];
    if (r != null) return r;
    final tag = _tag;
    final accId = app.active?.id;
    final f = _dlChain
        .then((_) => _downloadXmltv0(url, src, tag, accId))
        .whenComplete(() {
      _dlRuns.remove(src);
    });
    _dlChain = f.catchError((_) {});
    return _dlRuns[src] = f;
  }

  static Future<void> _downloadXmltv0(
      String url, String src, String tag, String? accId) async {
    if (!AppDb.ok) return;
    final dir = await getApplicationSupportDirectory();
    final gen = DateTime.now().millisecondsSinceEpoch;
    final tmp = File('${dir.path}/epg_dl_$gen.tmp');
    final client = http.Client();
    _importing = true;
    try {
      _runMark.writeAsStringSync('1');
    } catch (_) {}
    try {
      status = 'sunucuya bağlanılıyor…';
      // Liste indirmede olduğu gibi: panel bu oynatıcı kimliğini reddederse
      // sıradaki denenir (tek kimlikle bazı panellerde rehber hiç inmiyordu).
      final http.StreamedResponse res;
      try {
        res = await withPanelUa(url, (ua) async {
          final r = await client
              .send(http.Request('GET', Uri.parse(url))
                ..headers['User-Agent'] = ua)
              .timeout(const Duration(seconds: 240)); // bazı paneller dosyayı istek anında üretir
          if (const [401, 403, 406, 451, 456, 458].contains(r.statusCode)) {
            r.stream.drain<void>().ignore();
            throw http.ClientException('sunucu ${r.statusCode}');
          }
          return r;
        });
      } catch (e) {
        status = 'hata: $e';
        rethrow;
      }
      if (res.statusCode != 200) {
        status = 'hata: sunucu ${res.statusCode}';
        return;
      }
      final sink = tmp.openWrite();
      var total = 0;
      status = 'indiriliyor…';
      final swDl = Stopwatch()..start();
      try {
        // addStream: diske yazma yavaşsa ağ okuması beklenir (RAM'de birikme olmaz).
        await sink.addStream(
            res.stream.timeout(const Duration(seconds: 120)).map((chunk) {
          total += chunk.length;
          if (total > 250 * 1024 * 1024) throw Exception('EPG çok büyük');
          return chunk;
        }).asyncMap((chunk) async {
          // Yayın izlenirken indirme ~500 KB/sn ile sınırlanır.
          if (playerActive) {
            // Performans modunda ~128 KB/sn, değilse ~500 KB/sn.
            final div = app.b('perf_off') ? 512 : 128;
            await Future.delayed(Duration(milliseconds: chunk.length ~/ div));
          }
          return chunk;
        }));
      } finally {
        await sink.close();
      }
      final dlSec = swDl.elapsed.inSeconds;
      status = 'işleniyor… (${(total / 1048576).toStringAsFixed(1)} MB, indirme $dlSec sn)';
      final swImp = Stopwatch()..start();
      final r = await compute(epgImportFile, <Object>[
        AppDb.path,
        src,
        gen,
        isEn ? 'en' : 'tr',
        tmp.path,
        if (headless) 'fast'
      ]);
      // Arka plan görevi aynı adresi kullanabilsin.
      if (accId != null) await app.setS('epg_last2_$accId', url);
      await app.setS('epgsrc_$src', url); // başka listeler de tazeleyebilsin
      // Bu arada başka listeye geçildiyse onun durumuna dokunma.
      if (tag == _tag) {
        _xmltvUrl = url;
        _xmltvAt = DateTime.now();
        _gen = gen;
      }
      // Eski rehberden gelen önbellekleri at: ekran yeni programları göstersin.
      _cache.clear();
      _cacheAt.clear();
      AppDb.exec('DELETE FROM epg_short');
      ready.value++;
      status =
          'hazır: ${r[0]} program • indirme $dlSec sn (${(total / 1048576).toStringAsFixed(1)} MB) • işleme ${swImp.elapsed.inSeconds} sn'
          '\nayrıştırma ${r[2] ~/ 1000} sn • yazma ${r[3] ~/ 1000} sn • bekleme ${r[4] ~/ 1000} sn • diğer ${(r[1] - r[2] - r[3] - r[4]) ~/ 1000} sn';
    } catch (e) {
      status = 'hata: $e';
      AppDb.lastError = 'EPG: $e';
      rethrow;
    } finally {
      _importing = false;
      try {
        if (_runMark.existsSync()) _runMark.deleteSync();
      } catch (_) {}
      client.close();
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
    }
  }

  /// Liste ilk kez yüklenirken (yükleme ekranı açıkken) rehberi paralel indirip işler.
  /// Adres hesaptan çıkarılabiliyorsa liste okunurken başlar; çıkarılamıyorsa hiçbir şey
  /// yapmaz. Hata verirse sessizce geçer (yükleme asla EPG yüzünden takılmaz).
  static Future<void> prepareDuringLoad() async {
    try {
      _check();
      if (!AppDb.ok) return;
      final manual = manualUrl;
      var url = manual.isNotEmpty
          ? manual
          : _autoXmltvUrl(Channel('', '', null, '', Kind.live));
      // Liste adresinden çıkmıyorsa (düz M3U linki), liste okununca kanal
      // adreslerinden çıkarılır (warmUp ile aynı yöntem).
      if (url == null && app.active?.type != 'stalker') {
        for (final c in app.channels.take(60)) {
          url = _autoXmltvUrl(c);
          if (url != null) break;
        }
      }
      if (url == null) return;
      status = 'liste yüklenirken indiriliyor…';
      await _ensureXmltv(url);
    } catch (_) {}
  }

  /// Liste ilk açılışta hemen sonra rehberi hazırlar (veritabanından bağlar ya da indirir).
  static Future<void> warmUp() async {
    startAuto();
    // Liste indirilirken / veritabanına yazılırken ağır EPG işini bekletir (takılmayı önler).
    if ((app.loading || app.softLoading) && _warmTries++ < 120) {
      status = 'liste hazırlanıyor, EPG bekliyor…';
      Future.delayed(const Duration(seconds: 2), warmUp); // liste biter bitmez başla
      return;
    }
    _warmTries = 0;
    _check();
    final tag = _tag;
    try {
      final manual = manualUrl;
      String? url = manual.isNotEmpty ? manual : null;
      if (url == null) {
        var n = 0;
        for (final c in app.channels) {
          final u = _autoXmltvUrl(c);
          if (u != null) {
            url = u;
            break;
          }
          if (++n > 60) break;
        }
      }
      if (url == null) return;
      // Veritabanında hazır kopya yoksa indirme/işleme listenin ilk açılışıyla yarışmasın:
      // biraz bekle (kullanıcı bu sırada rehbere girerse istek zaten kendisi başlatır).
      if (_xmltvUrl != url && !_attach(url)) {
        status = 'başlıyor…';
        // Ağır indirme/içe aktarma, açılışta gezinmeyi yavaşlatmasın: biraz sonra başlar.
        await Future.delayed(const Duration(seconds: 10));
        if (playerActive) {
          status = 'oynatıcı açık, sonra denenecek';
          return;
        }
      }
      if (tag != _tag) return; // beklerken liste değişti
      await _ensureXmltv(url);
    } catch (_) {}
  }

  // wait=false: kanal satırları indirmeyi BEKLEMEZ (dakikalarca slot tutmasın); veri varsa
  // anında okunur, yoksa boş döner ve içe aktarma bitince ready bildirimiyle yenilenir.
  static Future<void> _ensureXmltv(String url, {bool wait = true}) async {
    final stale = _xmltvUrl != url ||
        _xmltvAt == null ||
        DateTime.now().difference(_xmltvAt!).inHours >= 6;
    if (stale) {
      _loading ??= _loadXmltv(url)
          .catchError((_) {})
          .whenComplete(() => _loading = null);
      if (wait) await _loading;
    }
  }

  static List<Programme> _rows(Iterable<List<Object?>> rows) => [
        for (final r in rows)
          Programme(
            r[0] as String,
            DateTime.fromMillisecondsSinceEpoch((r[1] as num).toInt()),
            DateTime.fromMillisecondsSinceEpoch((r[2] as num).toInt()),
            r[3] as String,
          )
      ];

  static int get _from =>
      DateTime.now().millisecondsSinceEpoch - 3 * 3600 * 1000;

  // Rehber sorguları arka plan isolate'ında çalışır (_EpgReader): arayüz beklemez.
  static Future<List<Programme>> _progsByCid(String url, String cid) async {
    if (AppDb.db == null || _xmltvUrl != url || _gen == 0) return [];
    return _rows(await _EpgReader.run(['cid', _gen, _from, cid]));
  }

  // Kanal için programları veritabanından bulur: önce tvg-id, sonra ülke+ad eşleşmesi.
  static Future<List<Programme>> _queryProgs(Channel c, String url) async {
    if (AppDb.db == null || _xmltvUrl != url || _gen == 0) return [];
    final n = normName(c.name);
    if (n.isEmpty) return [];
    return _rows(await _EpgReader.run(
        ['name', _gen, _from, n, epgCcOfChannel(c), isEn ? 'en' : 'tr']));
  }

  static Future<List<Programme>> _fromXmltv(Channel c, String url) async {
    await _ensureXmltv(url, wait: false);
    final raw = await _queryProgs(c, url);
    _calibrate(c, raw);
    return _xmlAuto(raw);
  }
}

Future<void> epgSourceDialog(BuildContext context) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final before = EpgService.manualUrl;
  final ctrl = TextEditingController(text: before);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => _SetDialog(
      title: const Text('EPG kaynağı (XMLTV)'),
      content: TextField(
        controller: ctrl,
        keyboardType: TextInputType.url,
        decoration: const InputDecoration(
          hintText: 'http://.../epg.xml veya .xml.gz',
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç')),
        FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaydet')),
      ],
    ),
  );
  if (ok == true) {
    await EpgService.setManualUrl(ctrl.text);
    EpgService.reset();
    // Kaydedince rehber kendiliğinden indirilir; ayrıca "EPG'yi yenile" gerekmez.
    if (EpgService.manualUrl.isNotEmpty || before.isNotEmpty) {
      messenger?.showSnackBar(const SnackBar(
          content: Text('EPG yenileniyor, birkaç dakika sürebilir…')));
      final r = await EpgService.refreshNow();
      messenger?.showSnackBar(SnackBar(content: Text(r)));
    }
  }
}

Future<void> showEpgSheet(BuildContext context, Channel c) {
  // Oynatıcı menüleriyle aynı cam yüzey; ekranı kaplamasın diye küçük pencere.
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final sz = MediaQuery.of(ctx).size;
      return Dialog(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        elevation: 0,
        alignment: Alignment.centerRight,
        insetPadding: const EdgeInsets.fromLTRB(40, 24, 12, 24),
        child: _GlassSurface(
          radius: 24 * _glassUnit(ctx),
          child: SizedBox(
            width: math.min(sz.width * 0.55, 680),
            height: sz.height * 0.58,
            child: _EpgSheet(channel: c),
          ),
        ),
      );
    },
  );
}

class _EpgSheet extends StatefulWidget {
  final Channel channel;
  const _EpgSheet({required this.channel});
  @override
  State<_EpgSheet> createState() => _EpgSheetState();
}

class _EpgSheetState extends State<_EpgSheet> {
  late Future<List<Programme>> _f = EpgService.forChannel(widget.channel);
  ScrollController? _ctrl;

  @override
  void dispose() {
    _ctrl?.dispose();
    super.dispose();
  }

  String _t(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  void _reload() {
    EpgService.reset();
    setState(() => _f = EpgService.forChannel(widget.channel));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Yayın akışı • ${widget.channel.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: tr('Yenile'),
                onPressed: _reload,
              ),
              IconButton(
                icon: const Icon(Icons.link),
                tooltip: tr('EPG kaynağı'),
                onPressed: () async {
                  await epgSourceDialog(context);
                  _reload();
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: FutureBuilder<List<Programme>>(
            future: _f,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final l = s.data ?? [];
              if (l.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Bu kanal için yayın akışı bulunamadı.\nXtream ve Stalker hesaplarında otomatik gelir. M3U için sağ üstteki bağlantı simgesinden XMLTV (EPG) adresi ekleyebilirsin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white60, height: 1.4),
                    ),
                  ),
                );
              }
              final now = DateTime.now();
              // Kumanda ile gezilebilsin: her satır odaklanabilir, liste şimdiki programdan açılır.
              var curIdx = l.indexWhere(
                  (p) => !p.start.isAfter(now) && p.stop.isAfter(now));
              if (curIdx < 0) curIdx = 0;
              _ctrl ??= ScrollController(
                  initialScrollOffset: (curIdx > 0 ? curIdx - 1 : 0) * 66.0);
              return ScrollConfiguration(
                behavior:
                    ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: ListView.builder(
                controller: _ctrl,
                itemCount: l.length,
                itemBuilder: (context, i) {
                  final p = l[i];
                  final cur = !p.start.isAfter(now) && p.stop.isAfter(now);
                  final total = p.stop.difference(p.start).inSeconds;
                  final done = now.difference(p.start).inSeconds;
                  return ListTile(
                    autofocus: i == curIdx,
                    onTap: () {},
                    focusColor: const Color(0x66FFC107),
                    selected: cur,
                    selectedColor: Colors.white,
                    selectedTileColor: const Color(0x22FFFFFF),
                    leading: Text('${_t(p.start)}\n${_t(p.stop)}',
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white70)),
                    title: Text(p.title),
                    subtitle: cur && total > 0
                        ? Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: LinearProgressIndicator(
                              value: (done / total).clamp(0.0, 1.0).toDouble(),
                              color: Colors.white,
                              backgroundColor: Colors.white24,
                            ),
                          )
                        : null,
                    trailing: cur
                        ? const Text('ŞİMDİ',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold))
                        : null,
                  );
                },
              ));
            },
          ),
        ),
      ],
    );
  }
}

// ---- Rehber okuma isolate'ı: kendi SQLite bağlantısıyla sorgular -------------------
class _EpgReader {
  static Future<SendPort>? _port;

  static Future<List<List<Object?>>> run(List<Object?> q) async {
    final reply = ReceivePort();
    try {
      final port = await (_port ??= _spawn());
      port.send(<Object?>[reply.sendPort, q]);
      final r = await reply.first.timeout(const Duration(seconds: 10));
      return (r as List).cast<List<Object?>>();
    } catch (_) {
      return const [];
    } finally {
      reply.close();
    }
  }

  static Future<SendPort> _spawn() async {
    final boot = ReceivePort();
    try {
      await Isolate.spawn(_epgReaderMain, <Object>[boot.sendPort, AppDb.path]);
      return await boot.first.timeout(const Duration(seconds: 10)) as SendPort;
    } catch (_) {
      _port = null; // sonraki istekte yeniden dene
      rethrow;
    } finally {
      boot.close();
    }
  }
}

void _epgReaderMain(List<Object> args) {
  final inbox = ReceivePort();
  sq.Database? db;
  inbox.listen((m) {
    final msg = m as List;
    var out = const <List<Object?>>[];
    try {
      if (db == null) {
        db = AppDb.openAt(args[1] as String);
        db!.execute('PRAGMA busy_timeout = 2000');
      }
      out = _epgRead(db!, msg[1] as List);
    } catch (_) {}
    (msg[0] as SendPort).send(out);
  });
  (args[0] as SendPort).send(inbox.sendPort);
}

List<List<Object?>> _epgRead(sq.Database db, List q) {
  final gen = q[1] as int;
  final from = q[2] as int;
  if (q[0] == 'cover') {
    // [kanal sayısı, şu an/sonrası programı olan, 3 saat sonrası programı olan]
    final rs = db.select(
        'SELECT COUNT(*), SUM(m > ?), SUM(m > ?) FROM '
        '(SELECT MAX(en) AS m FROM epg_prog WHERE gen = ? GROUP BY cid)',
        [from, q[3], gen]);
    return [for (final r in rs.rows) List<Object?>.of(r)];
  }
  if (q[0] == 'cid') {
    final rs = db.select(
        'SELECT title, st, en, descr FROM epg_prog '
        'WHERE gen = ? AND cid = ? AND en > ? ORDER BY st',
        [gen, q[3], from]);
    return [for (final r in rs.rows) List<Object?>.of(r)];
  }
  final n = q[3] as String;
  final cc = q[4] as String;
  final appLang = q[5] as String;
  List<String> cids(String sql, List<Object?> p) =>
      [for (final r in db.select(sql, p).rows) r[0] as String];
  const base = 'SELECT cid FROM epg_chan WHERE gen = ? AND ';
  var ids = cids('${base}ckey = ?', [gen, '$cc|$n']);
  if (ids.isEmpty && cc.isNotEmpty) {
    ids = cids('${base}ckey = ?', [gen, '|$n']); // XMLTV'de ülke eki yok
  }
  if (ids.isEmpty && cc.isEmpty) {
    // Ülke bilinmiyor: tek varyant varsa onu, çoksa uygulama dilindekini kullan.
    final rs = db.select(
        'SELECT cid, ckey FROM epg_chan WHERE gen = ? AND nname = ?',
        [gen, n]);
    final keys = {for (final r in rs.rows) r[1] as String};
    if (keys.length == 1) {
      ids = [for (final r in rs.rows) r[0] as String];
    } else if (keys.length > 1) {
      final want = '$appLang|$n';
      ids = [
        for (final r in rs.rows)
          if (r[1] == want) r[0] as String
      ];
    }
  }
  if (ids.isEmpty) return const [];
  // "ATV" ve "ATV HD" gibi birden çok kimlik aynı kanala eşleşirse veriler karışıp
  // çift / kaymış program üretiyordu: şu anı kapsayan, en dolu TEK kimlik seçilir.
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  if (ids.length > 1) {
    final ph0 = List.filled(ids.length, '?').join(',');
    final sc = db.select(
        'SELECT cid, SUM(CASE WHEN st <= ? AND en > ? THEN 1000 ELSE 0 END) + COUNT(*) AS sc '
        'FROM epg_prog WHERE gen = ? AND cid IN ($ph0) AND en > ? GROUP BY cid '
        'ORDER BY sc DESC',
        [nowMs, nowMs, gen, ...ids, from]);
    if (sc.rows.isNotEmpty) ids = [sc.rows.first[0] as String];
  }
  final ph = List.filled(ids.length, '?').join(',');
  final rs = db.select(
      'SELECT title, st, en, descr, lang FROM epg_prog '
      'WHERE gen = ? AND cid IN ($ph) AND en > ? ORDER BY st',
      [gen, ...ids, from]);
  final chLang = _epgCcLang[cc];
  final seen = <String>{};
  final out = <List<Object?>>[];
  for (final r in rs.rows) {
    final lang = (r[4] as String).toLowerCase();
    if (chLang != null && lang.isNotEmpty && !lang.startsWith(chLang)) {
      continue;
    }
    if (!seen.add('${r[1]}|${r[2]}')) continue;
    out.add(List<Object?>.of(r));
  }
  return out;
}
