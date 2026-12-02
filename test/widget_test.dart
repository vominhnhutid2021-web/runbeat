import 'package:flutter_test/flutter_test.dart';

import 'package:runbeat/main.dart';

void main() {
  testWidgets('Màn chào hiển thị các nút chính', (tester) async {
    await tester.pumpWidget(const RunBeatApp());

    expect(find.text('Tạo tài khoản'), findsOneWidget);
    expect(find.text('Đăng nhập'), findsOneWidget);
    expect(find.text('Dùng thử không cần tài khoản'), findsOneWidget);
  });
}
