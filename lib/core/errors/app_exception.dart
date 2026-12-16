/// Lỗi nghiệp vụ có thông điệp thân thiện để hiển thị cho người dùng.
class AppException implements Exception {
  const AppException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// File PDF có mật khẩu. [fileIndex] là vị trí file trong danh sách đầu vào.
class PdfPasswordException extends AppException {
  const PdfPasswordException(this.fileIndex)
      : super('File có mật khẩu, vui lòng gỡ mật khẩu trước khi ghép');
  final int? fileIndex;
}

/// File PDF bị hỏng hoặc không đọc được.
class PdfCorruptedException extends AppException {
  const PdfCorruptedException(this.fileIndex)
      : super('File bị hỏng hoặc không đọc được');
  final int? fileIndex;
}

class PdfProcessException extends AppException {
  const PdfProcessException([super.message = 'Không xử lý được file PDF']);
}
