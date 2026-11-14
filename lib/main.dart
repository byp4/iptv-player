import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpServer, HttpRequest, InternetAddress;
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
      title: 'IPTV Player',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        colorScheme: const ColorScheme.dark(primary: kAccent, secondary: kAccent),
      ),
      home: const ProfileGate(),
    );
  }
}
