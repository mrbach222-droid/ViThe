# Bách SMS iOS

Ứng dụng iPhone đọc danh sách khách từ Excel hoặc CSV, chuẩn bị nội dung cho từng người và mở giao diện Tin nhắn của iOS để người dùng tự xác nhận gửi. Khi giao diện kết thúc với trạng thái `sent`, ứng dụng cập nhật tiến độ. Trạng thái này không xác nhận tin đã đến thiết bị nhận.

## Build trên GitHub

Workflow `.github/workflows/build-bach-sms-ipa.yml` chạy trên nhánh `bach-sms-ios` bằng máy macOS. Workflow tải bộ đọc Excel SheetJS vào tài nguyên ứng dụng, tạo dự án bằng XcodeGen, build ứng dụng iPhone và lưu artifact `BachSMS-unsigned-ipa`.

## Build trên máy Mac

Từ thư mục dự án, chạy `bash build-local.sh`. Máy cần Xcode, XcodeGen và kết nối Internet lúc build để lấy bộ đọc Excel. Tệp kết quả là `BachSMS/BachSMS_unsigned.ipa`.

IPA này chưa được ký. Bạn có thể ký bằng chứng chỉ hợp lệ trước khi cài thử. iOS chọn tuyến gửi SMS/iMessage và SIM theo cài đặt của máy; ứng dụng không điều khiển hoặc tự bấm Gửi.
