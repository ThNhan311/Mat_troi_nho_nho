import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Âm báo của kiosk. Lỗi phát âm không bao giờ được làm hỏng lượt check-in.
class KioskSound {
  KioskSound({Future<void> Function(String asset)? play}) : _playOverride = play;

  /// Đường dẫn tính từ thư mục `assets/`.
  static const String successAsset = 'sounds/checkin_success.wav';

  final Future<void> Function(String asset)? _playOverride;

  // Chỉ tạo khi cần phát lần đầu.
  AudioPlayer? _player;

  Future<void> success() async {
    try {
      final play = _playOverride;
      if (play != null) {
        await play(successAsset);
        return;
      }
      final player = _player ??= AudioPlayer();
      await player.stop();
      await player.play(AssetSource(successAsset));
    } catch (error) {
      debugPrint('Sound failed: $error');
    }
  }

  Future<void> dispose() async {
    await _player?.dispose();
    _player = null;
  }
}
