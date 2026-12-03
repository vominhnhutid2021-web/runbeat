import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_state.dart';
import '../theme/app_colors.dart';
import 'chibi_avatar.dart';

/// Ảnh đại diện tròn: ưu tiên ảnh thật → avatar chibi → chữ cái đầu của tên.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    this.base64,
    this.preset,
    this.name,
    this.size = 64,
    this.highlight = false,
  });

  /// Ảnh đại diện của người dùng hiện tại (đọc từ AppState).
  factory ProfileAvatar.me({double size = 64}) {
    final s = AppState.instance;
    return ProfileAvatar(
      base64: s.avatarBase64,
      preset: s.avatarPreset,
      name: s.name,
      size: size,
    );
  }

  final String? base64;
  final int? preset;
  final String? name;
  final double size;
  final bool highlight;

  // Giải mã base64 tốn thời gian → nhớ lại vài ảnh gần nhất
  static final Map<int, Uint8List> _cache = {};

  static Uint8List? _decode(String b64) {
    final key = b64.hashCode ^ b64.length;
    final hit = _cache[key];
    if (hit != null) return hit;
    try {
      final bytes = base64Decode(b64);
      if (_cache.length > 30) _cache.remove(_cache.keys.first);
      _cache[key] = bytes;
      return bytes;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final border = highlight
        ? Border.all(color: AppColors.lime, width: size > 50 ? 3 : 2)
        : null;

    final bytes = base64 == null ? null : _decode(base64!);
    if (bytes != null) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: border,
          image: DecorationImage(
            image: MemoryImage(bytes),
            fit: BoxFit.cover, // ảnh không vuông vẫn lấp đầy hình tròn
          ),
        ),
      );
    }

    final p = preset;
    if (p != null && p >= 0 && p < ChibiPresets.items.length) {
      final chibi = ChibiAvatar(spec: ChibiPresets.items[p], size: size);
      if (border == null) return chibi;
      return Container(
        decoration: BoxDecoration(shape: BoxShape.circle, border: border),
        child: ClipOval(child: chibi),
      );
    }

    final n = (name ?? '').trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.lime,
        border: border,
      ),
      child: n.isEmpty
          ? Icon(Icons.person, size: size * 0.55, color: AppColors.textOnLime)
          : Text(
              n.split(' ').last.characters.first.toUpperCase(),
              style: TextStyle(
                fontSize: size * 0.42,
                fontWeight: FontWeight.w800,
                color: AppColors.textOnLime,
              ),
            ),
    );
  }
}
