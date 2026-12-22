import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:pocket_forge/models/sprite_asset.dart';

/// Plays both imported audio files (WAV/MP3/OGG) and procedurally synthesized 8-bit SFX.
class RetroAudioService {
  AudioPlayer? _sfxPlayer;
  AudioPlayer? _bgmPlayer;
  final Map<String, Uint8List> _synthCache = {};
  bool enabled = true;

  Future<void> playSfx(AudioAsset? asset) async {
    if (!enabled || asset == null) return;
    try {
      final bytes = _resolveBytes(asset);
      if (bytes == null) return;
      final player = _sfxPlayer ??= AudioPlayer();
      await player.stop();
      await player.play(BytesSource(bytes));
    } catch (_) {
      // Ignore audio errors in headless test environments.
    }
  }

  Future<void> playMusic(AudioAsset? asset, {bool stop = false}) async {
    if (!enabled) return;
    try {
      await _bgmPlayer?.stop();
      if (stop || asset == null) return;
      final bytes = _resolveBytes(asset);
      if (bytes == null) return;
      final player = _bgmPlayer ??= AudioPlayer();
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(BytesSource(bytes));
    } catch (_) {
      // Ignore audio errors in headless test environments.
    }
  }

  Future<void> stopAll() async {
    try {
      await _sfxPlayer?.stop();
      await _bgmPlayer?.stop();
    } catch (_) {}
  }

  void dispose() {
    try {
      _sfxPlayer?.dispose();
      _bgmPlayer?.dispose();
    } catch (_) {}
  }

  Uint8List? _resolveBytes(AudioAsset asset) {
    if (asset.isImported) {
      return base64Decode(asset.fileBase64!);
    }
    if (asset.builtinPreset != null) {
      return _synthCache.putIfAbsent(
        asset.builtinPreset!,
        () => synthesizePresetWav(asset.builtinPreset!),
      );
    }
    return null;
  }

  /// Generates a lightweight 16-bit mono PCM WAV for built-in retro chiptune presets.
  static Uint8List synthesizePresetWav(String preset) {
    const sampleRate = 22050;
    double duration = 0.16;
    switch (preset) {
      case 'coin':
        duration = 0.22;
        break;
      case 'jump':
        duration = 0.18;
        break;
      case 'talk':
        duration = 0.07;
        break;
      case 'shoot':
        duration = 0.14;
        break;
      case 'hit':
        duration = 0.18;
        break;
      case 'door':
        duration = 0.28;
        break;
      case 'win':
        duration = 0.42;
        break;
      case 'select':
        duration = 0.08;
        break;
    }

    final sampleCount = (sampleRate * duration).round();
    final samples = Int16List(sampleCount);
    final rng = Random(42);
    double phase = 0.0;

    for (int i = 0; i < sampleCount; i++) {
      final progress = i / sampleCount;
      final env = (1.0 - progress).clamp(0.0, 1.0);
      double freq = 440.0;
      double raw = 0.0;

      switch (preset) {
        case 'coin':
          freq = progress < 0.35 ? 987.77 : 1318.51; // B5 -> E6
          phase += 2 * pi * freq / sampleRate;
          raw = sin(phase) >= 0 ? 1.0 : -1.0;
          break;
        case 'jump':
          freq = 220.0 + progress * 480.0;
          phase += 2 * pi * freq / sampleRate;
          raw = sin(phase) >= 0 ? 0.9 : -0.9;
          break;
        case 'talk':
          freq = 520.0 + (i % 500 < 250 ? 60.0 : -40.0);
          phase += 2 * pi * freq / sampleRate;
          raw = sin(phase) >= 0 ? 0.6 : -0.6;
          break;
        case 'shoot':
          freq = 860.0 * (1.0 - progress * 0.72);
          phase += 2 * pi * freq / sampleRate;
          raw = (sin(phase) >= 0 ? 0.7 : -0.7) + (rng.nextDouble() * 0.4 - 0.2);
          break;
        case 'hit':
          freq = 160.0 * (1.0 - progress * 0.6);
          phase += 2 * pi * freq / sampleRate;
          raw = (rng.nextDouble() * 2 - 1) * 0.65 + (sin(phase) >= 0 ? 0.35 : -0.35);
          break;
        case 'door':
          freq = 330.0 + (progress > 0.5 ? 220.0 : 0.0);
          phase += 2 * pi * freq / sampleRate;
          raw = (2.0 / pi) * asin(sin(phase)); // triangle wave
          break;
        case 'win':
          const notes = [523.25, 659.25, 783.99, 1046.50]; // C5 E5 G5 C6
          final idx = (progress * notes.length).floor().clamp(0, notes.length - 1);
          freq = notes[idx];
          phase += 2 * pi * freq / sampleRate;
          raw = sin(phase) >= 0 ? 0.85 : -0.85;
          break;
        default: // select
          freq = 720.0;
          phase += 2 * pi * freq / sampleRate;
          raw = sin(phase) >= 0 ? 0.7 : -0.7;
          break;
      }

      final amp = (raw * env * 0.35 * 32767).round().clamp(-32767, 32767);
      samples[i] = amp;
    }

    return _encodePcm16Wav(samples, sampleRate);
  }

  static Uint8List _encodePcm16Wav(Int16List samples, int sampleRate) {
    final dataSize = samples.length * 2;
    final byteData = ByteData(44 + dataSize);

    void writeStr(int offset, String s) {
      for (int i = 0; i < s.length; i++) {
        byteData.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    byteData.setUint32(4, 36 + dataSize, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    byteData.setUint32(16, 16, Endian.little); // PCM header size
    byteData.setUint16(20, 1, Endian.little);  // PCM format
    byteData.setUint16(22, 1, Endian.little);  // mono
    byteData.setUint32(24, sampleRate, Endian.little);
    byteData.setUint32(28, sampleRate * 2, Endian.little);
    byteData.setUint16(32, 2, Endian.little);
    byteData.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    byteData.setUint32(40, dataSize, Endian.little);

    for (int i = 0; i < samples.length; i++) {
      byteData.setInt16(44 + i * 2, samples[i], Endian.little);
    }
    return byteData.buffer.asUint8List();
  }
}
