# Hẹn Đi v2.0.0 · Bản phát triển

Ứng dụng SwiftUI cho iOS 26 trở lên. Giữ định danh gói `vn.ngocbach.hendi.personal` của bản cũ. Tài nguyên logo và App Icon lấy nguyên byte từ IPA người dùng gửi. Splash SwiftUI dựng lại màu hồng, logo, tên và slogan của bản cũ. Hiệu ứng trái tim và hoạt ảnh chữ của bản WebView chưa được chuyển.

## Build và cài trên iPhone

- Dùng Xcode có SDK iOS 26 trở lên và XcodeGen. Từ thư mục `HenDiV2`, chạy `xcodegen` rồi mở `HenDiV2.xcodeproj`. Scheme là `HenDi`.
- Workflow `Hẹn Đi v2 iOS` chỉ chạy job macOS khi biến Actions `HENDI_MACOS_NO_OVERAGE` bằng `true`. Chỉ đặt biến sau khi xác nhận tài khoản chặn chi phí vượt hạn mức GitHub Actions, rồi re-run workflow hoặc đẩy commit mới đúng nhánh. Có thể chạy lệnh build trong workflow trên máy Mac có sẵn.
- Tải artifact `HenDi_v2.0.0` sau khi job đóng gói thành công, giải nén và nhập `HenDi_v2.0.0.ipa` vào ESign hoặc Feather. Ký cả ứng dụng và tiện ích nhúng bằng chứng chỉ/provisioning phù hợp. Khả năng cài đè và Live Activity cần kiểm chứng với phương án ký thực tế.
- Xuất bản sao lưu bằng bản Hẹn Đi hiện dùng trước khi cài đè hoặc gỡ cài đặt. Bản v2 lưu dữ liệu riêng và hiện hỗ trợ nhập định dạng JSON v2. Dữ liệu lịch trình cũ chưa chuyển tự động.

## Gemini

Mở Cài đặt, nhập key dự án **Free tier** từ Google AI Studio, bấm **Lưu vào Keychain**, rồi **Kiểm tra kết nối**. Bản sao lưu JSON chỉ chứa dữ liệu chuyến đi và yêu thích. Mã nguồn không chứa API key.

Ứng dụng thử Gemini 2.5 Flash-Lite trước rồi Flash khi model đầu báo 404, thử lại một lần khi HTTP 500/503 và dừng với HTTP 429. Hạn mức cục bộ là 4 lượt/60 giây và 15 lượt/24 giờ, tính cả lần thử lại. Mức thực tế phụ thuộc dự án và model. Ứng dụng không xác định được billing tier từ một API key. Dùng dự án Free tier và không bật billing để bảo đảm mục tiêu 0 đồng. Bản này dùng MapKit hệ thống để tra cứu và điều hướng, không cần đăng ký API khác.

Google có công bố Google Search và Maps Grounding miễn phí cho một số model Flash với giới hạn theo công cụ. Bản này chưa bật Grounding vì cần kiểm tra model và hạn mức thực tế với dự án của người dùng. Xem [bảng giá Gemini](https://ai.google.dev/gemini-api/docs/pricing) và [hạn mức Gemini](https://ai.google.dev/gemini-api/docs/rate-limits).

## Báo cáo kiểm thử

| Phạm vi | Hiện trạng |
|---|---|
| Nhánh cũ và nhận diện | Đã đối chiếu nhánh và SHA-256 tài nguyên với IPA. Splash được dựng lại, chưa đối chiếu chuyển động trên simulator. |
| SwiftUI, Liquid Glass, Light/Dark, tiếng Việt | Đã viết giao diện. Chưa có kết quả build Xcode hoặc xác nhận hiển thị. |
| GPS, tìm theo tỉnh thành, 18 chế độ | Có giao diện và truy vấn MapKit. Các chế độ hiện chuyển thành từ khóa tìm kiếm, một số dùng chung từ khóa. Chưa chạy trên thiết bị. |
| Địa điểm, nguồn, ảnh và review | Có tên, địa chỉ, liên kết nếu MapKit cung cấp, và ngày tra cứu. Ảnh, giá, giờ mở cửa, đánh giá còn thiếu và có nhãn tương ứng. Chưa kiểm tra dữ liệu thực địa. |
| Hẹn Đi Score | Có điểm theo khoảng cách và sắp xếp gần trước khi tìm bằng GPS. Chưa có điểm chất lượng, mức giá hoặc xu hướng. |
| Trend Radar, Grounding | Chưa hoàn thành. |
| AI Planner và 3 phương án | Có yêu cầu Gemini và kiểm tra kết quả theo chỉ mục, thời lượng. Có áp dụng phương án vào danh sách điểm dừng. Chưa kiểm thử bằng key thật. |
| Tuyến đường và chỉnh lịch trình | Có thêm, xóa, kéo thả, xếp điểm gần nhất và mở điều hướng. Chưa có tối ưu theo giao thông, tính lại chi phí dự kiến hay ETA. |
| Live Trip, Live Activity, Dynamic Island | Có khởi tạo, đánh dấu, kết thúc, kế thừa tiện ích cũ. Chưa kiểm tra runtime, ký IPA hoặc khi ứng dụng chạy nền. |
| Bản đồ, điều hướng, chi phí | Có mã nguồn cho cả ba. Chưa chạy trên simulator hoặc thiết bị. |
| Link chia sẻ từ mạng xã hội | Chưa hoàn thành. |
| Đọc ảnh menu/review | Có Photos Picker, nén ảnh và gọi Gemini. Chưa kiểm thử bằng key thật. |
| Yêu thích, bộ sưu tập, lịch sử, cá nhân hóa | Có yêu thích và chống trùng điểm trong một lịch trình. Chưa có bộ sưu tập, lịch sử nhiều chuyến hay học sở thích. |
| Siri, App Intents, Widget, StandBy, Action Button | Đã thêm App Shortcut “Mở lịch trình” để gọi từ Siri hoặc gán vào Action Button qua Shortcuts. Chưa kiểm thử trên iOS. Widget và StandBy chưa hoàn thành. |
| API key, quota, tự chọn model, retry | Có Keychain, thử kết nối, model dự phòng 404, retry HTTP 500/503 và hạn mức cục bộ. Chưa kiểm thử trên thiết bị. Smart Cache chưa hoàn thành. |
| Backup, restore, offline | Có JSON v2 và xác nhận trước khi thay dữ liệu. Chưa chạy kiểm thử nhập/xuất trên iOS. |
| Hiệu năng và chức năng bản cũ | Chưa benchmark pin, dung lượng hoặc tốc độ. Chưa chuyển hết chức năng cũ. |

Đây là bản phát triển. Hàng có mã nguồn chưa đủ để xác nhận tính năng chạy trên iOS.

## Hẹn Đi 2.0.1

Màn Khám phá mới có năm tab và ảnh thật phố Tạ Hiện từ [Christophe95, CC BY-SA 4.0](https://commons.wikimedia.org/wiki/File:T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg), được cắt khi hiển thị. Nếu ảnh tải không thành công, app hiển thị biểu tượng bản đồ. Tab Xu hướng chưa có nguồn dữ liệu xu hướng.

Vào **Cá nhân → Gemini → Dán khóa → Lưu khóa và kiểm tra**. Model chính là Gemini 3.1 Flash-Lite. App giữ khóa trong Keychain sau khi xác minh qua Gemini. Nếu chữ ký thiếu quyền Keychain, app giữ khóa trong RAM đến khi tiến trình kết thúc và báo ngay trên màn hình. Dùng API key Free tier. IPA 2.0.1 mang tên `HenDi_v2.0.1.ipa`.
