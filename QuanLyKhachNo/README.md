# Quản Lý Khách Nợ — iOS 1.0.0

Ứng dụng SwiftUI native, iOS 16 trở lên. Bundle ID: `vn.lengocbach.quanlykhachno`.
Dự án độc lập nằm trong nhánh `codex/quan-ly-khach-no` của kho ViThe; không thay đổi mã ứng dụng ViThe.

## Chức năng

- Danh sách gọn mã KH, tên, tình trạng; tìm kiếm không dấu theo mã/tên/điện thoại/địa chỉ.
- Bốn tình trạng: Cần tác động tiếp; Chây ì trốn tránh; Khó khăn cần phương án; Có hứa hẹn.
- Ưu tiên thủ công, quá hẹn, hẹn hôm nay, hẹn sắp tới, rồi nhóm tình trạng.
- Hồ sơ lưu lịch sử theo ngày, tọa độ/sai số/thời điểm lấy vị trí và ảnh của từng lần.
- Ảnh JPEG nén cạnh dài tối đa 1440 px; ảnh thu nhỏ 360 px. Không tự ghi thêm vào Photos.
- Camera, chọn nhiều ảnh, GPS theo yêu cầu; Google Maps chỉ đường theo tọa độ.
- Hẹn thanh toán, gọi lại, gặp; nhắc trước một ngày, đúng ngày/giờ, lặp 1/2/3/4/6 giờ trong khoảng giờ.
- Hoàn tất, dời/sửa/hủy hẹn; ghi kết quả thực tế vào lịch sử. Bấm thông báo mở đúng khách.
- Excel .xlsx thật, 5 sheet, bộ lọc, giữ số 0 đầu mã KH, nội dung là chuỗi an toàn (không tạo công thức).
- Sao lưu ZIP đầy đủ dữ liệu và ảnh; khôi phục gộp theo UUID. Khi ảnh lớn chỉ ở Drive, xuất sao lưu cần mạng và đăng nhập.
- Face ID/mật mã tùy chọn. Dữ liệu và ảnh lưu với iOS Data Protection; OAuth refresh token nằm trong Keychain.
- Màn hình con có Quay lại hoặc Đóng; biểu mẫu có xác nhận trước khi bỏ nội dung.

## Google Drive — cần cấu hình trước khi có thể sử dụng

Gói Google One cung cấp dung lượng, không tự tạo thông tin OAuth cho ứng dụng mới.
Bản build không có Client ID vẫn dùng đầy đủ lưu cục bộ, định vị, ảnh, Excel, nhắc hẹn và sao lưu tệp; phần Drive hiển thị rõ chưa cấu hình.

1. Trong Google Cloud tạo/chọn project, bật Google Drive API.
2. Cấu hình OAuth consent và thêm tài khoản cá nhân làm test user nếu dùng chế độ Testing.
3. Tạo OAuth Client loại **iOS**, bundle ID `vn.lengocbach.quanlykhachno`.
4. Đặt repository variables:
   - `KHACHNO_GOOGLE_CLIENT_ID`: mã dạng `...apps.googleusercontent.com`.
   - `KHACHNO_GOOGLE_REVERSED_CLIENT_ID`: mã đảo dạng `com.googleusercontent.apps....`.
5. Chạy lại workflow **Quản Lý Khách Nợ - iOS** trên nhánh này, ký IPA với bundle ID giữ nguyên.
6. Vào Cài đặt trong app → Đăng nhập Google Drive → chọn đúng tài khoản Google One.

Luồng OAuth Authorization Code + PKCE, trình xác thực hệ thống, scope `drive.file`. Không lưu mật khẩu hay client secret.
Drive có thư mục `Quan Ly Khach No`; mỗi thiết bị ghi một bản database riêng, đồng bộ đọc và gộp các bản. Ảnh/tệp JSON được xác minh MD5 từ phản hồi Drive trước khi đánh dấu hoàn tất. Không tự chia sẻ công khai.
Tự đồng bộ khi thay đổi dữ liệu và khi mở app; tải lên chỉ được bảo đảm trong lúc app có thời gian chạy. Khi mạng lỗi/Drive đầy thì giữ dữ liệu trên máy. Bộ nhớ ảnh lớn được dọn khi vượt 500 MB, chỉ dọn ảnh đã có bản trên Drive và giữ thumbnail.
Đây là bản cá nhân, chưa có phân quyền nhóm hoặc chỉnh sửa đồng thời nhiều người. Không đổi tài khoản Drive tùy tiện nếu còn ảnh chỉ nằm trên tài khoản cũ.

## Giới hạn cần hiểu đúng

- iOS giới hạn số thông báo đang chờ. App tính các mốc thực tế, ưu tiên mốc gần nhất trong phần ngân sách còn lại và hiển thị số đã lên lịch / tổng số. Mở app để bổ sung lịch xa. Không hứa nhắc vô hạn nếu người dùng không mở app trong thời gian dài.
- Thông báo phụ thuộc quyền iOS, Focus và cài đặt thiết bị. Kiểm tra trên iPhone thật sau khi ký.
- Chưa thể kiểm thử đăng nhập Drive thực tế nếu chưa có OAuth Client ID và tài khoản người dùng.
- GPS/camera/sai số cần kiểm thử ngoài thực địa; bản đồ nền và Google Maps có thể cần mạng.
- Chưa hỗ trợ nhập hàng loạt từ Excel hoặc nhập lịch sử Zalo.
- Không xóa khách trong bản đầu để tránh mất hồ sơ do thao tác nhầm. Có thể sửa và đổi tình trạng.
- Sao lưu ZIP xử lý trong bộ nhớ, phù hợp dữ liệu nhỏ/vừa. Với tập ảnh rất lớn nên dùng Drive và chia đợt sao lưu ở bản tiếp theo.

## Build

Trên macOS có Xcode và XcodeGen:

```sh
cd QuanLyKhachNo
xcodegen generate
xcodebuild -project QuanLyKhachNo.xcodeproj -scheme QuanLyKhachNo -sdk iphoneos -configuration Release -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Workflow GitHub Actions build arm64 iPhone, chạy XCTest trên simulator và chụp ảnh giao diện dữ liệu giả. IPA chưa ký được đóng gói đúng cấu trúc `Payload/QuanLyKhachNo.app`. Người dùng ký bằng zSign/chứng chỉ có quyền cài trên thiết bị.
