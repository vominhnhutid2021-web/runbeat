import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_state.dart';
import '../services/auth_service.dart';
import '../services/friends_service.dart';
import '../theme/app_colors.dart';
import 'chibi_avatar.dart';
import 'profile_avatar.dart';

/// Kết quả chọn ảnh đại diện.
class AvatarChoice {
  const AvatarChoice({this.base64, this.preset});

  /// Ảnh thật (JPEG ~256 px, base64).
  final String? base64;

  /// Hoặc avatar chibi (chỉ số trong ChibiPresets).
  final int? preset;

  /// Không chọn gì cả = xóa ảnh đại diện.
  bool get isRemove => base64 == null && preset == null;
}

/// Mở bảng chọn ảnh đại diện: chibi có sẵn, thư viện ảnh, chụp ảnh.
/// Trả về null nếu người dùng đóng bảng mà không chọn.
Future<AvatarChoice?> showAvatarPicker(
  BuildContext context, {
  String? currentBase64,
  int? currentPreset,
}) async {
  final picked = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (ctx) => _AvatarSheet(
      currentBase64: currentBase64,
      currentPreset: currentPreset,
    ),
  );

  if (picked is int) return AvatarChoice(preset: picked);
  if (picked == 'remove') return const AvatarChoice();
  if (picked is ImageSource && context.mounted) {
    final b64 = await _pickPhoto(context, picked);
    return b64 == null ? null : AvatarChoice(base64: b64);
  }
  return null;
}

/// Chọn rồi lưu ngay (dùng khi chạm vào ảnh đại diện ở tab Hồ sơ / Trang chủ).
Future<void> pickAndSaveAvatar(BuildContext context) async {
  final s = AppState.instance;
  final choice = await showAvatarPicker(
    context,
    currentBase64: s.avatarBase64,
    currentPreset: s.avatarPreset,
  );
  if (choice == null) return;
  s.setAvatar(base64: choice.base64, preset: choice.preset);
  if (AuthService.isSignedIn) {
    // cập nhật ảnh trên bảng xếp hạng bạn bè
    FriendsService.instance.publishMyStats();
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(choice.isRemove
          ? 'Đã xóa ảnh đại diện'
          : 'Đã cập nhật ảnh đại diện'),
    ));
  }
}

/// Chọn/chụp ảnh và thu nhỏ còn tối đa 256 px (JPEG chất lượng 75).
Future<String?> _pickPhoto(BuildContext context, ImageSource source) async {
  try {
    final file = await ImagePicker().pickImage(
      source: source,
      maxWidth: 256,
      maxHeight: 256,
      imageQuality: 75,
      preferredCameraDevice: CameraDevice.front, // chụp selfie
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    if (bytes.length > 300 * 1024) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Ảnh quá lớn, hãy chọn ảnh khác.')));
      }
      return null;
    }
    return base64Encode(bytes);
  } on PlatformException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
            'Không mở được ${source == ImageSource.camera ? 'camera' : 'thư viện ảnh'}: ${e.message}'),
      ));
    }
    return null;
  }
}

class _AvatarSheet extends StatelessWidget {
  const _AvatarSheet({this.currentBase64, this.currentPreset});
  final String? currentBase64;
  final int? currentPreset;

  @override
  Widget build(BuildContext context) {
    final hasAvatar = currentBase64 != null || currentPreset != null;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                ProfileAvatar(
                  base64: currentBase64,
                  preset: currentPreset,
                  name: AppState.instance.name,
                  size: 56,
                  highlight: true,
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text('Chọn ảnh đại diện',
                      style:
                          TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 18),

            // ---- Ảnh thật ----
            Row(
              children: [
                Expanded(
                  child: _SourceButton(
                    icon: Icons.photo_library_rounded,
                    label: 'Thư viện ảnh',
                    onTap: () => Navigator.pop(context, ImageSource.gallery),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SourceButton(
                    icon: Icons.photo_camera_rounded,
                    label: 'Chụp ảnh',
                    onTap: () => Navigator.pop(context, ImageSource.camera),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            // ---- Chibi ----
            const Text('Avatar chibi',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Chạm để chọn ngay',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            const SizedBox(height: 14),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: ChibiPresets.items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
              ),
              itemBuilder: (context, i) {
                final selected = currentBase64 == null && currentPreset == i;
                return GestureDetector(
                  onTap: () => Navigator.pop(context, i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: selected ? AppColors.lime : Colors.transparent,
                        width: 3,
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, c) => ChibiAvatar(
                        spec: ChibiPresets.items[i],
                        size: c.maxWidth,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (hasAvatar) ...[
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline_rounded,
                    color: AppColors.coral),
                title: const Text('Xóa ảnh đại diện',
                    style: TextStyle(color: AppColors.coral)),
                onTap: () => Navigator.pop(context, 'remove'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SourceButton extends StatelessWidget {
  const _SourceButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppColors.lime.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Column(
              children: [
                Icon(icon, color: AppColors.lime, size: 30),
                const SizedBox(height: 8),
                Text(label,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
}
