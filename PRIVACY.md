# Chính sách quyền riêng tư (Privacy Policy)

*Cập nhật lần cuối: 2026-12-14*

**gen-video** là công cụ mã nguồn mở chạy **hoàn toàn trên máy của người dùng** để tạo video vũ trụ ngắn và (tuỳ chọn) đăng lên kênh YouTube của chính người dùng. Công cụ không có máy chủ riêng và không thu thập dữ liệu của bạn.

## 1. Dữ liệu được xử lý

| Dữ liệu | Mục đích | Lưu ở đâu |
|---|---|---|
| Kịch bản, tham số cảnh (`content/`) | Dựng video | Máy của bạn |
| Khung hình, âm thanh, video (`build/`, `output/`) | Kết quả trung gian và cuối cùng | Máy của bạn |
| `client_secret.json`, `token.json` (OAuth YouTube) | Xác thực để đăng video | Thư mục `secrets/` trên máy của bạn |

Tác giả công cụ **không** nhận, không lưu và không có quyền truy cập vào bất kỳ dữ liệu nào ở trên.

## 2. Dịch vụ bên thứ ba

Công cụ chỉ gọi các dịch vụ sau khi bạn dùng tính năng tương ứng:

- **YouTube Data API v3 (Google)** — khi chạy lệnh `upload` hoặc `auto`. Công cụ yêu cầu quyền đăng video lên kênh của bạn. Video, tiêu đề, mô tả và thẻ được gửi trực tiếp từ máy bạn tới YouTube. Xem [Chính sách quyền riêng tư của Google](https://policies.google.com/privacy).
- **edge-tts (Microsoft Edge TTS)** — văn bản lời đọc được gửi tới dịch vụ của Microsoft để tạo giọng nói.
- **Google Gemini API** — chỉ khi dùng lệnh `ideate`; chủ đề bạn nhập được gửi tới Gemini để viết kịch bản.

Việc dữ liệu được xử lý thế nào ở các dịch vụ này do chính chính sách của họ quy định.

## 3. Quyền truy cập tài khoản Google/YouTube

- Quyền truy cập chỉ được dùng để đăng video lên kênh của bạn.
- Token được lưu cục bộ trong `secrets/token.json`. Công cụ không gửi token tới bất kỳ máy chủ nào khác ngoài API của Google.
- Mặc định video được đăng ở chế độ **riêng tư (private)**.
- Bạn có thể thu hồi quyền bất cứ lúc nào tại <https://myaccount.google.com/permissions> và xoá thư mục `secrets/`.

## 4. Bảo mật

Không chia sẻ hoặc đưa thư mục `secrets/` lên GitHub. Hãy giữ `client_secret.json` và `token.json` ở chế độ riêng tư.

## 5. Cookie, theo dõi, quảng cáo

Công cụ không dùng cookie, không phân tích hành vi, không chứa quảng cáo hay công cụ theo dõi.

## 6. Thay đổi chính sách

Mọi thay đổi sẽ được cập nhật trong tệp này và ghi lại trong lịch sử commit của repository.

## 7. Liên hệ

Nếu có câu hỏi, hãy mở một issue tại <https://github.com/lehaison18302/gen-video/issues>.
