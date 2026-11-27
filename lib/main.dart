import 'package:audio_service/audio_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:signals_flutter/signals_flutter.dart';

import 'audio_handler.dart';
import 'server.dart';
import 'stores/audio_store.dart';
import 'stores/satellite_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final audioHandler = await AudioService.init(
    builder: () => SatelliteAudioHandler(),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'so.bruno.satellite.playback',
      androidNotificationChannelName: 'Satellite Playback',
      androidNotificationIcon: 'drawable/ic_satellite',
      androidNotificationOngoing: false,
      androidStopForegroundOnPause: false,
    ),
  );

  final audioStore = AudioStore();
  audioStore.setPlayer(audioHandler.player);
  audioStore.setAudioHandler(audioHandler);

  await SatelliteStore().init();
  await audioStore.init();
  await SatelliteServer().start();

  runApp(const SatelliteApp());
}

class SatelliteApp extends StatelessWidget {
  const SatelliteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Satellite',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Victor Mono',
        colorScheme: const ColorScheme.dark(
          primary: Colors.white,
          onPrimary: Colors.black,
          surface: Colors.black,
          onSurface: Colors.white,
        ),
        scaffoldBackgroundColor: Colors.black,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontFamily: 'Victor Mono',
            color: Colors.white,
            fontSize: 16,
            fontWeight: FontWeight.w300,
            letterSpacing: 4,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black,
            shape:
                const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            shape:
                const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            shape:
                const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFF080808),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Color(0xFF555555))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Color(0xFF555555))),
          focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.white)),
          errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.white)),
          focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.zero,
              borderSide: BorderSide(color: Colors.white)),
        ),
      ),
      home: const MainScreen(),
    );
  }
}

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final satelliteStore = SatelliteStore();
    final audioStore = AudioStore();
    final server = SatelliteServer();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'SATELLITE',
          style: TextStyle(fontWeight: FontWeight.w300, letterSpacing: 4),
        ),
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: SignalBuilder(builder: (context) {
          final audioState = audioStore.state.value;
          final hasPermissions = satelliteStore.hasPermissions.value;
          final addresses = server.addresses.value;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20),
              _StatusPanel(
                label: 'STATUS',
                value: audioState.isPlaying ? 'PLAYING' : 'PAUSED',
                active: audioState.isPlaying,
                connected: server.isRunning.value,
              ),
              const SizedBox(height: 18),
              _Panel(
                title: 'SOUND TRACK',
                child: Row(
                  children: [
                    Expanded(
                      child: _TrackButton(
                        label: 'WHITE NOISE',
                        isSelected:
                            audioState.selectedTrack == AudioTrack.whiteNoise,
                        onTap: () => audioStore.setTrack(AudioTrack.whiteNoise),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TrackButton(
                        label: 'RAIN',
                        isSelected: audioState.selectedTrack == AudioTrack.rain,
                        onTap: () => audioStore.setTrack(AudioTrack.rain),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _Panel(
                title: 'VOLUME ${(audioState.volume * 100).round()}%',
                child: SliderTheme(
                  data: SliderTheme.of(context).copyWith(
                    trackHeight: 2,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: const Color(0xFF444444),
                    thumbColor: Colors.white,
                    overlayColor: Colors.white10,
                    valueIndicatorColor: Colors.white,
                    valueIndicatorTextStyle: const TextStyle(
                      color: Colors.black,
                      fontFamily: 'Victor Mono',
                    ),
                  ),
                  child: Slider(
                    value: audioState.volume,
                    min: 0,
                    max: 1,
                    divisions: 20,
                    label: '${(audioState.volume * 100).round()}%',
                    onChanged: audioStore.setVolume,
                  ),
                ),
              ),
              const Spacer(),
              SizedBox(
                height: 56,
                child: audioState.isPlaying
                    ? OutlinedButton(
                        onPressed: audioStore.toggle,
                        child: const Text('PAUSE'),
                      )
                    : ElevatedButton(
                        onPressed: audioStore.toggle,
                        child: const Text(
                          'PLAY',
                          style: TextStyle(
                            letterSpacing: 2,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
              if (!hasPermissions) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration:
                      BoxDecoration(border: Border.all(color: Colors.white)),
                  child: const Column(
                    children: [
                      Text(
                        'BACKGROUND PERMISSIONS REQUIRED',
                        style: TextStyle(fontSize: 12, letterSpacing: 2),
                      ),
                      SizedBox(height: 16),
                      Text(
                        'Go to Android Settings > Apps > Satellite > Battery > Allow background activity',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: satelliteStore.requestPermissions,
                  child: const Text(
                    'REQUEST PERMISSIONS',
                    style: TextStyle(letterSpacing: 2),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              GestureDetector(
                onTap: server.refreshAddresses,
                child: Text(
                  addresses.isEmpty ? 'NO NETWORK' : addresses.join('\n'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    letterSpacing: 1,
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],
          );
        }),
      ),
    );
  }
}

class _TrackButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TrackButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected ? Colors.white : Colors.grey,
            width: isSelected ? 2 : 1,
          ),
          color: isSelected ? Colors.white : Colors.transparent,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            letterSpacing: 2,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
            color: isSelected ? Colors.black : Colors.white,
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  final String title;
  final Widget child;

  const _Panel({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF050505),
        border: Border.all(color: const Color(0xFF333333)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Text(
              title,
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 11,
                letterSpacing: 2,
              ),
            ),
          ),
          Container(height: 1, color: const Color(0xFF222222)),
          Padding(padding: const EdgeInsets.all(14), child: child),
        ],
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  final String label;
  final String value;
  final bool active;
  final bool connected;

  const _StatusPanel({
    required this.label,
    required this.value,
    required this.active,
    required this.connected,
  });

  @override
  Widget build(BuildContext context) {
    return _Panel(
      title: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                color: connected ? Colors.white : const Color(0xFF555555),
              ),
              const SizedBox(width: 10),
              Text(
                connected ? 'SERVER ONLINE' : 'SERVER OFFLINE',
                style: const TextStyle(
                  color: Colors.grey,
                  fontSize: 11,
                  letterSpacing: 1.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            value,
            style: TextStyle(
              fontSize: value.length > 14 ? 24 : 34,
              fontWeight: FontWeight.w700,
              letterSpacing: active ? 4 : 2,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
