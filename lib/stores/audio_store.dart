import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signals_flutter/signals_flutter.dart';

import '../audio_handler.dart';

enum AudioTrack { whiteNoise, rain }

extension AudioTrackExtension on AudioTrack {
  String get displayName {
    switch (this) {
      case AudioTrack.whiteNoise:
        return 'White Noise';
      case AudioTrack.rain:
        return 'Rain';
    }
  }

  String get assetPath {
    switch (this) {
      case AudioTrack.whiteNoise:
        return 'assets/white_noise.wav';
      case AudioTrack.rain:
        return 'assets/rain.mp3';
    }
  }
}

class AudioState {
  final bool isPlaying;
  final AudioTrack selectedTrack;
  final double volume;

  const AudioState({
    this.isPlaying = false,
    this.selectedTrack = AudioTrack.whiteNoise,
    this.volume = 1.0,
  });

  AudioState copyWith({
    bool? isPlaying,
    AudioTrack? selectedTrack,
    double? volume,
  }) {
    return AudioState(
      isPlaying: isPlaying ?? this.isPlaying,
      selectedTrack: selectedTrack ?? this.selectedTrack,
      volume: volume ?? this.volume,
    );
  }

  Map<String, dynamic> toJson() => {
        'state': isPlaying ? 'Playing' : 'Paused',
        'volume': volume,
        'track': selectedTrack.name,
      };
}

class AudioStore {
  static final AudioStore _instance = AudioStore._internal();
  factory AudioStore() => _instance;
  AudioStore._internal();

  AudioPlayer? _player;
  SatelliteAudioHandler? _audioHandler;
  bool _assetLoaded = false;
  static const _deviceVolumeChannel = MethodChannel(
    'so.bruno.satellite/device_volume',
  );

  final Signal<AudioState> state = signal(const AudioState());

  void setAudioHandler(SatelliteAudioHandler handler) {
    _audioHandler = handler;
  }

  void setPlayer(AudioPlayer player) {
    _player = player;
    _player!.playerStateStream.listen((playerState) {
      state.value = state.value.copyWith(isPlaying: playerState.playing);
    });
  }

  Future<void> init() async {
    await _loadSelectedTrack();
    await refreshVolume();
  }

  Future<void> refreshVolume() async {
    try {
      final volume = await _deviceVolumeChannel.invokeMethod<double>(
        'getMusicVolume',
      );
      state.value = state.value.copyWith(volume: volume ?? 1.0);
    } catch (_) {
      state.value = state.value.copyWith(volume: 1.0);
    }
  }

  Future<void> _loadSelectedTrack() async {
    final prefs = await SharedPreferences.getInstance();
    final trackName = prefs.getString('selected_track') ?? 'whiteNoise';
    final track = AudioTrack.values.firstWhere(
      (t) => t.name == trackName,
      orElse: () => AudioTrack.whiteNoise,
    );
    state.value = state.value.copyWith(selectedTrack: track);
    _audioHandler?.setTrack(track.assetPath, track.displayName);
  }

  Future<void> setTrack(AudioTrack track) async {
    if (track == state.value.selectedTrack) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_track', track.name);
    state.value = state.value.copyWith(selectedTrack: track);
    _audioHandler?.setTrack(track.assetPath, track.displayName);

    final wasPlaying = state.value.isPlaying;
    if (_assetLoaded) {
      _assetLoaded = false;
      await _player?.stop();
    }
    if (wasPlaying) await play();
  }

  Future<void> setVolume(double volume) async {
    final next = volume.clamp(0.0, 1.0).toDouble();
    try {
      final actual = await _deviceVolumeChannel.invokeMethod<double>(
        'setMusicVolume',
        {'volume': next},
      );
      state.value = state.value.copyWith(volume: actual ?? next);
    } catch (_) {
      state.value = state.value.copyWith(volume: next);
    }
  }

  Future<void> setPlaying(bool playing) => playing ? play() : pause();

  Future<void> toggle() => setPlaying(!state.value.isPlaying);

  Future<void> play() async {
    if (!_assetLoaded) {
      await _player?.setAsset(state.value.selectedTrack.assetPath);
      await _player?.setLoopMode(LoopMode.one);
      _assetLoaded = true;
    }
    await _player?.play();
  }

  Future<void> pause() async {
    await _player?.pause();
  }
}
