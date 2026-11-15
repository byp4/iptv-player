import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpServer, HttpRequest, InternetAddress, gzip;
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'data.dart';
part 'widgets.dart';
part 'home.dart';
part 'channels.dart';
part 'accounts.dart';
part 'settings.dart';
part 'profiles.dart';
part 'stalker.dart';
part 'player.dart';
part 'epg.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  app.init();
  runApp(const IptvApp());
}

class IptvApp extends StatelessWidget {
  const IptvApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Akıncılar IPTV Player',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: const ColorScheme.dark(primary: kAccent, secondary: kAccent),
      ),
      home: const Root(),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  bool _splash = true;

  @override
  void initState() {
    super.initState();
    Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _splash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return _splash ? const _Splash() : const ProfileGate();
  }
}

class _Splash extends StatelessWidget {
  const _Splash();
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/gen/logo.png',
              width: 190,
              height: 190,
              errorBuilder: (_, __, ___) => const Icon(Icons.live_tv,
                  size: 96, color: Color(0xFFFFC107)),
            ),
            const SizedBox(height: 18),
            const Text(
              'Akıncılar IPTV Player',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFFFFD54F),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
