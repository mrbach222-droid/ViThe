# Hẹn Đi v2.1.0 — “Đi đâu? Ăn gì? Hẹn Đi lo!”

Ứng dụng iOS Native (**SwiftUI · Liquid Glass · MVVM**) giúp người dùng lập lịch trình đi chơi, ăn uống, cà phê và khám phá trọn ngày chỉ với **1 chạm `HẸN ĐI NGAY`**, dựa hoàn toàn trên **dữ liệu địa điểm thực tế có tọa độ kiểm chứng** và **Google Gemini AI**.

---

## 1. Kiến trúc hệ thống (MVVM + Modular Services)

```text
HenDiV2/
├── project.yml                              # Cấu hình XcodeGen (HenDi + HenDiLiveActivity)
└── App/
    ├── HenDiApp.swift                       # Root 5-Tab Container, Splash Screen gốc, URL Scheme & Siri
    ├── HenDiShortcuts.swift                 # Siri & App Shortcuts ("Mở lịch trình trong Hẹn Đi")
    ├── Gemini.swift                         # Gemini Keychain, Gemini Actor & ItineraryPlannerEngine
    ├── Places.swift                         # LocationService, PlacesService (4 lớp), RoutingService, MapNavigator
    ├── Assets.xcassets/                     # Logo HenDiLogo & AppIcon gốc
    ├── Models/
    │   └── HenDiModels.swift                # Toàn bộ Domain Models (Khu vực, Ngân sách, 4 Buổi, Địa điểm, Lịch trình)
    ├── Services/
    │   ├── VietnamVerifiedCatalog.swift     # Danh mục Tỉnh/Quận & địa điểm thực tế Việt Nam (gồm Hà Đông Local Gems)
    │   └── StorageService.swift             # Lưu trữ JSON cục bộ, tự động migrate dữ liệu cũ & Sao lưu/Khôi phục
    ├── ViewModels/
    │   └── HenDiViewModel.swift             # Điều phối luồng lập lịch, chỉnh sửa từng phần, bản đồ & Live Activity
    └── Views/
        ├── LiquidGlassTheme.swift           # Hệ thống Liquid Glass, FlowLayout, Splash & AreaSelectorSheet
        ├── HomeView.swift                   # Màn hình 1: Chọn nhanh & nút trung tâm HẸN ĐI NGAY
        ├── PreferencesView.swift            # Màn hình 2: Cá nhân hóa chuyên sâu (10 sở thích, số người, ngày mưa…)
        ├── ItineraryView.swift              # Màn hình 3: Lịch trình 4 khung Sáng - Trưa - Chiều - Tối & AI chỉnh lẻ
        ├── MapRouteView.swift               # Màn hình 4: Bản đồ tuyến đường, ghim số thứ tự & chỉ đường Google/Apple Maps
        └── ProfileView.swift                # Màn hình 5: Yêu thích, Lịch sử, Quán lưu, Keychain AI & Sao lưu Offline
```

---

## 2. Cơ chế chống AI tự bịa địa điểm (Zero Hallucination)

1. `PlacesService` thu thập danh sách ứng viên thực tế quanh tâm tìm kiếm trong đúng bán kính `3 km / 5 km / 10 km / 20 km` từ 4 lớp:
   - **Google Places API (New)** *(tùy chọn nếu người dùng nhập khóa)*.
   - **OpenStreetMap Overpass API** *(miễn phí 0đ, đa máy chủ dự phòng)*.
   - **Apple MapKit `MKLocalSearch`** *(miễn phí 0đ, khóa chặt theo bán kính)*.
   - **Bộ nhớ đệm đĩa & Danh mục xác minh Việt Nam** *(hoạt động ngay cả khi mất mạng 100%)*.
2. **Gemini AI** chỉ được phép chọn `candidateIndex` từ danh sách địa điểm thực tế trên và trả về JSON có cấu trúc được kiểm tra chặt chẽ.
3. Mọi thông tin ước tính (như chi phí tham khảo hoặc giờ mở cửa chưa có từ nguồn gốc) đều hiển thị nhãn minh bạch rõ ràng trên thẻ địa điểm.
4. Nếu chưa nhập Gemini API Key, hết quota hoặc mất mạng, `ItineraryPlannerEngine` tự động chuyển mượt sang thuật toán lập lịch cân bằng địa lý cục bộ — **không bao giờ crash hoặc treo màn hình**.

---

## 3. Cấu hình API Key (Chi phí vận hành 0 đồng)

- **Không cần sửa code hay hardcode khóa**:
  1. Cài ứng dụng lên iPhone → Mở tab **Cá nhân → Cài đặt & AI**.
  2. Lấy khóa miễn phí tại [Google AI Studio](https://aistudio.google.com/apikey) (Free Tier 0đ).
  3. Nhấn **Dán** → **Lưu & Kiểm tra thật**. Khóa được bảo vệ trong **iOS Keychain**.
- **Google Maps**: Ứng dụng mở trực tiếp app Google Maps (`comgooglemaps://`) nếu máy đã cài, hoặc tự chuyển sang Google Maps Web / Apple Maps nên không tốn phí SDK bản đồ và không bắt buộc cài thêm app.

---

## 4. Hướng dẫn Build & Tạo file `.ipa`

### Trên máy Mac (Xcode 26+)
```bash
cd HenDiV2
brew install xcodegen
xcodegen
xcodebuild -scheme HenDi -configuration Release -sdk iphoneos -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

### Tự động qua GitHub Actions
Workflow `.github/workflows/hendi-v2.yml` tự động biên dịch target `HenDi` + `HenDiLiveActivity.appex`, kiểm thử khởi chạy trên Simulator iPhone Pro Max (chụp ảnh giao diện Sáng & Tối), đóng gói `HenDi_v2.1.0.ipa` và phát hành tại mục **Releases** của repository.
