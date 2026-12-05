import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:webview_flutter/webview_flutter.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/best_seats_overlay.dart';
import 'package:flutter_application_1/features/booking/ticket_booking/booking_models.dart';

/// Interactive 3D Theatre view powered by Three.js inside WebViewWidget.
/// Supports:
/// - Full 3D theatre orbit & zoom
/// - Tapping any 3D seat to select/deselect (synced with Flutter SeatMap)
/// - "Sit in Seat" eye-level POV camera looking at the curved 3D screen
/// - Live movie trailer playback on the curved 3D screen
class Theatre3DView extends StatefulWidget {
  final Map movie;
  final SeatMap seatMap;
  final ValueChanged<String> onSeatToggled;
  final VoidCallback? onShowBestSeats;

  const Theatre3DView({
    super.key,
    required this.movie,
    required this.seatMap,
    required this.onSeatToggled,
    this.onShowBestSeats,
  });

  @override
  State<Theatre3DView> createState() => _Theatre3DViewState();
}

class _Theatre3DViewState extends State<Theatre3DView> {
  WebViewController? _controller;
  bool _ready = false;
  bool _lightsOn = true;
  bool _soundOn = false;
  String? _povSeatCode;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _initWebView();
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
    ]);
    super.dispose();
  }

  void _initWebView() {
    if (kIsWeb) return;
    final ctrl = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF050510))
      ..addJavaScriptChannel(
        'FlutterBridge',
        onMessageReceived: (msg) {
          try {
            final data = jsonDecode(msg.message) as Map<String, dynamic>;
            if (data['type'] == 'toggleSeat') {
              final code = data['code']?.toString() ?? '';
              if (code.isNotEmpty) {
                widget.onSeatToggled(code);
              }
            } else if (data['type'] == 'povChanged') {
              if (mounted) {
                setState(() => _povSeatCode = data['code']?.toString());
              }
            }
          } catch (_) {}
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageFinished: (_) {
            if (mounted) setState(() => _ready = true);
            _syncSeatsToJs();
          },
        ),
      )
      ..loadHtmlString(_buildThreeJsHtml());

    if (ctrl.platform is AndroidWebViewController) {
      (ctrl.platform as AndroidWebViewController)
          .setMediaPlaybackRequiresUserGesture(false);
    }

    _controller = ctrl;
  }

  @override
  void didUpdateWidget(covariant Theatre3DView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_ready) {
      _syncSeatsToJs();
    }
  }

  void _syncSeatsToJs() {
    if (_controller == null || !_ready) return;
    final rowsJson = jsonEncode(
      widget.seatMap.layout
          .map((r) => {
                'row': r.row,
                'type': r.type,
                'seats': r.seats
                    .map((s) => {
                          'code': s.code,
                          'col': s.col,
                          'type': s.type,
                          'isBooked': s.isBooked,
                          'isSelected': s.isSelected,
                          'isBest': isBestSeat(s, widget.seatMap),
                        })
                    .toList(),
              })
          .toList(),
    );
    _controller!.runJavaScript('window.updateSeats($rowsJson);');
  }

  void _toggleLights() {
    setState(() => _lightsOn = !_lightsOn);
    _controller?.runJavaScript('window.setTheatreLights($_lightsOn);');
  }

  void _toggleSound() {
    setState(() => _soundOn = !_soundOn);
    _controller?.runJavaScript('window.setTrailerSound($_soundOn);');
  }

  void _toggleOrientation() {
    final isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    if (isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      Future.delayed(const Duration(milliseconds: 450), () {
        if (mounted) {
          SystemChrome.setPreferredOrientations([
            DeviceOrientation.portraitUp,
            DeviceOrientation.landscapeLeft,
            DeviceOrientation.landscapeRight,
          ]);
        }
      });
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  void _resetOverview() {
    _controller?.runJavaScript('window.setOverviewCamera();');
    setState(() => _povSeatCode = null);
  }

  void _sitInSelectedSeat() {
    String? targetCode = _povSeatCode;
    if (targetCode == null) {
      for (final r in widget.seatMap.layout) {
        for (final s in r.seats) {
          if (s.isSelected) {
            targetCode = s.code;
            break;
          }
        }
        if (targetCode != null) break;
      }
    }
    if (targetCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Tap any seat in 3D first to sit in it!',
              style: GoogleFonts.outfit()),
          backgroundColor: const Color(0xFFFF0055),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    _controller?.runJavaScript('window.sitInSeat("$targetCode");');
  }

  @override
  Widget build(BuildContext context) {
    if (_controller == null) {
      return Center(
        child: Text(
          '3D Theatre view is supported on Android & iOS.',
          style: GoogleFonts.outfit(color: Colors.white54),
        ),
      );
    }

    return Stack(
      children: [
        WebViewWidget(controller: _controller!),
        if (!_ready)
          const Center(
            child: CircularProgressIndicator(color: Color(0xFF00F0FF)),
          ),

        // Top HUD: SafeArea ensures notch/status bar in horizontal view never blocks taps
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.16)),
                  ),
                  child: Text(
                    _povSeatCode != null
                        ? 'Seat $_povSeatCode · 360° Look'
                        : '360° Orbit · Tap seat',
                    style: GoogleFonts.outfit(
                      fontSize: 11,
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _toggleSound,
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _soundOn
                          ? const Color(0xFF00F0FF).withValues(alpha: 0.22)
                          : Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _soundOn
                            ? const Color(0xFF00F0FF)
                            : Colors.white24,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _soundOn
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          color: _soundOn
                              ? const Color(0xFF00F0FF)
                              : Colors.white70,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _soundOn ? 'Sound On' : 'Muted',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _soundOn
                                ? const Color(0xFF00F0FF)
                                : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _toggleLights,
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: _lightsOn
                          ? const Color(0xFFFFD700).withValues(alpha: 0.22)
                          : Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: _lightsOn
                            ? const Color(0xFFFFD700)
                            : Colors.white24,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _lightsOn
                              ? Icons.lightbulb_rounded
                              : Icons.lightbulb_outline_rounded,
                          color: _lightsOn
                              ? const Color(0xFFFFD700)
                              : Colors.white70,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _lightsOn ? 'Lights On' : 'Lights Off',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _lightsOn
                                ? const Color(0xFFFFD700)
                                : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _toggleOrientation,
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.white24),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          MediaQuery.of(context).orientation ==
                                  Orientation.landscape
                              ? Icons.stay_current_portrait_rounded
                              : Icons.stay_current_landscape_rounded,
                          color: Colors.white70,
                          size: 14,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          MediaQuery.of(context).orientation ==
                                  Orientation.landscape
                              ? 'Vertical'
                              : 'Horizontal',
                          style: GoogleFonts.outfit(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (widget.onShowBestSeats != null)
                  GestureDetector(
                    onTap: widget.onShowBestSeats,
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB).withValues(alpha: 0.28),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF3B82F6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.auto_awesome_rounded,
                              color: Color(0xFF60A5FA), size: 14),
                          const SizedBox(width: 4),
                          Text(
                            'Best Seats',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF93C5FD),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_povSeatCode != null)
                  GestureDetector(
                    onTap: _resetOverview,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00F0FF).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFF00F0FF)),
                      ),
                      child: Text(
                        'Hall Overview',
                        style: GoogleFonts.outfit(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF00F0FF),
                        ),
                      ),
                    ),
                  )
                else
                  GestureDetector(
                    onTap: _sitInSelectedSeat,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF0055), Color(0xFFFF5722)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.event_seat_rounded,
                              color: Colors.white, size: 14),
                          const SizedBox(width: 5),
                          Text(
                            'Sit in Seat POV',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        ),
      ],
    );
  }

  String _buildThreeJsHtml() {
    final movieTitle = (widget.movie['title'] ?? 'CINESOCIAL 70MM').toString();
    final rawTrailer =
        (widget.movie['trailerUrl'] ?? widget.movie['videoUrl'] ?? '')
            .toString();
    final isDirectMp4 = rawTrailer.toLowerCase().contains('.mp4');
    final escapedTitle = jsonEncode(movieTitle);
    final escapedMp4 = jsonEncode(isDirectMp4 ? rawTrailer : '');

    return '''
<!DOCTYPE html>
<html>
<head>
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
  <style>
    * { margin: 0; padding: 0; box-sizing: border-box; }
    html, body { width: 100%; height: 100%; overflow: hidden; background: #050510; touch-action: none; }
    canvas { display: block; width: 100%; height: 100%; }
  </style>
  <script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
</head>
<body>
  <video id="trailer-video" playsinline muted loop crossorigin="anonymous" style="display:none;"></video>
  <script>
    const MOVIE_TITLE = $escapedTitle;
    const MP4_URL = $escapedMp4;

    const scene = new THREE.Scene();
    scene.background = new THREE.Color(0x070508);
    scene.fog = new THREE.FogExp2(0x070508, 0.013);

    const camera = new THREE.PerspectiveCamera(58, window.innerWidth / window.innerHeight, 0.1, 120);
    const renderer = new THREE.WebGLRenderer({ antialias: true, powerPreference: 'high-performance' });
    renderer.setSize(window.innerWidth, window.innerHeight);
    renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.25));
    document.body.appendChild(renderer.domElement);

    // Warm luxury VIP cinema hall lighting (matching the vaulted arch photo)
    const ambientLight = new THREE.AmbientLight(0xffe0c0, 0.62);
    scene.add(ambientLight);

    // Dynamic screen-bounce lights that sample real-time video colors!
    const screenGlow = new THREE.PointLight(0xffb870, 2.2, 48);
    screenGlow.position.set(0, 6.5, -10.5);
    scene.add(screenGlow);

    const screenBounce = new THREE.PointLight(0xffb870, 1.4, 42);
    screenBounce.position.set(0, 5.0, -1.0);
    scene.add(screenBounce);

    const hallWarmA = new THREE.PointLight(0xffd296, 1.6, 38);
    hallWarmA.position.set(-6, 9.5, 2);
    scene.add(hallWarmA);

    const hallWarmB = new THREE.PointLight(0xffd296, 1.6, 38);
    hallWarmB.position.set(6, 9.5, 2);
    scene.add(hallWarmB);

    // Procedural realistic woven geometric diamond-trellis cinema carpet (matching photo)
    function makeCarpetTexture(rx, ry) {
      const c = document.createElement('canvas');
      c.width = 256; c.height = 256;
      const g = c.getContext('2d');
      g.fillStyle = '#181310';
      g.fillRect(0, 0, 256, 256);
      // Woven carpet pile grain
      for (let i = 0; i < 1600; i++) {
        g.fillStyle = i % 2 === 0 ? 'rgba(255,230,200,0.045)' : 'rgba(0,0,0,0.18)';
        g.fillRect((i * 73) % 256, (i * 137) % 256, 2, 2);
      }
      // Crisp overlapping geometric diamond & square trellis lines
      g.strokeStyle = '#b08854';
      g.lineWidth = 7;
      for (let k = -256; k <= 512; k += 128) {
        g.beginPath(); g.moveTo(k, 0); g.lineTo(k + 256, 256); g.stroke();
        g.beginPath(); g.moveTo(k + 256, 0); g.lineTo(k, 256); g.stroke();
      }
      g.strokeStyle = '#7d5c34';
      g.lineWidth = 4;
      for (let x = 64; x < 256; x += 128) {
        g.beginPath(); g.moveTo(x, 0); g.lineTo(x, 256); g.stroke();
      }
      for (let y = 64; y < 256; y += 128) {
        g.beginPath(); g.moveTo(0, y); g.lineTo(256, y); g.stroke();
      }
      // Subtle inner gold accent squares
      g.strokeStyle = '#caa06a';
      g.lineWidth = 2.5;
      g.strokeRect(48, 48, 32, 32);
      g.strokeRect(176, 48, 32, 32);
      g.strokeRect(48, 176, 32, 32);
      g.strokeRect(176, 176, 32, 32);
      const tex = new THREE.CanvasTexture(c);
      tex.wrapS = THREE.RepeatWrapping;
      tex.wrapT = THREE.RepeatWrapping;
      tex.repeat.set(rx, ry);
      return tex;
    }

    const mainCarpetTex = makeCarpetTexture(10, 16);
    const stepCarpetTex = makeCarpetTexture(11, 1);
    const stairCarpetTex = makeCarpetTexture(1.2, 0.5);

    const carpetMat = new THREE.MeshStandardMaterial({
      map: mainCarpetTex,
      roughness: 0.92,
      metalness: 0.02,
    });
    const stepCarpetMat = new THREE.MeshStandardMaterial({
      map: stepCarpetTex,
      roughness: 0.92,
      metalness: 0.02,
    });
    const stairCarpetMat = new THREE.MeshStandardMaterial({
      map: stairCarpetTex,
      roughness: 0.92,
      metalness: 0.02,
    });

    // Full carpeted auditorium floor extending all the way to the screen
    const floor = new THREE.Mesh(
      new THREE.PlaneGeometry(24, 30),
      carpetMat
    );
    floor.rotation.x = -Math.PI / 2;
    floor.position.set(0, 0, -0.6);
    scene.add(floor);

    // Front black proscenium wall + Rear acoustic wall with dark upper booth valance
    const frontWall = new THREE.Mesh(
      new THREE.PlaneGeometry(24, 15),
      new THREE.MeshStandardMaterial({ color: 0x070608, roughness: 0.92 })
    );
    frontWall.position.set(0, 7.5, -15.6);
    scene.add(frontWall);

    const backWall = new THREE.Mesh(
      new THREE.PlaneGeometry(24, 15),
      new THREE.MeshStandardMaterial({ color: 0x3b352e, roughness: 0.85 })
    );
    backWall.rotation.y = Math.PI;
    backWall.position.set(0, 7.5, 13.0);
    scene.add(backWall);

    // Upper dark projection valance across the rear wall (matching photo)
    const rearValance = new THREE.Mesh(
      new THREE.BoxGeometry(22.5, 3.6, 0.6),
      new THREE.MeshStandardMaterial({ color: 0x151416, roughness: 0.85 })
    );
    rearValance.position.set(0, 11.2, 12.7);
    scene.add(rearValance);

    // Glowing cinema projector booth window on rear valance
    const projWindow = new THREE.Mesh(
      new THREE.PlaneGeometry(2.6, 0.95),
      new THREE.MeshBasicMaterial({ color: 0xd8f3ff, side: THREE.DoubleSide })
    );
    projWindow.position.set(0, 10.6, 12.38);
    scene.add(projWindow);

    // Green EXIT board helper
    function makeGreenExitTexture(label) {
      const c = document.createElement('canvas');
      c.width = 256;
      c.height = 96;
      const g = c.getContext('2d');
      g.fillStyle = '#033d1e';
      g.fillRect(0, 0, 256, 96);
      g.strokeStyle = '#00e676';
      g.lineWidth = 8;
      g.strokeRect(4, 4, 248, 88);
      g.fillStyle = '#00ff88';
      g.font = '900 46px sans-serif';
      g.textAlign = 'center';
      g.textBaseline = 'middle';
      g.fillText(label, 128, 50);
      return new THREE.CanvasTexture(c);
    }

    // Single rear exit door + glowing green EXIT board on the backside
    const rearExitDoor = new THREE.Mesh(
      new THREE.BoxGeometry(1.9, 2.9, 0.14),
      new THREE.MeshStandardMaterial({ color: 0x131316, roughness: 0.65 })
    );
    rearExitDoor.position.set(6.2, 5.3, 12.9);
    scene.add(rearExitDoor);

    const rearExitSign = new THREE.Mesh(
      new THREE.PlaneGeometry(1.05, 0.40),
      new THREE.MeshBasicMaterial({ map: makeGreenExitTexture('EXIT'), side: THREE.DoubleSide })
    );
    rearExitSign.rotation.y = Math.PI;
    rearExitSign.position.set(6.2, 7.1, 12.82);
    scene.add(rearExitSign);

    const exitLight = new THREE.PointLight(0x00e676, 1.0, 9);
    exitLight.position.set(6.2, 6.9, 12.1);
    scene.add(exitLight);

    [-9.2, 9.2].forEach(x => {
      const signBoard = new THREE.Mesh(
        new THREE.PlaneGeometry(1.2, 0.44),
        new THREE.MeshBasicMaterial({ map: makeGreenExitTexture('EXIT') })
      );
      signBoard.position.set(x, 2.8, -15.38);
      scene.add(signBoard);
    });

    // Coffered stepped acoustic ceiling + recessed pinpoint downlights (matching photo)
    const ceilingMat = new THREE.MeshStandardMaterial({ color: 0x3a342c, roughness: 0.85 });
    const ceiling = new THREE.Mesh(new THREE.PlaneGeometry(24, 34), ceilingMat);
    ceiling.rotation.x = Math.PI / 2;
    ceiling.position.set(0, 13.0, -1);
    scene.add(ceiling);

    // Center raised/dropped acoustic soffit beam
    const centerSoffit = new THREE.Mesh(
      new THREE.BoxGeometry(7.2, 0.5, 29),
      new THREE.MeshStandardMaterial({ color: 0x453e35, roughness: 0.82 })
    );
    centerSoffit.position.set(0, 12.75, -1);
    scene.add(centerSoffit);

    const diagLedMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const diagGlowMat = new THREE.MeshBasicMaterial({
      color: 0xeef6ff,
      transparent: true,
      opacity: 0.34,
      depthWrite: false,
    });
    const spotLedMat = new THREE.MeshBasicMaterial({ color: 0xffffff });
    const speakerMat = new THREE.MeshStandardMaterial({ color: 0x121215, roughness: 0.55 });
    const wallTaupeMat = new THREE.MeshStandardMaterial({ color: 0x4b4237, roughness: 0.86, metalness: 0.04 });
    const wallSeamMat = new THREE.MeshStandardMaterial({ color: 0x4a4136, roughness: 0.85 });

    // Recessed pinpoint downlights in the center soffit and side ceiling bays
    const spotGeo = new THREE.CylinderGeometry(0.16, 0.16, 0.06, 12);
    const spotHaloGeo = new THREE.CylinderGeometry(0.32, 0.32, 0.03, 12);
    [-9.0, -5.0, -1.0, 3.0, 7.0].forEach(zPos => {
      [-2.1, 2.1, -6.2, 6.2].forEach(xPos => {
        const yS = (xPos === -2.1 || xPos === 2.1) ? 12.49 : 12.96;
        const spot = new THREE.Mesh(spotGeo, spotLedMat);
        spot.position.set(xPos, yS, zPos);
        scene.add(spot);

        const halo = new THREE.Mesh(spotHaloGeo, diagGlowMat);
        halo.position.set(xPos, yS - 0.02, zPos);
        scene.add(halo);
      });
    });

    // Helper to place a bright glowing white LED strip + soft outer glow halo between 3D points
    function addLedBeam(p1, p2, thickness) {
      const dist = p1.distanceTo(p2);
      const beam = new THREE.Mesh(
        new THREE.BoxGeometry(thickness, thickness, dist),
        diagLedMat
      );
      beam.position.copy(p1).add(p2).multiplyScalar(0.5);
      beam.lookAt(p2);
      scene.add(beam);

      const glow = new THREE.Mesh(
        new THREE.BoxGeometry(thickness * 2.5, thickness * 2.5, dist),
        diagGlowMat
      );
      glow.position.copy(beam.position);
      glow.quaternion.copy(beam.quaternion);
      scene.add(glow);
    }

    // Modern acoustic taupe walls + full top-to-bottom diagonal zig-zag white LED strips + speakers
    function buildModernDiagonalSide(sideSign) {
      const xWall = sideSign * 10.4;
      const wall = new THREE.Mesh(new THREE.BoxGeometry(0.35, 13.0, 29), wallTaupeMat);
      wall.position.set(xWall, 6.4, -1);
      scene.add(wall);

      // Subtle vertical acoustic panel seams
      for (let zS = -12; zS <= 10; zS += 3.6) {
        const seam = new THREE.Mesh(new THREE.BoxGeometry(0.38, 13.0, 0.06), wallSeamMat);
        seam.position.set(xWall - sideSign * 0.02, 6.4, zS);
        scene.add(seam);
      }

      // Full-height diagonal / zig-zag LED strips from floor bottom (y=0.25) all the way to ceiling (y=12.92)!
      const xIn = xWall - sideSign * 0.22;
      const xCeil = sideSign * 3.65;
      const zigPts = [
        { z0: -13.5, y0: 0.25, z1: -10.0, y1: 12.92 },
        { z0: -10.0, y0: 12.92, z1: -6.5, y1: 0.25 },
        { z0: -6.5,  y0: 0.25, z1: -3.0, y1: 12.92 },
        { z0: -3.0,  y0: 12.92, z1: 0.5,  y1: 0.25 },
        { z0: 0.5,   y0: 0.25, z1: 4.0,  y1: 12.92 },
        { z0: 4.0,   y0: 12.92, z1: 7.5,  y1: 0.25 },
        { z0: 7.5,   y0: 0.25, z1: 11.0, y1: 12.92 },
      ];
      zigPts.forEach(seg => {
        const pWallStart = new THREE.Vector3(xIn, seg.y0, seg.z0);
        const pWallEnd   = new THREE.Vector3(xIn, seg.y1, seg.z1);
        addLedBeam(pWallStart, pWallEnd, 0.13);

        // Continue top nodes horizontally across the ceiling bay toward center soffit
        if (seg.y1 > 12.0) {
          addLedBeam(
            new THREE.Vector3(xIn, 12.90, seg.z1),
            new THREE.Vector3(xCeil, 12.90, seg.z1 + 1.2),
            0.13
          );
        }
      });

      // Black surround-sound speakers mounted on the upper wall & ceiling edge
      [-9.8, -5.2, -0.8, 3.8, 8.2].forEach(zSp => {
        const spk = new THREE.Mesh(new THREE.BoxGeometry(0.50, 0.85, 0.60), speakerMat);
        spk.position.set(xWall - sideSign * 0.45, 7.6, zSp);
        spk.rotation.z = sideSign * 0.18;
        scene.add(spk);
      });

      [-6.5, 2.5].forEach(zCeilSp => {
        const cSpk = new THREE.Mesh(new THREE.BoxGeometry(0.55, 0.48, 0.65), speakerMat);
        cSpk.position.set(sideSign * 3.7, 12.35, zCeilSp);
        cSpk.rotation.z = sideSign * 0.25;
        scene.add(cSpk);
      });
    }
    buildModernDiagonalSide(-1);
    buildModernDiagonalSide(1);

    // Theatre Lights On/Off controller (Off = dark hall with REAL video color bounce!)
    let lightsAreOn = true;
    window.setTheatreLights = function(isOn) {
      lightsAreOn = isOn;
      ambientLight.intensity = isOn ? 0.52 : 0.10;
      hallWarmA.intensity = isOn ? 0.95 : 0.0;
      hallWarmB.intensity = isOn ? 0.95 : 0.0;
      screenGlow.intensity = isOn ? 2.0 : 4.2;
      screenBounce.intensity = isOn ? 1.2 : 2.8;
      diagLedMat.color.setHex(isOn ? 0xffffff : 0x16161a);
      diagGlowMat.opacity = isOn ? 0.34 : 0.0;
      spotLedMat.color.setHex(isOn ? 0xffffff : 0x12100e);
      stepLedMat.color.setHex(isOn ? 0xffc66d : 0xa6621c);
    };

    // Trailer Sound On/Off controller
    let audioCtx = null;
    let ambientOsc = null;
    let ambientGain = null;
    window.setTrailerSound = function(isOn) {
      const vid = document.getElementById('trailer-video');
      if (MP4_URL && vid) {
        vid.muted = !isOn;
        vid.volume = isOn ? 1.0 : 0.0;
        const p = vid.play();
        if (p && p.catch) {
          p.catch(() => {
            vid.muted = true;
            vid.play().catch(() => {});
          });
        }
        if (isOn) {
          setTimeout(() => {
            if (vid.paused) {
              vid.muted = true;
              vid.play().catch(() => {});
            }
          }, 150);
        }
        return;
      }
      // Subtle Dolby cinema ambience fallback when no MP4 stream is attached
      try {
        if (isOn) {
          if (!audioCtx) audioCtx = new (window.AudioContext || window.webkitAudioContext)();
          if (audioCtx.state === 'suspended') audioCtx.resume();
          if (!ambientOsc) {
            ambientOsc = audioCtx.createOscillator();
            ambientGain = audioCtx.createGain();
            ambientOsc.type = 'sine';
            ambientOsc.frequency.value = 110;
            ambientGain.gain.value = 0.04;
            ambientOsc.connect(ambientGain);
            ambientGain.connect(audioCtx.destination);
            ambientOsc.start();
          }
          ambientGain.gain.setTargetAtTime(0.04, audioCtx.currentTime, 0.1);
        } else if (ambientGain && audioCtx) {
          ambientGain.gain.setTargetAtTime(0.0, audioCtx.currentTime, 0.08);
        }
      } catch (_) {}
    };

    // Side aisle warm strip lights
    [-6.6, 6.6].forEach(x => {
      const strip = new THREE.Mesh(
        new THREE.BoxGeometry(0.10, 0.04, 15),
        new THREE.MeshBasicMaterial({ color: 0xffb38a })
      );
      strip.position.set(x, 0.06, -1.5);
      scene.add(strip);
    });

    // Screen Texture (MP4 VideoTexture if direct MP4, else animated cinema trailer canvas)
    let screenTexture;
    const canvasTex = document.createElement('canvas');
    canvasTex.width = 1024;
    canvasTex.height = 512;
    const tctx = canvasTex.getContext('2d');

    if (MP4_URL) {
      const vid = document.getElementById('trailer-video');
      vid.src = MP4_URL;
      vid.play().catch(() => {});
      screenTexture = new THREE.VideoTexture(vid);
    } else {
      screenTexture = new THREE.CanvasTexture(canvasTex);
    }

    // Large Deeply-Curved 70mm IMAX Cinema Screen (FrontSide = NEVER mirrored!)
    const screenW = 18.4;
    const screenH = 9.4;
    const halfW = screenW / 2;
    const screenGeo = new THREE.PlaneGeometry(screenW, screenH, 40, 1);
    const posAttr = screenGeo.attributes.position;
    for (let i = 0; i < posAttr.count; i++) {
      const x = posAttr.getX(i);
      // Pronounced concave IMAX curve (+2.2 units forward at edges)
      const normX = x / halfW;
      const curveZ = (normX * normX) * 2.2;
      posAttr.setZ(i, curveZ);
    }
    screenGeo.computeVertexNormals();

    const screenMat = new THREE.MeshBasicMaterial({ map: screenTexture, side: THREE.FrontSide });
    const screenMesh = new THREE.Mesh(screenGeo, screenMat);
    screenMesh.position.set(0, 6.6, -15.2);
    scene.add(screenMesh);

    // Matching curved dark bezel behind the screen
    const frameGeo = new THREE.PlaneGeometry(screenW + 0.5, screenH + 0.5, 40, 1);
    const fPos = frameGeo.attributes.position;
    for (let i = 0; i < fPos.count; i++) {
      const x = fPos.getX(i);
      const normX = x / halfW;
      fPos.setZ(i, (normX * normX) * 2.2 - 0.08);
    }
    const frameMesh = new THREE.Mesh(
      frameGeo,
      new THREE.MeshBasicMaterial({ color: 0x111118, side: THREE.FrontSide })
    );
    frameMesh.position.set(0, 6.6, -15.2);
    scene.add(frameMesh);

    // Seat group & interactive raycaster
    const seatGroup = new THREE.Group();
    scene.add(seatGroup);
    const seatMeshes = [];
    const seatPosMap = {};

    const colors = {
      standard: 0x10b981, // Emerald Jade
      premium: 0xf59e0b,  // Champagne Gold
      recliner: 0xa855f7, // Royal Orchid
      booked: 0x26242a,   // Dark Slate
      best: 0x2563eb,     // Electric Sapphire Blue
      selected: 0xff0055, // Hot Magenta
    };

    // Procedural subtle leather grain + stitched seam texture for realistic plush seats
    function makeLeatherTexture() {
      const c = document.createElement('canvas');
      c.width = 128; c.height = 128;
      const g = c.getContext('2d');
      g.fillStyle = '#e8e8e8';
      g.fillRect(0, 0, 128, 128);
      for (let i = 0; i < 420; i++) {
        g.fillStyle = i % 2 === 0 ? 'rgba(255,255,255,0.08)' : 'rgba(0,0,0,0.09)';
        g.fillRect((i * 37) % 128, (i * 53) % 128, 2, 2);
      }
      // Subtle stitched cushion seams
      g.strokeStyle = 'rgba(0,0,0,0.22)';
      g.lineWidth = 1.5;
      g.strokeRect(10, 10, 108, 108);
      g.beginPath();
      g.moveTo(12, 64); g.lineTo(116, 64);
      g.stroke();
      const tex = new THREE.CanvasTexture(c);
      return tex;
    }
    const leatherTex = makeLeatherTexture();

    // Shared sculpted, beveled 3D seat geometries (created once for smooth 60fps!)
    function makeRoundedBox(w, h, d, r) {
      const s = new THREE.Shape();
      const hw = w / 2 - r, hh = h / 2 - r;
      s.moveTo(-hw, -h / 2);
      s.lineTo(hw, -h / 2);
      s.quadraticCurveTo(w / 2, -h / 2, w / 2, -hh);
      s.lineTo(w / 2, hh);
      s.quadraticCurveTo(w / 2, h / 2, hw, h / 2);
      s.lineTo(-hw, h / 2);
      s.quadraticCurveTo(-w / 2, h / 2, -w / 2, hh);
      s.lineTo(-w / 2, -hh);
      s.quadraticCurveTo(-w / 2, -h / 2, -hw, -h / 2);
      const geo = new THREE.ExtrudeGeometry(s, {
        depth: d,
        bevelEnabled: true,
        bevelThickness: r,
        bevelSize: r,
        bevelSegments: 1,
      });
      geo.center();
      return geo;
    }

    const baseGeo      = new THREE.CylinderGeometry(0.14, 0.20, 0.16, 8);
    const cushionGeo   = makeRoundedBox(0.50, 0.48, 0.12, 0.045);
    const backGeo      = makeRoundedBox(0.46, 0.54, 0.10, 0.045);
    const bolsterGeo   = makeRoundedBox(0.08, 0.48, 0.14, 0.03);
    const headrestGeo  = makeRoundedBox(0.38, 0.15, 0.11, 0.04);
    const armPadGeo    = makeRoundedBox(0.065, 0.055, 0.42, 0.025);
    const cupBodyGeo   = new THREE.CylinderGeometry(0.042, 0.036, 0.055, 8);

    const armrestMat = new THREE.MeshStandardMaterial({ color: 0x16151a, roughness: 0.45, metalness: 0.15 });
    const cupMat     = new THREE.MeshStandardMaterial({ color: 0x09090c, roughness: 0.25 });
    const stepLedMat = new THREE.MeshBasicMaterial({ color: 0xffc66d });

    // Shared leather materials (6 instances total instead of 216!)
    const seatMats = {};
    function getSeatMat(key, color, isSelected, isBest, isBooked) {
      if (!seatMats[key]) {
        seatMats[key] = new THREE.MeshStandardMaterial({
          map: leatherTex,
          color,
          emissive: isSelected ? 0xff0055 : (isBest && !isBooked ? 0x1d4ed8 : 0x000000),
          emissiveIntensity: isSelected ? 0.55 : (isBest && !isBooked ? 0.35 : 0),
          roughness: 0.44,
          metalness: 0.10,
        });
      }
      return seatMats[key];
    }

    const _dummy = new THREE.Object3D();

    window.updateSeats = function(rows) {
      while (seatGroup.children.length) seatGroup.remove(seatGroup.children[0]);
      seatMeshes.length = 0;

      // Count total seats for InstancedMesh hardware (3 draw calls total for all 216 seats!)
      let totalSeats = 0;
      rows.forEach(r => { totalSeats += (r.seats || []).length; });
      const baseInst = new THREE.InstancedMesh(baseGeo, armrestMat, Math.max(1, totalSeats));
      const armInst  = new THREE.InstancedMesh(armPadGeo, armrestMat, Math.max(1, totalSeats * 2));
      const cupInst  = new THREE.InstancedMesh(cupBodyGeo, cupMat, Math.max(1, totalSeats * 2));
      let seatIdx = 0;

      rows.forEach((rowObj, rIdx) => {
        const z = -7.8 + rIdx * 1.25;
        const yBase = rIdx * 0.34;

        // Tiered riser covered in woven geometric diamond carpet + bright walkway LED strip for every row
        const step = new THREE.Mesh(
          new THREE.BoxGeometry(17.4, 0.34, 1.24),
          stepCarpetMat
        );
        step.position.set(0, yBase + 0.14, z);
        seatGroup.add(step);

        // Front riser edge walkway LED (for walking safely along every seat row)
        const stepLed = new THREE.Mesh(new THREE.BoxGeometry(17.4, 0.038, 0.055), stepLedMat);
        stepLed.position.set(0, yBase + 0.312, z - 0.61);
        seatGroup.add(stepLed);

        // Recessed floor-level walkway LED strip along the front walk path of each row
        const walkLed = new THREE.Mesh(new THREE.BoxGeometry(17.4, 0.02, 0.04), stepLedMat);
        walkLed.position.set(0, yBase + 0.315, z - 0.48);
        seatGroup.add(walkLed);

        // Intermediate carpeted stair treads + glowing nosings in center & side aisles
        [-8.2, 0.0, 8.2].forEach(ax => {
          const midStep = new THREE.Mesh(new THREE.BoxGeometry(1.05, 0.17, 0.62), stairCarpetMat);
          midStep.position.set(ax, yBase + 0.06, z - 0.92);
          seatGroup.add(midStep);

          const midLed = new THREE.Mesh(new THREE.BoxGeometry(1.05, 0.03, 0.045), stepLedMat);
          midLed.position.set(ax, yBase + 0.148, z - 1.22);
          seatGroup.add(midLed);
        });

        const seats = rowObj.seats || [];
        const count = seats.length;
        const hasAisle = count >= 14;
        seats.forEach((s, cIdx) => {
          const aisleShift = hasAisle ? (cIdx < count / 2 ? -0.48 : 0.48) : 0;
          const x = (cIdx - (count - 1) / 2) * 0.78 + aisleShift;
          const matKey = s.isBooked
            ? 'booked'
            : (s.isSelected ? 'selected' : (s.isBest ? 'best' : (s.type || 'standard')));
          const color = colors[matKey] || colors.standard;
          const leatherMat = getSeatMat(matKey, color, s.isSelected, s.isBest, s.isBooked);

          const sy = yBase + 0.42;

          // Instanced pedestal base
          _dummy.position.set(x, sy - 0.05, z + 0.04);
          _dummy.rotation.set(0, 0, 0);
          _dummy.updateMatrix();
          baseInst.setMatrixAt(seatIdx, _dummy.matrix);

          // Instanced left & right armrests + cup holders
          [-0.30, 0.30].forEach((ax, aIdx) => {
            const instI = seatIdx * 2 + aIdx;
            _dummy.position.set(x + ax, sy + 0.23, z + 0.01);
            _dummy.rotation.set(Math.PI / 2, 0, 0);
            _dummy.updateMatrix();
            armInst.setMatrixAt(instI, _dummy.matrix);

            _dummy.position.set(x + ax, sy + 0.24, z - 0.19);
            _dummy.rotation.set(0, 0, 0);
            _dummy.updateMatrix();
            cupInst.setMatrixAt(instI, _dummy.matrix);
          });
          seatIdx++;

          const holder = new THREE.Group();
          holder.position.set(x, sy, z);

          // Open, unfolded horizontal seat cushion extending forward ready to sit
          const cushion = new THREE.Mesh(cushionGeo, leatherMat);
          cushion.rotation.x = Math.PI / 2 - 0.05;
          cushion.position.set(0, 0.075, -0.08);
          holder.add(cushion);

          // Reclined sculpted backrest + contoured side bolsters + plush headrest
          const backGroup = new THREE.Group();
          backGroup.position.set(0, 0.39, 0.22);
          backGroup.rotation.x = 0.15;

          const back = new THREE.Mesh(backGeo, leatherMat);
          backGroup.add(back);

          [-0.24, 0.24].forEach(bx => {
            const bolster = new THREE.Mesh(bolsterGeo, leatherMat);
            bolster.position.set(bx, 0.0, -0.04);
            backGroup.add(bolster);
          });

          const headrest = new THREE.Mesh(headrestGeo, leatherMat);
          headrest.position.set(0, 0.34, -0.02);
          headrest.rotation.x = -0.10;
          backGroup.add(headrest);

          holder.add(backGroup);

          cushion.userData = { code: s.code, isBooked: s.isBooked };
          back.userData = { code: s.code, isBooked: s.isBooked };
          headrest.userData = { code: s.code, isBooked: s.isBooked };
          seatMeshes.push(cushion, back, headrest);
          seatPosMap[s.code] = new THREE.Vector3(x, yBase + 1.24, z - 0.12);

          seatGroup.add(holder);
        });
      });

      baseInst.instanceMatrix.needsUpdate = true;
      armInst.instanceMatrix.needsUpdate = true;
      cupInst.instanceMatrix.needsUpdate = true;
      seatGroup.add(baseInst, armInst, cupInst);
    };

    // Camera state: Full 360° rotation inside the hall!
    let mode = 'overview';
    let orbitYaw = 0.0;
    let orbitPitch = 0.30;
    let povYaw = 0.0;
    let povPitch = 0.06;
    let targetCamPos = new THREE.Vector3(0, 7.8, 10.5);
    let targetLookAt = new THREE.Vector3(0, 4.4, -3.5);

    function applyOverview() {
      // Elliptical orbit inside the hall bounds (walls at +-10.4, front -15, back +13)
      const cx = Math.sin(orbitYaw) * 8.2;
      const cy = Math.max(3.6, Math.min(10.8, 6.2 + Math.sin(orbitPitch) * 4.5));
      const cz = Math.cos(orbitYaw) * 9.8 + 0.5;
      targetCamPos.set(cx, cy, cz);
      targetLookAt.set(0, 4.4, -2.5);
    }

    function applyPov(pos) {
      targetCamPos.copy(pos);
      // Full 360° head-turn from the selected seat
      targetLookAt.set(
        pos.x - Math.sin(povYaw) * 14,
        pos.y + Math.sin(povPitch) * 10 + 1.4,
        pos.z - Math.cos(povYaw) * 14
      );
    }

    let activePovPos = null;
    window.setOverviewCamera = function() {
      mode = 'overview';
      activePovPos = null;
      applyOverview();
    };

    window.sitInSeat = function(code) {
      const pos = seatPosMap[code];
      if (!pos) return;
      mode = 'pov';
      activePovPos = pos.clone();
      povYaw = 0.0;
      povPitch = 0.06;
      applyPov(activePovPos);
      if (window.FlutterBridge) {
        window.FlutterBridge.postMessage(JSON.stringify({ type: 'povChanged', code }));
      }
    };

    applyOverview();
    camera.position.copy(targetCamPos);

    // Touch + Pointer orbit & tap raycasting (explicit touch events for smooth Android WebView drag)
    let dragging = false, downX = 0, downY = 0, lastX = 0, lastY = 0, moved = false;
    const raycaster = new THREE.Raycaster();
    const pointer = new THREE.Vector2();

    function handleStart(cx, cy) {
      dragging = true;
      moved = false;
      downX = lastX = cx;
      downY = lastY = cy;
    }

    function handleMove(cx, cy) {
      if (!dragging) return;
      const dx = cx - lastX;
      const dy = cy - lastY;
      if (Math.hypot(cx - downX, cy - downY) > 6) moved = true;
      lastX = cx;
      lastY = cy;

      if (mode === 'overview') {
        orbitYaw -= dx * 0.009;
        orbitPitch = Math.max(-0.2, Math.min(0.95, orbitPitch + dy * 0.006));
        applyOverview();
      } else if (activePovPos) {
        povYaw += dx * 0.006;
        povPitch = Math.max(-0.45, Math.min(0.55, povPitch + dy * 0.005));
        applyPov(activePovPos);
      }
    }

    function handleEnd(cx, cy) {
      dragging = false;
      if (moved) return;
      pointer.x = (cx / window.innerWidth) * 2 - 1;
      pointer.y = -(cy / window.innerHeight) * 2 + 1;
      raycaster.setFromCamera(pointer, camera);
      const hits = raycaster.intersectObjects(seatMeshes);
      if (hits.length > 0) {
        const u = hits[0].object.userData;
        if (u && !u.isBooked && u.code) {
          if (window.FlutterBridge) {
            window.FlutterBridge.postMessage(JSON.stringify({ type: 'toggleSeat', code: u.code }));
          }
          window.sitInSeat(u.code);
        }
      }
    }

    const dom = renderer.domElement;
    dom.addEventListener('touchstart', (e) => {
      if (e.touches.length === 1) {
        e.preventDefault();
        handleStart(e.touches[0].clientX, e.touches[0].clientY);
      }
    }, { passive: false });
    dom.addEventListener('touchmove', (e) => {
      if (e.touches.length === 1) {
        e.preventDefault();
        handleMove(e.touches[0].clientX, e.touches[0].clientY);
      }
    }, { passive: false });
    dom.addEventListener('touchend', (e) => {
      if (e.changedTouches.length >= 1) {
        e.preventDefault();
        handleEnd(e.changedTouches[0].clientX, e.changedTouches[0].clientY);
      }
    }, { passive: false });

    dom.addEventListener('pointerdown', (e) => { if (e.pointerType === 'mouse') handleStart(e.clientX, e.clientY); });
    dom.addEventListener('pointermove', (e) => { if (e.pointerType === 'mouse') handleMove(e.clientX, e.clientY); });
    dom.addEventListener('pointerup',   (e) => { if (e.pointerType === 'mouse') handleEnd(e.clientX, e.clientY); });

    // Offscreen 1x1 sampler to extract real-time average color from playing video/trailer
    const sampleCanvas = document.createElement('canvas');
    sampleCanvas.width = 2;
    sampleCanvas.height = 2;
    const sctx = sampleCanvas.getContext('2d');
    const vidEl = document.getElementById('trailer-video');
    let frameCount = 0;

    const curLook = new THREE.Vector3(0, 4.4, -3.5);
    function animate(now) {
      requestAnimationFrame(animate);
      camera.position.lerp(targetCamPos, 0.18);
      curLook.lerp(targetLookAt, 0.18);
      camera.lookAt(curLook);

      frameCount++;
      // Sample video/canvas color every 10 frames to avoid GPU readback stalls
      if (frameCount % 10 === 0 && sctx) {
        try {
          if (MP4_URL && vidEl && vidEl.readyState >= 2) {
            sctx.drawImage(vidEl, 0, 0, 2, 2);
          } else if (!MP4_URL) {
            sctx.drawImage(canvasTex, 0, 0, 2, 2);
          }
          const px = sctx.getImageData(0, 0, 1, 1).data;
          const r = px[0] / 255, g = px[1] / 255, b = px[2] / 255;
          screenGlow.color.setRGB(Math.min(1, r * 1.3 + 0.12), Math.min(1, g * 1.3 + 0.08), Math.min(1, b * 1.3 + 0.08));
          screenBounce.color.copy(screenGlow.color);
        } catch (_) {}
      }

      if (!MP4_URL && frameCount % 3 === 0) {
        const t = now * 0.001;
        const g = tctx.createLinearGradient(0, 0, 1024, 512);
        g.addColorStop(0, '#1e0814');
        g.addColorStop(0.5, '#091a2e');
        g.addColorStop(1, '#2a0c08');
        tctx.fillStyle = g;
        tctx.fillRect(0, 0, 1024, 512);

        // Full-screen moving cinema spotlight sweep
        const sx = 512 + Math.sin(t * 1.1) * 380;
        const rad = tctx.createRadialGradient(sx, 256, 30, sx, 256, 460);
        rad.addColorStop(0, 'rgba(255,90,40,0.42)');
        rad.addColorStop(0.5, 'rgba(0,240,255,0.22)');
        rad.addColorStop(1, 'rgba(0,0,0,0)');
        tctx.fillStyle = rad;
        tctx.fillRect(0, 0, 1024, 512);

        tctx.fillStyle = '#00F0FF';
        tctx.font = 'bold 30px sans-serif';
        tctx.textAlign = 'center';
        tctx.fillText('NOW PLAYING TRAILER · 70MM DOLBY', 512, 185);

        tctx.fillStyle = '#FFFFFF';
        tctx.font = '900 72px sans-serif';
        tctx.fillText(MOVIE_TITLE.toUpperCase(), 512, 275);

        tctx.fillStyle = 'rgba(255,255,255,0.72)';
        tctx.font = '600 24px sans-serif';
        tctx.fillText('TAP ANY SEAT TO PREVIEW VIEWING ANGLE', 512, 345);

        screenTexture.needsUpdate = true;
      }

      renderer.render(scene, camera);
    }
    requestAnimationFrame(animate);

    window.addEventListener('resize', () => {
      camera.aspect = window.innerWidth / window.innerHeight;
      camera.updateProjectionMatrix();
      renderer.setSize(window.innerWidth, window.innerHeight);
    });
  </script>
</body>
</html>
''';
  }
}
