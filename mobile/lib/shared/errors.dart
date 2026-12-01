import '../core/api_client.dart';

/// Vietnamese text for the backend's error `code`s. Users never see the raw
/// English message from the server.
const Map<String, String> kErrorMessages = {
  // Auth and accounts
  'INVALID_CREDENTIALS': 'Sai tên đăng nhập hoặc mật khẩu.',
  'INVALID_REFRESH_TOKEN': 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
  'INVALID_RESET_TOKEN': 'Mã đặt lại mật khẩu không đúng hoặc đã hết hạn.',
  'USERNAME_ALREADY_EXISTS': 'Tên đăng nhập này đã có người dùng.',
  'EMAIL_ALREADY_EXISTS': 'Email này đã được đăng ký.',
  'USER_NOT_FOUND': 'Không tìm thấy người dùng.',
  'CURRENT_USER_NOT_FOUND': 'Tài khoản không còn tồn tại. Vui lòng đăng nhập lại.',
  'INVALID_AVATAR': 'Ảnh đại diện không hợp lệ.',
  'VALIDATION_ERROR': 'Thông tin chưa hợp lệ, vui lòng kiểm tra lại.',
  'BAD_REQUEST': 'Yêu cầu không hợp lệ.',
  // Conversations and messages
  'CONVERSATION_NOT_FOUND': 'Không tìm thấy cuộc trò chuyện.',
  'NOT_A_MEMBER': 'Bạn không còn là thành viên của cuộc trò chuyện này.',
  'SELF_CONVERSATION': 'Không thể tự nhắn tin cho chính mình.',
  'GROUP_TOO_SMALL': 'Nhóm cần ít nhất 3 người.',
  'GROUP_TOO_LARGE': 'Nhóm đã đủ số thành viên tối đa.',
  'NOT_A_GROUP': 'Thao tác này chỉ dùng cho nhóm.',
  'MEMBERSHIP_ERROR': 'Không thể thay đổi thành viên.',
  'MESSAGE_NOT_FOUND': 'Không tìm thấy tin nhắn.',
  'EMPTY_MESSAGE': 'Tin nhắn không được để trống.',
  'CONVERSATION_MISMATCH': 'Tin nhắn không thuộc cuộc trò chuyện này.',
  'INVALID_TYPE': 'Loại tin nhắn không hợp lệ.',
  'INVALID_TYPE_FOR_ATTACHMENT': 'Loại tin nhắn không hợp với tệp đính kèm.',
  // Files
  'FILE_NOT_FOUND': 'Không tìm thấy tệp.',
  'FILE_TOO_LARGE': 'Tệp quá lớn.',
  'UNSUPPORTED_MIME_TYPE': 'Định dạng tệp này chưa được hỗ trợ.',
  'NOT_FILE_OWNER': 'Bạn không có quyền dùng tệp này.',
  'UPLOAD_FAILED': 'Tải tệp lên không thành công, vui lòng thử lại.',
  'STORAGE_UNAVAILABLE': 'Kho lưu trữ tệp đang gặp sự cố, vui lòng thử lại sau.',
  // Calls
  'CALL_NOT_FOUND': 'Cuộc gọi không còn tồn tại.',
  'CALL_ALREADY_ACTIVE': 'Cuộc trò chuyện này đang có cuộc gọi.',
  'CALLER_BUSY': 'Bạn đang ở trong một cuộc gọi khác.',
  'CALLEE_BUSY': 'Người nhận đang bận.',
  'CALL_FULL': 'Cuộc gọi đã đủ người.',
  'CALL_TOO_LARGE': 'Cuộc gọi vượt quá số người cho phép.',
  'CALL_NOT_JOINABLE': 'Không thể tham gia cuộc gọi này.',
  'CALL_NOT_IN_PROGRESS': 'Cuộc gọi đã kết thúc.',
  'NOT_IN_CALL': 'Bạn không ở trong cuộc gọi này.',
  'NOT_A_PARTICIPANT': 'Bạn không ở trong cuộc gọi này.',
  'ONLY_INVITEE_CAN_ACCEPT': 'Chỉ người được gọi mới nghe được cuộc gọi này.',
  'ONLY_INVITEE_CAN_REJECT': 'Chỉ người được gọi mới từ chối được cuộc gọi này.',
  'ONLY_CALLER_CAN_CANCEL': 'Chỉ người gọi mới hủy được cuộc gọi.',
  'CALLER_AND_CALLEE_MUST_DIFFER': 'Không thể tự gọi cho chính mình.',
  'NO_ONE_TO_CALL': 'Không có ai để gọi.',
  'NO_ONE_TO_INVITE': 'Không có ai để mời thêm.',
  'INVALID_STATE_TRANSITION': 'Cuộc gọi đã thay đổi trạng thái.',
  'INTERNAL_ERROR': 'Máy chủ gặp sự cố, vui lòng thử lại sau.',
};

const kGenericError = 'Có lỗi xảy ra, vui lòng thử lại.';
const kNetworkError = 'Không kết nối được máy chủ. Kiểm tra mạng rồi thử lại.';

/// One readable Vietnamese sentence for any error the app shows.
String friendlyError(Object? error) {
  if (error is ApiException) {
    final known = kErrorMessages[error.code];
    if (known != null) return known;
    if (error.status == 0) return kNetworkError;
    if (error.status == 401) return 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.';
    if (error.status == 403) return 'Bạn không có quyền thực hiện thao tác này.';
    if (error.status == 404) return 'Không tìm thấy dữ liệu.';
    if (error.status >= 500) return 'Máy chủ gặp sự cố, vui lòng thử lại sau.';
    return kGenericError;
  }
  return kGenericError;
}
