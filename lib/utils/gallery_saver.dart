import 'dart:typed_data';

import 'package:gal/gal.dart';

/// Lưu ảnh PNG vào Thư viện ảnh (album "RunBeat").
/// Trả về câu thông báo để hiện cho người dùng.
Future<String> saveImageToGallery(Uint8List bytes, String name) async {
  try {
    // Android 10+ không cần quyền; máy cũ hơn sẽ hỏi quyền lưu trữ.
    if (!await Gal.hasPermission(toAlbum: true)) {
      final ok = await Gal.requestPermission(toAlbum: true);
      if (!ok) return 'Cần cấp quyền lưu ảnh để lưu vào thư viện.';
    }
    await Gal.putImageBytes(bytes, album: 'RunBeat', name: name);
    return 'Đã lưu vào Thư viện ảnh (album RunBeat) ✓';
  } on GalException catch (e) {
    return switch (e.type) {
      GalExceptionType.permissionDenied =>
        'Không có quyền lưu ảnh vào thư viện.',
      GalExceptionType.notEnoughSpace => 'Bộ nhớ máy đã đầy.',
      GalExceptionType.notSupportedFormat => 'Định dạng ảnh không được hỗ trợ.',
      _ => 'Không lưu được ảnh (${e.type.name}).',
    };
  } catch (e) {
    return 'Không lưu được ảnh: $e';
  }
}
