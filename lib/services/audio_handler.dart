// lib/services/audio_handler.dart
import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audio_service/audio_service.dart';
import 'package:just_audio/just_audio.dart';
import 'package:rxdart/rxdart.dart';

/// Müzik çalar işlemlerini ve bildirim yönetimini sağlayan Handler sınıfı.
class MyAudioHandler extends BaseAudioHandler {
  final _primaryEqualizer = AndroidEqualizer();
  final _primaryLoudnessEnhancer = AndroidLoudnessEnhancer();
  final _secondaryEqualizer = AndroidEqualizer();
  final _secondaryLoudnessEnhancer = AndroidLoudnessEnhancer();
  late final _primaryPlayer = _createPlayer(
    _primaryEqualizer,
    _primaryLoudnessEnhancer,
  );
  late final _secondaryPlayer = _createPlayer(
    _secondaryEqualizer,
    _secondaryLoudnessEnhancer,
  );
  late AudioPlayer _activePlayer = _primaryPlayer;
  late AudioPlayer _standbyPlayer = _secondaryPlayer;
  final BehaviorSubject<AudioPlayer> _activePlayerSubject =
      BehaviorSubject<AudioPlayer>();
  StreamSubscription<PlaybackState>? _activePlaybackSubscription;
  bool _isCrossfadeInProgress = false;
  int _crossfadeGeneration = 0;
  String? _standbySourceUri;
  String? _standbyMediaItemId;
  bool _equalizerEnabled = false;
  List<double> _equalizerValues = const [];
  bool _normalizationEnabled = false;
  double _normalizationGainDb = 3;

  MyAudioHandler() {
    _activePlayerSubject.add(_activePlayer);
    _bindActivePlayer();
  }

  AudioPlayer _createPlayer(
    AndroidEqualizer equalizer,
    AndroidLoudnessEnhancer loudnessEnhancer,
  ) {
    return AudioPlayer(
      audioPipeline: AudioPipeline(
        androidAudioEffects:
            Platform.isAndroid ? [loudnessEnhancer, equalizer] : const [],
      ),
    );
  }

  // SongProvider'ın bu oynatıcıya erişmesi gerekebilir (PlayerPage uyumluluğu için)
  AudioPlayer get audioPlayer => _activePlayer;
  Stream<AudioPlayer> get activePlayerStream => _activePlayerSubject.stream;
  bool get isCrossfadeInProgress => _isCrossfadeInProgress;

  AndroidEqualizer get activeEqualizer =>
      identical(_activePlayer, _primaryPlayer)
          ? _primaryEqualizer
          : _secondaryEqualizer;
  AndroidLoudnessEnhancer get activeLoudnessEnhancer =>
      identical(_activePlayer, _primaryPlayer)
          ? _primaryLoudnessEnhancer
          : _secondaryLoudnessEnhancer;

  List<AndroidEqualizer> get equalizers => [
        _primaryEqualizer,
        _secondaryEqualizer,
      ];
  List<AndroidLoudnessEnhancer> get loudnessEnhancers => [
        _primaryLoudnessEnhancer,
        _secondaryLoudnessEnhancer,
      ];

  Future<void> configureAudioEffects({
    required bool equalizerEnabled,
    required List<double> equalizerValues,
    required bool normalizationEnabled,
    required double normalizationGainDb,
  }) async {
    _equalizerEnabled = equalizerEnabled;
    _equalizerValues = List<double>.from(equalizerValues);
    _normalizationEnabled = normalizationEnabled;
    _normalizationGainDb = normalizationGainDb;
    if (!Platform.isAndroid) return;

    await Future.wait([
      for (final equalizer in equalizers)
        equalizer.setEnabled(equalizerEnabled),
      for (final enhancer in loudnessEnhancers)
        enhancer.setEnabled(normalizationEnabled),
    ]);

    for (final enhancer in loudnessEnhancers) {
      await enhancer.setTargetGain(normalizationGainDb);
    }

    await _applyAudioEffectsToPlayer(_activePlayer);
    if (_standbySourceUri != null) {
      await _applyAudioEffectsToPlayer(_standbyPlayer);
    }
  }

  Future<void> _applyAudioEffectsToPlayer(AudioPlayer player) async {
    if (!Platform.isAndroid || player.processingState == ProcessingState.idle) {
      return;
    }

    final equalizer = identical(player, _primaryPlayer)
        ? _primaryEqualizer
        : _secondaryEqualizer;
    final enhancer = identical(player, _primaryPlayer)
        ? _primaryLoudnessEnhancer
        : _secondaryLoudnessEnhancer;

    await Future.wait([
      equalizer.setEnabled(_equalizerEnabled),
      enhancer.setEnabled(_normalizationEnabled),
      enhancer.setTargetGain(_normalizationGainDb),
    ]);

    final parameters = await equalizer.parameters;
    if (_equalizerValues.isEmpty || parameters.bands.isEmpty) return;

    for (var index = 0; index < parameters.bands.length; index++) {
      final sourcePosition = parameters.bands.length == 1
          ? 0.0
          : index *
              (_equalizerValues.length - 1) /
              (parameters.bands.length - 1);
      final lowerIndex = sourcePosition.floor();
      final upperIndex = math.min(lowerIndex + 1, _equalizerValues.length - 1);
      final fraction = sourcePosition - lowerIndex;
      final gain = _equalizerValues[lowerIndex] * (1 - fraction) +
          _equalizerValues[upperIndex] * fraction;
      await parameters.bands[index].setGain(
        gain.clamp(parameters.minDecibels, parameters.maxDecibels).toDouble(),
      );
    }
  }

  // Sonraki ve Önceki şarkı isteklerini Provider'a iletmek için stream'ler
  final BehaviorSubject<void> _skipNextSubject = BehaviorSubject<void>();
  final BehaviorSubject<void> _skipPrevSubject = BehaviorSubject<void>();

  Stream<void> get skipNextStream => _skipNextSubject.stream;
  Stream<void> get skipPrevStream => _skipPrevSubject.stream;

  Future<void> _bindActivePlayer() async {
    await _activePlaybackSubscription?.cancel();
    final player = _activePlayer;
    _activePlaybackSubscription = player.playbackEventStream
        .map((event) => _transformEvent(player, event))
        .listen(playbackState.add, onError: playbackState.addError);
  }

  /// just_audio olaylarını audio_service PlaybackState'ine dönüştürür
  PlaybackState _transformEvent(AudioPlayer player, PlaybackEvent event) {
    return PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (player.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        MediaControl.stop,
      ],
      systemActions: const {
        MediaAction.seek,
        MediaAction.seekForward,
        MediaAction.seekBackward,
        MediaAction.skipToNext,
        MediaAction.skipToPrevious,
        MediaAction.stop,
      },
      // Kompakt görünümde (küçük bildirim) hangi butonların görüneceği.
      // [0, 1, 2] -> Önceki, Oynat/Duraklat, Sonraki butonlarını gösterir.
      // Stop butonu (3. indeks) sadece genişletilmiş bildirimde görünür.
      androidCompactActionIndices: const [0, 1, 2],
      processingState: const {
        ProcessingState.idle: AudioProcessingState.idle,
        ProcessingState.loading: AudioProcessingState.loading,
        ProcessingState.buffering: AudioProcessingState.buffering,
        ProcessingState.ready: AudioProcessingState.ready,
        ProcessingState.completed: AudioProcessingState.completed,
      }[player.processingState]!,
      playing: player.playing,
      updatePosition: player.position,
      bufferedPosition: player.bufferedPosition,
      speed: player.speed,
      queueIndex: event.currentIndex,
    );
  }

  Future<void> _setSource(MediaItem item, String uri) async {
    await _setSourceOn(_activePlayer, item, uri);
  }

  Future<void> _setSourceOn(
    AudioPlayer player,
    MediaItem item,
    String uri, {
    bool publishMediaItem = true,
  }) async {
    if (publishMediaItem) mediaItem.add(item);
    try {
      Uri audioUri;
      Map<String, String>? headers;

      if (uri.startsWith('http')) {
        audioUri = Uri.parse(uri);

        // URL zaten youtube_explode tarafından imzalandığı için özel header eklemek
        // imza uyuşmazlığına (403 Forbidden) sebep olur. Bu yüzden null bırakıyoruz.
        headers = null;
      } else {
        audioUri = Uri.file(uri);
      }
      final audioSource = AudioSource.uri(audioUri, headers: headers);
      final mimeType = audioUri.queryParameters['mime']?.toLowerCase();
      final isMp4 = audioUri.path.toLowerCase().endsWith('.mp4') ||
          (mimeType?.contains('mp4') ?? false);
      final trackDuration = item.duration;
      final source = Platform.isIOS &&
              isMp4 &&
              trackDuration != null &&
              trackDuration.inMilliseconds > 0
          ? ClippingAudioSource(child: audioSource, end: trackDuration)
          : audioSource;

      await player.setAudioSource(source);
      await _applyAudioEffectsToPlayer(player);
    } catch (e) {
      print("Oynatma hatası: $e");
      rethrow; // Hatayı SongProvider'a ilet
    }
  }

  /// Yeni bir şarkı çalmak için çağrılır
  Future<void> playSong(MediaItem item, String uri) async {
    await _setSource(item, uri);
    play();
  }

  /// Şarkıyı çalmadan hazırlar (Uygulama açılışında devam etmek için)
  Future<void> prepareSong(MediaItem item, String uri) async {
    await _setSource(item, uri);
  }

  Future<void> prepareStandby(MediaItem item, String uri) async {
    if (_isCrossfadeInProgress ||
        (_standbySourceUri == uri && _standbyMediaItemId == item.id)) {
      return;
    }
    await _standbyPlayer.stop();
    await _setSourceOn(
      _standbyPlayer,
      item,
      uri,
      publishMediaItem: false,
    );
    _standbySourceUri = uri;
    _standbyMediaItemId = item.id;
  }

  @override
  Future<void> play() async {
    if (_isCrossfadeInProgress) {
      await Future.wait([_activePlayer.play(), _standbyPlayer.play()]);
    } else {
      await _activePlayer.play();
    }
  }

  @override
  Future<void> pause() async {
    if (_isCrossfadeInProgress) {
      await Future.wait([_activePlayer.pause(), _standbyPlayer.pause()]);
    } else {
      await _activePlayer.pause();
    }
  }

  @override
  Future<void> seek(Duration position) => _activePlayer.seek(position);

  Future<void> crossfadeTo(
    MediaItem item,
    String uri,
    Duration duration,
  ) async {
    if (_isCrossfadeInProgress) {
      throw StateError('A crossfade is already in progress.');
    }

    final generation = ++_crossfadeGeneration;
    final outgoing = _activePlayer;
    final incoming = _standbyPlayer;
    _isCrossfadeInProgress = true;

    try {
      if (_standbySourceUri != uri || _standbyMediaItemId != item.id) {
        await incoming.stop();
        await _setSourceOn(incoming, item, uri, publishMediaItem: false);
      }
      _standbySourceUri = null;
      _standbyMediaItemId = null;
      await incoming.setVolume(0);
      Object? incomingPlaybackError;
      unawaited(incoming.play().catchError((Object error) {
        incomingPlaybackError = error;
      }));

      final requestedMs = duration.inMilliseconds;
      final incomingDurationMs = incoming.duration?.inMilliseconds;
      final incomingLimitMs = incomingDurationMs == null
          ? requestedMs
          : (incomingDurationMs * 0.8).floor();
      final outgoingDurationMs = outgoing.duration?.inMilliseconds;
      final outgoingRemainingMs = outgoingDurationMs == null
          ? requestedMs
          : math.max(0, outgoingDurationMs - outgoing.position.inMilliseconds);
      final totalMs = math.min(
        requestedMs,
        math.min(incomingLimitMs, outgoingRemainingMs),
      );
      if (totalMs <= 0) {
        await incoming.setVolume(1);
        await outgoing.pause();
        if (generation != _crossfadeGeneration) return;
        await outgoing.setVolume(1);
        _activePlayer = incoming;
        _standbyPlayer = outgoing;
        _activePlayerSubject.add(_activePlayer);
        await _bindActivePlayer();
        await outgoing.stop();
        mediaItem.add(item);
        _isCrossfadeInProgress = false;
        return;
      }

      final steps = (totalMs / 50).ceil().clamp(1, 100);
      final stepDuration = Duration(
        milliseconds: (totalMs / steps).round(),
      );

      for (var step = 1; step <= steps; step++) {
        if (generation != _crossfadeGeneration) return;
        if (incomingPlaybackError != null) {
          throw incomingPlaybackError!;
        }
        final progress = step / steps;
        final angle = progress * math.pi / 2;
        await Future.wait([
          outgoing.setVolume(math.cos(angle)),
          incoming.setVolume(math.sin(angle)),
        ]);
        await Future.delayed(stepDuration);
      }

      if (generation != _crossfadeGeneration) return;
      if (incomingPlaybackError != null) {
        throw incomingPlaybackError!;
      }
      await outgoing.pause();
      await outgoing.setVolume(1);
      await incoming.setVolume(1);

      _activePlayer = incoming;
      _standbyPlayer = outgoing;
      _activePlayerSubject.add(_activePlayer);
      await _bindActivePlayer();
      await outgoing.stop();
      mediaItem.add(item);
      _isCrossfadeInProgress = false;
    } catch (_) {
      if (generation == _crossfadeGeneration) {
        _isCrossfadeInProgress = false;
        await incoming.stop();
        await outgoing.setVolume(1);
      }
      rethrow;
    }
  }

  Future<void> cancelCrossfade() async {
    if (!_isCrossfadeInProgress &&
        _standbySourceUri == null &&
        _standbyMediaItemId == null) {
      return;
    }
    _crossfadeGeneration++;
    _isCrossfadeInProgress = false;
    await _standbyPlayer.stop();
    _standbySourceUri = null;
    _standbyMediaItemId = null;
    await _activePlayer.setVolume(1);
  }

  @override
  Future<void> stop() async {
    _crossfadeGeneration++;
    _isCrossfadeInProgress = false;
    await Future.wait([_primaryPlayer.stop(), _secondaryPlayer.stop()]);
    await super.stop();
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
  }

  @override
  Future<void> skipToNext() async {
    _skipNextSubject.add(null); // Provider'a sinyal gönder
  }

  @override
  Future<void> skipToPrevious() async {
    _skipPrevSubject.add(null); // Provider'a sinyal gönder
  }
}
