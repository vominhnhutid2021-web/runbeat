import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';

/// Hộp thoại có một ô nhập. Trả về chữ đã nhập, hoặc null nếu bấm Hủy.
///
/// Hộp thoại tự tạo và tự hủy TextEditingController của nó, nên không bị lỗi
/// "_dependents.isEmpty" khi đóng (lỗi xảy ra nếu hủy controller trong lúc
/// hộp thoại vẫn đang chạy hiệu ứng đóng).
Future<String?> showTextInputDialog(
  BuildContext context, {
  required String title,
  String? message,
  String initialText = '',
  String? hint,
  String confirmText = 'Lưu',
  TextInputType keyboardType = TextInputType.text,
  List<TextInputFormatter>? inputFormatters,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _TextInputDialog(
      title: title,
      message: message,
      initialText: initialText,
      hint: hint,
      confirmText: confirmText,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
    ),
  );
}

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    required this.title,
    required this.message,
    required this.initialText,
    required this.hint,
    required this.confirmText,
    required this.keyboardType,
    required this.inputFormatters,
  });

  final String title;
  final String? message;
  final String initialText;
  final String? hint;
  final String confirmText;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.initialText);

  @override
  void dispose() {
    _ctrl.dispose(); // chỉ chạy khi hộp thoại đã đóng hẳn
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _ctrl.text.trim());

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.message != null) ...[
            Text(widget.message!,
                style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 16),
          ],
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: widget.keyboardType,
            inputFormatters: widget.inputFormatters,
            decoration: InputDecoration(hintText: widget.hint),
            onSubmitted: (_) => _submit(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Hủy',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
        TextButton(
          onPressed: _submit,
          child: Text(widget.confirmText,
              style: const TextStyle(color: AppColors.lime)),
        ),
      ],
    );
  }
}
