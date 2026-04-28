import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:math' as math;
import 'dart:async';
import 'package:battery_plus/battery_plus.dart';
import 'package:geolocator/geolocator.dart';
import 'package:weather/weather.dart';
import 'package:intl/intl.dart';
import 'package:flutter_tts/flutter_tts.dart';

void main() {
  runApp(const FridayApp());
}

class FridayApp extends StatelessWidget {
  const FridayApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'F.R.I.D.A.Y.',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        primarySwatch: Colors.cyan,
        useMaterial3: true,
        fontFamily: 'monospace',
      ),
      home: const FridayHome(),
    );
  }
}

class FridayHome extends StatefulWidget {
  const FridayHome({super.key});

  @override
  State<FridayHome> createState() => _FridayHomeState();
}

class _FridayHomeState extends State<FridayHome> with TickerProviderStateMixin {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _flutterTts = FlutterTts();

  bool _isListening = false;
  String _text = "VOICE INPUT STANDBY";
  String _response = "SYSTEM INITIALIZING...";
  bool _isLoading = false;

  final String _geminiApiKey = "AIzaSyDqFBkaaWVhyIK-CXV7K-3M3FsQxWxnl64";

  final Battery _battery = Battery();
  int _batteryLevel = 100;
  String _timeString = "";
  String _dateString = "";
  String _temperature = "--";
  String _locationName = "SEARCHING...";

  final String _weatherApiKey = "bd5e378503939ddaee76f12ad7a97608";
  late WeatherFactory _wf;

  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late AnimationController _scanController;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _wf = WeatherFactory(_weatherApiKey);
    _initAnimations();
    _initTts();
    _startLiveUpdates();
    _fetchInitialData().then((_) {
      _runStartupGreeting();
    });
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setSpeechRate(0.45);
      await _flutterTts.setPitch(1.15);
      await _flutterTts.setVolume(1.0);

      final voices = await _flutterTts.getVoices;
      debugPrint("TTS VOICES: $voices");

      if (voices is List) {
        Map<String, String>? selectedVoice;

        for (final voice in voices) {
          if (voice is Map) {
            final name = (voice["name"] ?? "").toString().toLowerCase();
            final locale = (voice["locale"] ?? "").toString().toLowerCase();

            if ((locale.contains("en-us") || locale.contains("en-gb")) &&
                (name.contains("female") ||
                    name.contains("samantha") ||
                    name.contains("karen") ||
                    name.contains("zira") ||
                    name.contains("aria"))) {
              selectedVoice = voice.map((key, value) => MapEntry(key.toString(), value.toString()));
              break;
            }
          }
        }

        if (selectedVoice != null) {
          await _flutterTts.setVoice(selectedVoice);
          debugPrint("Selected TTS voice: $selectedVoice");
        }
      }
    } catch (e) {
      debugPrint("TTS init error: $e");
    }
  }

  void _initAnimations() {
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..repeat();

    _scanController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();
  }

  void _startLiveUpdates() {
    _timer = Timer.periodic(const Duration(seconds: 1), (Timer t) => _updateHUD());
  }

  void _updateHUD() async {
    final now = DateTime.now();
    final level = await _battery.batteryLevel;

    if (mounted) {
      setState(() {
        _timeString = DateFormat('hh:mm:ss a').format(now);
        _dateString = DateFormat('EEE, MMM d, yyyy').format(now).toUpperCase();
        _batteryLevel = level;
      });
    }
  }

  Future<void> _fetchInitialData() async {
    try {
      final now = DateTime.now();
      final level = await _battery.batteryLevel;

      setState(() {
        _timeString = DateFormat('hh:mm:ss a').format(now);
        _dateString = DateFormat('EEE, MMM d, yyyy').format(now).toUpperCase();
        _batteryLevel = level;
      });

      Position position = await _getGeoLocation();

      if (_weatherApiKey.isNotEmpty) {
        Weather w = await _wf.currentWeatherByLocation(
          position.latitude,
          position.longitude,
        );

        setState(() {
          _temperature = w.temperature?.celsius?.toStringAsFixed(0) ?? "--";
          _locationName = w.areaName?.toUpperCase() ?? "UNKNOWN SECTOR";
        });
      }
    } catch (e) {
      debugPrint("Data fetch error: $e");
    }
  }

  Future<void> _speak(String text) async {
    if (text.trim().isEmpty) return;

    try {
      await _flutterTts.stop();
      await _flutterTts.speak(text);
    } catch (e) {
      debugPrint("TTS Error: $e");
    }
  }

  Future<void> _runStartupGreeting() async {
    await Future.delayed(const Duration(milliseconds: 500));

    final now = DateTime.now();
    String greeting = "";
    int hour = now.hour;

    if (hour >= 5 && hour < 12) {
      greeting = "Good Morning, Boss.";
    } else if (hour >= 12 && hour < 17) {
      greeting = "Good Afternoon, Boss.";
    } else if (hour >= 17 && hour < 21) {
      greeting = "Good Evening, Boss.";
    } else {
      greeting = "Good Night, Boss.";
    }

    String fullDate = DateFormat('EEEE, MMMM d, yyyy').format(now);
    String fullTime = DateFormat('hh:mm a').format(now);
    String tempInfo = _temperature == "--"
        ? "Temperature data is currently unavailable."
        : "The temperature is $_temperature degrees Celsius.";
    String batteryInfo = "Battery is at $_batteryLevel percent.";

    String startupMessage = "$greeting\n"
        "Today is $fullDate.\n"
        "The current time is $fullTime.\n"
        "$tempInfo\n"
        "$batteryInfo\n"
        "How can I assist you, Boss?";

    setState(() {
      _response = startupMessage;
    });

    await _speak(startupMessage);
  }

  Future<Position> _getGeoLocation() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    return await Geolocator.getCurrentPosition();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulseController.dispose();
    _rotationController.dispose();
    _scanController.dispose();
    _flutterTts.stop();
    super.dispose();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize(
        onError: (val) {
          debugPrint('Speech Error: $val');
          if (mounted) {
            setState(() {
              _isListening = false;
              _text = "ERROR: ${val.errorMsg}";
            });
          }
        },
        onStatus: (val) {
          debugPrint('Speech Status: $val');
          if (val == 'notListening' && _isListening) {
            // Give it a tiny moment to see if final words arrive
            Future.delayed(const Duration(milliseconds: 500), () {
              if (_isListening) _stopAndProcess();
            });
          }
        },
      );

      if (available) {
        setState(() {
          _isListening = true;
          _text = "LISTENING...";
        });

        await _speech.listen(
          onResult: (val) {
            if (mounted) {
              setState(() {
                _text = val.recognizedWords.isEmpty ? "LISTENING..." : val.recognizedWords;
              });
            }
            if (val.finalResult && val.recognizedWords.trim().isNotEmpty) {
              _stopAndProcess();
            }
          },
          listenFor: const Duration(seconds: 20),
          pauseFor: const Duration(seconds: 5),
          localeId: "en-US",
          listenOptions: stt.SpeechListenOptions(
            listenMode: stt.ListenMode.dictation,
            cancelOnError: false,
            partialResults: true,
          ),
        );
      } else {
        setState(() {
          _isListening = false;
          _text = "SPEECH ENGINE REJECTED";
        });
      }
    } else {
      _stopAndProcess();
    }
  }

  void _stopAndProcess() async {
    await _speech.stop();
    setState(() => _isListening = false);

    final cleaned = _text.trim();

    if (cleaned.isEmpty ||
        cleaned == "LISTENING..." ||
        cleaned == "VOICE INPUT STANDBY" ||
        cleaned == "SPEECH UNAVAILABLE" ||
        cleaned == "SPEECH ENGINE REJECTED" ||
        cleaned == "NO SPEECH DETECTED") {
      if (mounted) {
        setState(() {
          _response = "I DIDN'T CATCH THAT, BOSS. PLEASE TRY AGAIN.";
          _text = "VOICE INPUT STANDBY";
        });
      }
      return;
    }

    debugPrint("SENDING TO GEMINI: $cleaned");
    _processWithAI(cleaned);
  }

  Future<void> _processWithAI(String input) async {
    if (input.trim().isEmpty) return;

    setState(() {
      _isLoading = true;
      _response = "INITIALIZING NEURAL LINK...";
    });

    String? finalResult;
    bool aiError = false;

    final aiFuture = Future(() async {
      try {
        final model = GenerativeModel(
          model: 'gemini-2.5-flash',
          apiKey: _geminiApiKey,
        );

        final prompt = """
You are F.R.I.D.A.Y., a professional and efficient female AI assistant.
User said: "$input"
Reply briefly, naturally, and helpfully.
If the user asks for medical help or a hospital, prioritize that.
""";

        final response = await model.generateContent([
          Content.text(prompt)
        ]);

        debugPrint("GEMINI RAW: $response");
        debugPrint("GEMINI TEXT: ${response.text}");

        finalResult = response.text?.trim();

        if (finalResult == null || finalResult!.isEmpty) {
          aiError = true;
          finalResult = "I COULDN'T GENERATE A RESPONSE, BOSS.";
        }
      } catch (e) {
        debugPrint("AI Error: $e");
        aiError = true;
        finalResult = "SYSTEM ERROR: ${e.toString().toUpperCase()}";
      }
    });

    setState(() => _response = "ANALYZING COMMAND...");
    await Future.delayed(const Duration(seconds: 1));

    setState(() => _response = "PROCESSING REQUEST...");
    await Future.delayed(const Duration(seconds: 1));

    setState(() => _response = "WORKING ON IT, BOSS...");
    await Future.delayed(const Duration(seconds: 1));

    await aiFuture;

    setState(() {
      if (aiError) {
        _response = finalResult ?? "ERROR CONNECTING TO SYSTEMS, BOSS.";
      } else {
        _response = finalResult ?? "COMMUNICATION ERROR.";
      }
      _isLoading = false;
      _text = "VOICE INPUT STANDBY";
    });

    if (!aiError && input.toLowerCase().contains("hospital")) {
      _launchMaps("hospital");
    }

    if (!aiError && finalResult != null) {
      _speak(finalResult!);
    }
  }

  Future<void> _launchMaps(String query) async {
    final encodedQuery = Uri.encodeComponent(query);
    final Uri url = Uri.parse(
      "https://www.google.com/maps/search/?api=1&query=$encodedQuery",
    );
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      setState(() => _response = "COULD NOT ACCESS GLOBAL POSITIONING SYSTEMS.");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF02050A),
      body: Stack(
        children: [
          AnimatedBuilder(
            animation: _scanController,
            builder: (context, child) {
              return CustomPaint(
                size: Size.infinite,
                painter: HudPainter(scanValue: _scanController.value),
              );
            },
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    _buildTopBar(),
                    const SizedBox(height: 30),
                    _buildHolographicDisplay(),
                    const SizedBox(height: 10),
                    _buildLiveStatusRow(),
                    const SizedBox(height: 10),
                    _buildTerminalOutput(),
                    const SizedBox(height: 40),
                    _buildArcReactor(),
                    const SizedBox(height: 40),
                    _buildStatusIndicator(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Text(
          "F.R.I.D.A.Y. OS v4.2",
          style: TextStyle(color: Colors.cyan, fontSize: 10, letterSpacing: 2),
        ),
        Row(
          children: [
            Text(
              "BATTERY $_batteryLevel%",
              style: const TextStyle(color: Colors.cyan, fontSize: 10, letterSpacing: 1),
            ),
            const SizedBox(width: 15),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.cyan.withValues(alpha: 0.5)),
              ),
              child: const Text(
                "ENCRYPTED",
                style: TextStyle(color: Colors.cyan, fontSize: 10),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHolographicDisplay() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.cyan.withValues(alpha: 0.1),
            Colors.cyan.withValues(alpha: 0.02),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: Colors.cyan.withValues(alpha: 0.3)),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emergency_recording, size: 14, color: Colors.cyan),
              const SizedBox(width: 8),
              Text(
                "NEURAL F.R.I.D.A.Y.",
                style: TextStyle(
                  color: Colors.cyan.withValues(alpha: 0.7),
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Divider(color: Colors.cyan, thickness: 0.5),
          const SizedBox(height: 10),
          Text(
            _response,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              height: 1.5,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveStatusRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "100% SYNC",
                style: TextStyle(
                  color: Colors.cyan.withValues(alpha: 0.7),
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _dateString,
                style: TextStyle(
                  color: Colors.cyan.withValues(alpha: 0.6),
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                "TIME: $_timeString",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                "AI: ACTIVE",
                style: TextStyle(
                  color: Colors.cyan.withValues(alpha: 0.7),
                  fontSize: 8,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                "TEMP: $_temperature°C",
                style: const TextStyle(
                  color: Colors.cyan,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                _locationName,
                style: TextStyle(
                  color: Colors.cyan.withValues(alpha: 0.6),
                  fontSize: 8,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTerminalOutput() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.all(8),
        color: Colors.cyan.withValues(alpha: 0.05),
        child: Text(
          "> INPUT_STREAM: ${_text.toUpperCase()}",
          style: TextStyle(
            color: Colors.cyan.withValues(alpha: 0.5),
            fontSize: 10,
          ),
        ),
      ),
    );
  }

  Widget _buildArcReactor() {
    return GestureDetector(
      onTap: _listen,
      child: AnimatedBuilder(
        animation: Listenable.merge([_pulseController, _rotationController]),
        builder: (context, child) {
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.rotate(
                angle: _rotationController.value * 2 * math.pi,
                child: CustomPaint(
                  size: const Size(200, 200),
                  painter: ArcPainter(
                    color: Colors.cyan.withValues(alpha: 0.2),
                    startAngle: 0,
                    sweepAngle: 2,
                  ),
                ),
              ),
              Transform.rotate(
                angle: -_rotationController.value * 4 * math.pi,
                child: CustomPaint(
                  size: const Size(180, 180),
                  painter: ArcPainter(
                    color: Colors.cyan.withValues(alpha: 0.3),
                    startAngle: 1,
                    sweepAngle: 1.5,
                  ),
                ),
              ),
              Container(
                height: 120,
                width: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0xFF0A192F),
                  border: Border.all(
                    color: _isListening ? Colors.red : Colors.cyan,
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_isListening ? Colors.red : Colors.cyan)
                          .withValues(alpha: 0.6 * _pulseController.value),
                      blurRadius: 20 * _pulseController.value + 10,
                      spreadRadius: 5,
                    ),
                  ],
                ),
                child: Center(
                  child: Icon(
                    _isListening ? Icons.stop : Icons.mic,
                    size: 40,
                    color: _isListening ? Colors.red : Colors.cyan,
                  ),
                ),
              ),
              if (_isLoading)
                const SizedBox(
                  height: 140,
                  width: 140,
                  child: CircularProgressIndicator(
                    color: Colors.cyan,
                    strokeWidth: 1,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildStatusIndicator() {
    return Column(
      children: [
        Text(
          _isListening ? "AUDIO SCAN ACTIVE" : "VOICE RECOGNITION READY",
          style: TextStyle(
            color: _isListening ? Colors.red : Colors.cyan,
            fontSize: 10,
            letterSpacing: 4,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            5,
                (index) => Container(
              width: 20,
              height: 2,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              color: (_isListening && index % 2 == 0)
                  ? Colors.red
                  : Colors.cyan.withValues(alpha: 0.3),
            ),
          ),
        ),
      ],
    );
  }
}

class HudPainter extends CustomPainter {
  final double scanValue;
  HudPainter({required this.scanValue});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.cyan.withValues(alpha: 0.1)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    _drawCorners(canvas, size, paint);
    _drawGrid(canvas, size, paint);

    final scanPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Colors.cyan.withValues(alpha: 0),
          Colors.cyan.withValues(alpha: 0.15),
          Colors.cyan.withValues(alpha: 0),
        ],
      ).createShader(
        Rect.fromLTWH(0, scanValue * size.height - 50, size.width, 100),
      );

    canvas.drawRect(
      Rect.fromLTWH(0, scanValue * size.height - 50, size.width, 100),
      scanPaint,
    );

    final linePaint = Paint()
      ..color = Colors.cyan.withValues(alpha: 0.2)
      ..strokeWidth = 0.5;

    canvas.drawLine(
      Offset(0, scanValue * size.height),
      Offset(size.width, scanValue * size.height),
      linePaint,
    );
  }

  void _drawCorners(Canvas canvas, Size size, Paint paint) {
    const double p = 20.0;
    const double l = 40.0;

    canvas.drawLine(const Offset(p, p), const Offset(p + l, p), paint);
    canvas.drawLine(const Offset(p, p), const Offset(p, p + l), paint);

    canvas.drawLine(
      Offset(size.width - p, p),
      Offset(size.width - p - l, p),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - p, p),
      Offset(size.width - p, p + l),
      paint,
    );

    canvas.drawLine(
      Offset(p, size.height - p),
      Offset(p + l, size.height - p),
      paint,
    );
    canvas.drawLine(
      Offset(p, size.height - p),
      Offset(p, size.height - p - l),
      paint,
    );

    canvas.drawLine(
      Offset(size.width - p, size.height - p),
      Offset(size.width - p - l, size.height - p),
      paint,
    );
    canvas.drawLine(
      Offset(size.width - p, size.height - p),
      Offset(size.width - p, size.height - p - l),
      paint,
    );
  }

  void _drawGrid(Canvas canvas, Size size, Paint paint) {
    for (double i = 0; i < size.width; i += 100) {
      canvas.drawLine(Offset(i, 0), Offset(i, 20), paint);
      canvas.drawLine(Offset(i, size.height), Offset(i, size.height - 20), paint);
    }
  }

  @override
  bool shouldRepaint(covariant HudPainter oldDelegate) {
    return oldDelegate.scanValue != scanValue;
  }
}

class ArcPainter extends CustomPainter {
  final Color color;
  final double startAngle;
  final double sweepAngle;

  ArcPainter({
    required this.color,
    required this.startAngle,
    required this.sweepAngle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 4.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromLTWH(0, 0, size.width, size.height),
      startAngle,
      sweepAngle,
      false,
      paint,
    );

    canvas.drawArc(
      Rect.fromLTWH(0, 0, size.width, size.height),
      startAngle + math.pi,
      sweepAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}