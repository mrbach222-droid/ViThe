# Bách Camera v0.1.0

Ứng dụng iPhone viết bằng SwiftUI. Camera, làm đẹp, tách nền, hiệu ứng và thư viện cá nhân xử lý trên máy. Giao diện tiếng Việt, khung dọc 9:16.

## Thử nhanh

1. Mở camera trước và chọn **Chim Hồng**. Bật thanh **Mịn da** nếu muốn chỉnh độ mạnh. Bấm **So ảnh gốc** để xem hình camera gốc.
2. Mở **Xưởng** → **Thêm**. Chọn ảnh từ thư viện, nhập từ Files, vẽ tay, thêm chữ hoặc chọn một trong 28 mẫu lớp. Có thể bật **Tách nền khi nhập ảnh**.
3. Mỗi lớp chọn một điểm bám. Một hiệu ứng có thể chứa cả bốn vị trí. Chọn lớp rồi kéo trên khung xem trước hoặc dùng các thanh vị trí để chỉnh. Menu lớp có đưa lên/xuống, nhân bản và xóa. Nút con mắt dùng để ẩn/hiện. Nút hoàn tác khôi phục lớp vừa xóa.
4. Lưu vào thư viện hiệu ứng của app hoặc xuất tệp `.bachfx`. Tệp này mang theo ảnh và bản vẽ để có thể nhập trên máy khác. Mở nút thư mục trong Xưởng để sửa, nhân bản hoặc xóa hiệu ứng đã lưu.
5. Bấm **Xong** để về camera, chọn **Ảnh** hoặc **Video** rồi ghi hình. Màn hình duyệt cho phép lưu vào Ảnh hoặc chia sẻ. Bản này xuất 720 × 1280 và giới hạn clip ở 30 giây.

**Đêm Sao** là mẫu phối sẵn cả bốn điểm bám. Lớp **Quanh người** dùng trung điểm vai khi nhận diện được, hoặc vị trí suy ra từ khuôn mặt khi selfie cận. Trình dựng dựng 2D trên khung hình, không có che khuất theo chiều sâu hay bám toàn thân.

## Xcode và GitHub Actions

- Project: `BachCamera.xcodeproj`. Scheme đã share: `BachCamera`. Deployment target: iOS 17.0. Dùng Xcode 26 trở lên cho workflow này.
- Với simulator, app hiển thị hình mẫu để thử editor, chuyển động, lưu và nhập lại hiệu ứng. Để thử camera, mic, bám mặt và tốc độ dựng, cần chạy trên iPhone.
- Đưa **toàn bộ nội dung thư mục** vào repo GitHub, kể cả `.github`. Workflow **Build Bách Camera iOS** chạy khi push `main` hoặc `master`. Có thể chạy thủ công từ Actions.
- Workflow build cho simulator và iPhone. Artifact **BachCamera-iPhone-unsigned** chứa IPA chưa ký để dùng với quy trình ký riêng. iPhone cần chữ ký hợp lệ để cài.
- Để workflow ký app, thêm secrets `IOS_CERTIFICATE_P12_BASE64`, `IOS_CERTIFICATE_PASSWORD` và `IOS_PROVISIONING_PROFILE_BASE64`. Đặt variable `IOS_BUNDLE_ID` nếu bundle ID trong profile khác `vn.bach.camera`. Provisioning profile phát triển hoặc Ad Hoc cần có UDID của iPhone. Chạy thủ công với tùy chọn **signed** để lấy artifact **BachCamera-iPhone-signed**.

## Kiểm tra trên iPhone

- Mở Chim Hồng, nghiêng đầu và đi gần/xa camera. Thử lại dưới ánh sáng yếu.
- Mở Đêm Sao, kiểm tra bốn vị trí cùng lúc. Tạo thêm một lớp ảnh PNG nền trong, một lớp vẽ tay, đổi thứ tự, xóa và hoàn tác.
- Lưu một hiệu ứng, đóng và mở lại app, xuất `.bachfx`, nhập tệp, rồi kiểm tra tên, lớp, ảnh và điểm bám.
- Chụp ảnh, quay một clip 10 giây có tiếng, mở kết quả trong Ảnh và so với lúc ngắm. Thử quay khi từ chối quyền micro để kiểm tra luồng clip im tiếng.

Mã nguồn và cấu hình được kiểm tra tĩnh. Build Xcode, ký IPA và thử camera trên iPhone vẫn cần được thực hiện.
