import CoreLocation
import Foundation

enum VietnamRegionCatalog {
    static let provinces: [ProvinceOption] = [
        ProvinceOption(
            id: "ha-noi",
            name: "Hà Nội",
            latitude: 21.0285,
            longitude: 105.8542,
            districts: [
                DistrictOption(id: "hoan-kiem", name: "Quận Hoàn Kiếm", latitude: 21.0285, longitude: 105.8542),
                DistrictOption(id: "ba-dinh", name: "Quận Ba Đình", latitude: 21.0341, longitude: 105.8372),
                DistrictOption(id: "tay-ho", name: "Quận Tây Hồ", latitude: 21.0682, longitude: 105.8239),
                DistrictOption(id: "dong-da", name: "Quận Đống Đa", latitude: 21.0145, longitude: 105.8294),
                DistrictOption(id: "hai-ba-trung", name: "Quận Hai Bà Trưng", latitude: 21.0091, longitude: 105.8535),
                DistrictOption(id: "cau-giay", name: "Quận Cầu Giấy", latitude: 21.0333, longitude: 105.7944),
                DistrictOption(id: "thanh-xuan", name: "Quận Thanh Xuân", latitude: 20.9946, longitude: 105.8069),
                DistrictOption(id: "ha-dong", name: "Quận Hà Đông", latitude: 20.9718, longitude: 105.7788),
                DistrictOption(id: "nam-tu-liem", name: "Quận Nam Từ Liêm", latitude: 21.0168, longitude: 105.7689),
                DistrictOption(id: "long-bien", name: "Quận Long Biên", latitude: 21.0454, longitude: 105.8878)
            ]
        ),
        ProvinceOption(
            id: "tp-hcm",
            name: "TP. Hồ Chí Minh",
            latitude: 10.7769,
            longitude: 106.7009,
            districts: [
                DistrictOption(id: "quan-1", name: "Quận 1", latitude: 10.7756, longitude: 106.7019),
                DistrictOption(id: "quan-3", name: "Quận 3", latitude: 10.7844, longitude: 106.6844),
                DistrictOption(id: "binh-thanh", name: "Quận Bình Thạnh", latitude: 10.8033, longitude: 106.7091),
                DistrictOption(id: "thao-dien", name: "Thảo Điền · TP. Thủ Đức", latitude: 10.8039, longitude: 106.7335),
                DistrictOption(id: "phu-nhuan", name: "Quận Phú Nhuận", latitude: 10.7992, longitude: 106.6803),
                DistrictOption(id: "quan-5", name: "Quận 5 (Chợ Lớn)", latitude: 10.7540, longitude: 106.6634),
                DistrictOption(id: "quan-7", name: "Quận 7 (Phú Mỹ Hưng)", latitude: 10.7294, longitude: 106.7218),
                DistrictOption(id: "quan-10", name: "Quận 10", latitude: 10.7726, longitude: 106.6679)
            ]
        ),
        ProvinceOption(
            id: "da-nang",
            name: "Đà Nẵng",
            latitude: 16.0678,
            longitude: 108.2208,
            districts: [
                DistrictOption(id: "hai-chau", name: "Quận Hải Châu", latitude: 16.0678, longitude: 108.2208),
                DistrictOption(id: "son-tra", name: "Quận Sơn Trà", latitude: 16.0792, longitude: 108.2425),
                DistrictOption(id: "ngu-hanh-son", name: "Quận Ngũ Hành Sơn", latitude: 16.0218, longitude: 108.2559),
                DistrictOption(id: "thanh-khe", name: "Quận Thanh Khê", latitude: 16.0637, longitude: 108.1913)
            ]
        ),
        ProvinceOption(
            id: "da-lat",
            name: "Đà Lạt · Lâm Đồng",
            latitude: 11.9404,
            longitude: 108.4583,
            districts: [
                DistrictOption(id: "trung-tam-dl", name: "Trung tâm Hòa Bình · Hồ Xuân Hương", latitude: 11.9416, longitude: 108.4383),
                DistrictOption(id: "phuong-3-dl", name: "Phường 3 · Đèo Prenn", latitude: 11.9255, longitude: 108.4426),
                DistrictOption(id: "phuong-10-dl", name: "Phường 10 · Ga Đà Lạt", latitude: 11.9415, longitude: 108.4551)
            ]
        ),
        ProvinceOption(
            id: "hue",
            name: "Huế",
            latitude: 16.4637,
            longitude: 107.5909,
            districts: [
                DistrictOption(id: "phu-hoi", name: "Phú Hội · Bờ Nam Sông Hương", latitude: 16.4664, longitude: 107.5952),
                DistrictOption(id: "kinh-thanh", name: "Đại Nội · Bờ Bắc", latitude: 16.4698, longitude: 107.5784)
            ]
        ),
        ProvinceOption(
            id: "nha-trang",
            name: "Nha Trang · Khánh Hòa",
            latitude: 12.2388,
            longitude: 109.1967,
            districts: [
                DistrictOption(id: "loc-tho", name: "Lộc Thọ · Trần Phú", latitude: 12.2388, longitude: 109.1967),
                DistrictOption(id: "vinh-nguyen", name: "Vĩnh Nguyên", latitude: 12.2121, longitude: 109.2116)
            ]
        ),
        ProvinceOption(
            id: "hai-phong",
            name: "Hải Phòng",
            latitude: 20.8588,
            longitude: 106.6822,
            districts: [
                DistrictOption(id: "hong-bang", name: "Quận Hồng Bàng", latitude: 20.8592, longitude: 106.6789),
                DistrictOption(id: "ngo-quyen", name: "Quận Ngô Quyền", latitude: 20.8548, longitude: 106.6952)
            ]
        ),
        ProvinceOption(
            id: "can-tho",
            name: "Cần Thơ",
            latitude: 10.0341,
            longitude: 105.7875,
            districts: [
                DistrictOption(id: "ninh-kieu", name: "Quận Ninh Kiều · Bến Ninh Kiều", latitude: 10.0341, longitude: 105.7875),
                DistrictOption(id: "cai-rang", name: "Quận Cái Răng", latitude: 10.0029, longitude: 105.7539)
            ]
        ),
        ProvinceOption(
            id: "hoi-an",
            name: "Hội An · Quảng Nam",
            latitude: 15.8801,
            longitude: 108.3380,
            districts: [
                DistrictOption(id: "pho-co-ha", name: "Phố cổ Minh An", latitude: 15.8775, longitude: 108.3264),
                DistrictOption(id: "an-bang", name: "Biển An Bàng · Cẩm An", latitude: 15.9136, longitude: 108.3396)
            ]
        ),
        ProvinceOption(
            id: "vung-tau",
            name: "Vũng Tàu",
            latitude: 10.3460,
            longitude: 107.0843,
            districts: [
                DistrictOption(id: "bai-truoc", name: "Bãi Trước · Phường 1", latitude: 10.3477, longitude: 107.0736),
                DistrictOption(id: "bai-sau", name: "Bãi Sau · Thùy Vân", latitude: 10.3418, longitude: 107.0942)
            ]
        )
    ]

    static func province(id: String) -> ProvinceOption {
        provinces.first { $0.id == id } ?? provinces[0]
    }

    static func district(provinceID: String, districtID: String) -> DistrictOption {
        let p = province(id: provinceID)
        return p.districts.first { $0.id == districtID } ?? p.districts[0]
    }
}

enum VietnamVerifiedCatalog {
    private static let now = Date(timeIntervalSince1970: 1_765_000_000)

    private static func item(
        id: String,
        name: String,
        address: String,
        area: String,
        lat: Double,
        lon: Double,
        roles: [ActivityRole],
        cost: Int,
        indoor: Bool,
        hours: String? = nil,
        mustTry: String? = nil,
        note: String? = nil,
        image: String? = nil
    ) -> VerifiedPlace {
        VerifiedPlace(
            id: "local-\(id)",
            name: name,
            address: address,
            area: area,
            latitude: lat,
            longitude: lon,
            roles: roles,
            source: .localVerified,
            openingHours: hours,
            phone: nil,
            websiteURL: nil,
            imageURL: image,
            mustTry: mustTry,
            localSummary: note,
            baseCostPerPersonVND: cost,
            isCostVerified: false,
            isIndoorFriendly: indoor,
            fetchedAt: now
        )
    }

    /// Dữ liệu địa điểm thực tế có tọa độ & địa chỉ thật tại Việt Nam (bao gồm toàn bộ Hà Đông Local Gems từ v1)
    static let allPlaces: [VerifiedPlace] = [
        // --- Hà Nội · Hoàn Kiếm & Ba Đình & Tây Hồ ---
        item(id: "hn-pho-bat-dan", name: "Phở Gia Truyền Bát Đàn", address: "49 Bát Đàn, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0335, lon: 105.8459, roles: [.mealMorning, .mealNoon], cost: 65_000, indoor: true, hours: "06:00–10:00, 18:00–20:30", mustTry: "Phở tái nạm nước trong", note: "Quán phở truyền thống lâu năm ở khu Phố Cổ Hà Nội."),
        item(id: "hn-cafe-giang", name: "Cà Phê Giảng", address: "39 Nguyễn Hữu Huân, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0336, lon: 105.8548, roles: [.coffee, .relax], cost: 45_000, indoor: true, hours: "07:00–22:00", mustTry: "Cà phê trứng nóng", note: "Thương hiệu cà phê trứng kinh điển giữa phố cổ, phù hợp ghé buổi sáng hoặc chiều."),
        item(id: "hn-ho-guom", name: "Không gian đi bộ Hồ Hoàn Kiếm & Đền Ngọc Sơn", address: "Đinh Tiên Hoàng, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0288, lon: 105.8525, roles: [.cultureExplore, .scenicPhoto, .nightWalk], cost: 30_000, indoor: false, hours: "Cả ngày", mustTry: "Dạo quanh cầu Thê Húc & Tháp Bút", note: "Trục cảnh quan trung tâm Hà Nội, rất hợp đi bộ, chụp ảnh và hóng gió."),
        item(id: "hn-bun-cha-hang-manh", name: "Bún Chả Đắc Kim", address: "1 Hàng Mành, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0319, lon: 105.8479, roles: [.mealNoon, .mealEvening], cost: 85_000, indoor: true, hours: "09:00–21:00", mustTry: "Bún chả nem cua bể", note: "Quán bún chả đặc trưng khu Hàng Mành, tiện di chuyển tới các điểm tham quan trung tâm."),
        item(id: "hn-nha-tu-hoa-lo", name: "Di tích Nhà tù Hỏa Lò", address: "1 Hỏa Lò, Trần Hưng Đạo, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0253, lon: 105.8465, roles: [.cultureExplore, .entertainment], cost: 50_000, indoor: true, hours: "08:00–17:00", mustTry: "Thuyết minh tự động trưng bày lịch sử", note: "Điểm tham quan văn hóa - lịch sử trong nhà rất ấn tượng, không lo trời mưa."),
        item(id: "hn-pho-sach-19-12", name: "Phố Sách Hà Nội 19/12", address: "Phố 19 Tháng 12, Trần Hưng Đạo, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0246, lon: 105.8482, roles: [.relax, .scenicPhoto, .cultureExplore], cost: 40_000, indoor: true, hours: "08:00–21:30", mustTry: "Đọc sách & nhâm nhi trà chiều", note: "Không gian yên bình xanh mát với nhiều góc chụp ảnh tinh tế."),
        item(id: "hn-van-mieu", name: "Văn Miếu – Quốc Tử Giám", address: "58 Quốc Tử Giám, Đống Đa, Hà Nội", area: "Đống Đa", lat: 21.0276, lon: 105.8355, roles: [.cultureExplore, .scenicPhoto], cost: 70_000, indoor: false, hours: "08:00–17:00", mustTry: "Khuê Văn Các & Hồ Văn", note: "Quần thể kiến trúc văn hóa tiêu biểu bậc nhất tại Hà Nội."),
        item(id: "hn-hoang-thanh", name: "Hoàng Thành Thăng Long", address: "19C Hoàng Diệu, Ba Đình, Hà Nội", area: "Ba Đình", lat: 21.0352, lon: 105.8403, roles: [.cultureExplore, .scenicPhoto], cost: 70_000, indoor: true, hours: "08:00–17:00", mustTry: "Đoan Môn & khu khảo cổ", note: "Di sản thế giới rộng thoáng, kết hợp cả không gian trưng bày trong nhà và sân vườn."),
        item(id: "hn-bao-tang-my-thuat", name: "Bảo tàng Mỹ thuật Việt Nam", address: "66 Nguyễn Thái Học, Ba Đình, Hà Nội", area: "Ba Đình", lat: 21.0305, lon: 105.8371, roles: [.cultureExplore, .scenicPhoto, .relax], cost: 40_000, indoor: true, hours: "08:30–17:00", mustTry: "Khu tranh sơn mài & kiến trúc Pháp", note: "Điểm hẹn nghệ thuật trong nhà cực đẹp để chụp ảnh và tránh nắng/mưa."),
        item(id: "hn-ho-tay-sunset", name: "Đường Thanh Niên & Chùa Trấn Quốc (Hồ Tây)", address: "Đường Thanh Niên, Tây Hồ, Hà Nội", area: "Tây Hồ", lat: 21.0479, lon: 105.8368, roles: [.scenicPhoto, .nightWalk, .cultureExplore], cost: 25_000, indoor: false, hours: "07:30–22:00", mustTry: "Ngắm hoàng hôn Hồ Tây & kem Hồ Tây", note: "Tuyến đường ngắm hoàng hôn lãng mạn bậc nhất Hà Nội."),
        item(id: "hn-banh-tom-ho-tay", name: "Nhà hàng Bánh Tôm Hồ Tây", address: "1 Đường Thanh Niên, Tây Hồ, Hà Nội", area: "Tây Hồ", lat: 21.0484, lon: 105.8384, roles: [.mealNoon, .mealEvening], cost: 160_000, indoor: true, hours: "09:00–21:30", mustTry: "Bánh tôm nóng giòn bên mặt hồ", note: "View trực diện Hồ Tây và hồ Trúc Bạch thoáng đãng."),
        item(id: "hn-ta-hien", name: "Phố Tạ Hiện & Phố Đêm Phố Cổ", address: "Tạ Hiện, Hàng Buồm, Hoàn Kiếm, Hà Nội", area: "Hoàn Kiếm", lat: 21.0347, lon: 105.8521, roles: [.nightWalk, .entertainment, .mealEvening], cost: 120_000, indoor: false, hours: "17:00–23:30", mustTry: "Ẩm thực phố đêm & nhạc acoustic", note: "Không khí sầm uất về đêm ngay trung tâm Phố Cổ.", image: "https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6e/T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg/960px-T%E1%BA%A1_Hi%E1%BB%87n_Street.jpg"),
        item(id: "hn-lotte-westlake", name: "Lotte Mall West Lake Hanoi", address: "272 Võ Chí Công, Tây Hồ, Hà Nội", area: "Tây Hồ", lat: 21.0764, lon: 105.8124, roles: [.entertainment, .relax, .mealEvening], cost: 180_000, indoor: true, hours: "09:30–22:00", mustTry: "Thủy cung Lotte World & tổ hợp văn hóa phức hợp", note: "Tổ hợp vui chơi - mua sắm - thủy cung trong nhà hiện đại."),

        // --- Bảo tồn nguyên vẹn 13 Hà Đông Local Gems từ bản v1 ---
        item(id: "hd-banh-mi-u-xuan", name: "Bánh Mì U Xuân", address: "Bà Triệu, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9698, lon: 105.7779, roles: [.mealEvening, .nightWalk], cost: 35_000, indoor: true, hours: "15:00–22:00", mustTry: "Bánh mì pate nóng giòn tại quán", note: "Quán bánh mì lâu năm của dân Hà Đông, chỉ mở từ chiều đến tối. Vỏ bánh nướng giòn rụm, pate béo thơm, nước sốt đậm đà — người quen thường xếp hàng lúc tan tầm. Hợp ghé ăn nhẹ buổi tối rồi đi dạo tiếp."),
        item(id: "hd-sua-chua-dui-ga", name: "Sữa Chua Đùi Gà", address: "106 Bế Văn Đàn, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9736, lon: 105.7745, roles: [.relax, .coffee], cost: 35_000, indoor: true, mustTry: "Sữa chua + quẩy đùi gà", note: "Điểm ăn vặt quen thuộc ở trục Bế Văn Đàn, hợp làm chặng nhẹ giữa buổi."),
        item(id: "hd-xoi-trung-beo", name: "Xôi Trung Béo", address: "168 Quang Trung, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9707, lon: 105.7731, roles: [.mealMorning, .mealEvening], cost: 45_000, indoor: true, mustTry: "Xôi sườn cay / xôi thập cẩm", note: "Quán xôi quen thuộc của Hà Đông, hợp chặng ăn no."),
        item(id: "hd-tu-anh-banh-xeo", name: "Tú Anh - Bánh Xèo & Nem Lụi", address: "91 Bế Văn Đàn, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9732, lon: 105.7749, roles: [.mealNoon, .mealEvening], cost: 65_000, indoor: true, mustTry: "Bánh xèo + nem lụi", note: "Quán nhỏ được người quanh khu Bế Văn Đàn yêu thích."),
        item(id: "hd-chan-ga-july", name: "Chân Gà Rút Xương July", address: "95 Bế Văn Đàn, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9734, lon: 105.7747, roles: [.nightWalk, .mealEvening], cost: 75_000, indoor: true, mustTry: "Chân gà rút xương trộn sả ớt", note: "Địa chỉ ăn vặt buổi tối, hợp đi nhóm hoặc ngồi lai rai."),
        item(id: "hd-nem-nuong-mo-lao", name: "Nem Nướng Mỗ Lao", address: "54 Ngõ 140 Trần Phú, Hà Đông, Hà Nội", area: "Mộ Lao · Hà Đông", lat: 20.9806, lon: 105.7874, roles: [.mealNoon, .mealEvening], cost: 60_000, indoor: true, mustTry: "Nem nướng cuốn", note: "Điểm ăn quen thuộc khu Mỗ Lao, dễ ghép với cà phê quanh hồ Văn Quán."),
        item(id: "hd-banh-gio-ao-sen", name: "Bánh Giò Nóng Ao Sen", address: "1 Ao Sen, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9818, lon: 105.7892, roles: [.mealMorning, .relax], cost: 30_000, indoor: true, mustTry: "Bánh giò nóng giò chả", note: "Chặng ăn nhẹ kiểu phố sinh viên Ao Sen."),
        item(id: "hd-xoi-xeo-chi-doan", name: "Xôi Xéo Gà Nấm - Chi Đoàn", address: "161 Tô Hiệu, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9675, lon: 105.7782, roles: [.mealMorning], cost: 40_000, indoor: true, mustTry: "Xôi xéo gà nấm", note: "Điểm xôi trên trục Tô Hiệu, phù hợp bữa sáng."),
        item(id: "hd-cot-dien-quan", name: "Cột Điện Quán", address: "128 Quang Trung, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9719, lon: 105.7746, roles: [.mealMorning, .mealNoon], cost: 55_000, indoor: true, mustTry: "Bánh mì chảo nóng", note: "Điểm ăn nhanh trên trục Quang Trung."),
        item(id: "hd-che-ha-mo-lao", name: "Chè Hà Mộ Lao", address: "15 Mộ Lao, Hà Đông, Hà Nội", area: "Mộ Lao · Hà Đông", lat: 20.9801, lon: 105.7861, roles: [.relax, .coffee], cost: 30_000, indoor: true, mustTry: "Chè thập cẩm / caramen", note: "Điểm tráng miệng nhẹ nhàng gần hồ Văn Quán."),
        item(id: "hd-bun-cha-son-xuyen", name: "Bún Chả Sơn Xuyến", address: "195 Quang Trung, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9693, lon: 105.7719, roles: [.mealNoon], cost: 55_000, indoor: true, mustTry: "Bún chả nướng than", note: "Lựa chọn món truyền thống trên trục Quang Trung, hợp bữa trưa."),
        item(id: "hd-pho-hung-gu", name: "Phở Hùng Gù", address: "Ngõ 195 Quang Trung, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9691, lon: 105.7721, roles: [.mealMorning], cost: 50_000, indoor: true, mustTry: "Phở bò truyền thống", note: "Quán phở quen cụm Quang Trung Hà Đông."),
        item(id: "hd-ho-van-quan", name: "Hồ Văn Quán & Khu Cà phê Ven Hồ", address: "Đường Ven Hồ Văn Quán, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9774, lon: 105.7889, roles: [.coffee, .scenicPhoto, .nightWalk, .relax], cost: 45_000, indoor: false, mustTry: "Cà phê ven hồ & đi dạo chiều tối", note: "Không gian hồ thoáng mát nổi tiếng nhất khu Hà Đông - Văn Quán."),
        item(id: "hd-lang-lua-van-phuc", name: "Làng lụa Vạn Phúc & Phố Ô", address: "Vạn Phúc, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9808, lon: 105.7704, roles: [.cultureExplore, .scenicPhoto, .entertainment], cost: 30_000, indoor: false, hours: "08:00–21:00", mustTry: "Chụp ảnh đường ô rực rỡ & xem dệt lụa truyền thống", note: "Làng nghề văn hóa hơn 1.000 năm tuổi ngay tại Hà Đông."),
        item(id: "hd-aeon-ha-dong", name: "AEON Mall Hà Đông", address: "Dương Nội, Hà Đông, Hà Nội", area: "Hà Đông", lat: 20.9896, lon: 105.7516, roles: [.entertainment, .relax, .mealEvening], cost: 150_000, indoor: true, hours: "10:00–22:00", mustTry: "Tổ hợp vui chơi, mua sắm & ẩm thực trong nhà", note: "Điểm vui chơi giải trí trong nhà quy mô lớn khu phía Tây Hà Nội."),

        // --- TP. Hồ Chí Minh (Quận 1, Quận 3, Bình Thạnh, Thảo Điền) ---
        item(id: "hcm-banh-mi-huynh-hoa", name: "Bánh Mì Sài Gòn - Phố Lê Thị Riêng", address: "26 Lê Thị Riêng, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7713, lon: 106.6915, roles: [.mealMorning], cost: 65_000, indoor: true, hours: "06:30–22:00", mustTry: "Bánh mì đặc ruột thập cẩm", note: "Bữa sáng chuẩn vị Sài Gòn ngay trung tâm Quận 1."),
        item(id: "hcm-duong-sach", name: "Đường Sách TP. Hồ Chí Minh & Nhà thờ Đức Bà", address: "Đường Nguyễn Văn Bình, Bến Nghé, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7802, lon: 106.6994, roles: [.cultureExplore, .coffee, .scenicPhoto], cost: 50_000, indoor: false, hours: "08:00–21:00", mustTry: "Cà phê sách dưới tán cây cổ thụ & Bưu điện Trung tâm", note: "Cụm kiến trúc Pháp - Bưu điện - Đường sách đẹp nhất trung tâm Quận 1."),
        item(id: "hcm-dinh-doc-lap", name: "Dinh Độc Lập", address: "135 Nam Kỳ Khởi Nghĩa, Bến Thành, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7769, lon: 106.6953, roles: [.cultureExplore, .scenicPhoto], cost: 65_000, indoor: true, hours: "08:00–16:30", mustTry: "Kiến trúc modernist & khuôn viên cây xanh", note: "Di tích lịch sử quốc gia đặc biệt, tham quan trong nhà mát mẻ."),
        item(id: "hcm-com-tam-bui-vien", name: "Quán Cơm Tấm & Bếp Việt Nguyễn Du", address: "84 Nguyễn Du, Bến Nghé, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7781, lon: 106.6987, roles: [.mealNoon, .mealEvening], cost: 95_000, indoor: true, hours: "10:00–21:30", mustTry: "Cơm tấm sườn bì chả & canh chua", note: "Bữa trưa đậm vị miền Nam thuận tiện ngay cạnh Dinh Độc Lập."),
        item(id: "hcm-chung-cu-42-nh", name: "Chung cư Cà phê 42 Nguyễn Huệ", address: "42 Nguyễn Huệ, Bến Nghé, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7739, lon: 106.7037, roles: [.coffee, .relax, .scenicPhoto], cost: 65_000, indoor: true, hours: "08:00–22:30", mustTry: "Cà phê ban công nhìn xuống Phố đi bộ Nguyễn Huệ", note: "Tổ hợp cà phê & boutique sáng tạo đặc trưng của giới trẻ Sài Gòn."),
        item(id: "hcm-bao-tang-my-thuat", name: "Bảo tàng Mỹ thuật TP. Hồ Chí Minh", address: "97A Phó Đức Chính, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7699, lon: 106.6992, roles: [.cultureExplore, .scenicPhoto, .entertainment], cost: 30_000, indoor: true, hours: "08:00–17:00", mustTry: "Cầu thang xoắn ốc & ô cửa kính màu cổ điển", note: "Điểm check-in nghệ thuật trong nhà cực kỳ nổi tiếng tại Quận 1."),
        item(id: "hcm-ben-bach-dang", name: "Công viên Bến Bạch Đằng & Saigon Waterbus", address: "10B Tôn Đức Thắng, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7733, lon: 106.7068, roles: [.scenicPhoto, .nightWalk, .entertainment], cost: 30_000, indoor: false, hours: "07:00–22:30", mustTry: "Ngắm sông Sài Gòn & tàu buýt sông hoàng hôn", note: "View cầu Ba Son và bờ sông lộng gió về chiều tối."),
        item(id: "hcm-pho-di-bo-nh", name: "Phố đi bộ Nguyễn Huệ", address: "Nguyễn Huệ, Bến Nghé, Quận 1, TP. Hồ Chí Minh", area: "Quận 1", lat: 10.7744, lon: 106.7035, roles: [.nightWalk, .entertainment, .scenicPhoto], cost: 40_000, indoor: false, hours: "Cả ngày", mustTry: "Dạo mát buổi tối & xem trình diễn đường phố", note: "Trục phố đi bộ sôi động bậc nhất trung tâm TP.HCM."),
        item(id: "hcm-landmark-park", name: "Công viên Vinhomes Central Park & Landmark 81", address: "208 Nguyễn Hữu Cảnh, Bình Thạnh, TP. Hồ Chí Minh", area: "Bình Thạnh", lat: 10.7950, lon: 106.7218, roles: [.scenicPhoto, .entertainment, .mealEvening, .nightWalk], cost: 150_000, indoor: true, hours: "06:00–22:00", mustTry: "Công viên ven sông & tổ hợp ẩm thực trong TTTM", note: "Kết hợp cả dạo công viên ven sông và vui chơi trong nhà."),

        // --- Đà Nẵng ---
        item(id: "dn-mi-quang-1a", name: "Mì Quảng 1A Hải Phòng", address: "1A Hải Phòng, Hải Châu, Đà Nẵng", area: "Hải Châu", lat: 16.0734, lon: 108.2189, roles: [.mealMorning, .mealNoon], cost: 50_000, indoor: true, hours: "06:00–21:00", mustTry: "Mì Quảng tôm thịt bánh tráng nướng", note: "Quán mì Quảng lâu năm ngay trung tâm Hải Châu."),
        item(id: "dn-bao-tang-cham", name: "Bảo tàng Điêu khắc Chăm Đà Nẵng", address: "02 Đường 2 Tháng 9, Hải Châu, Đà Nẵng", area: "Hải Châu", lat: 16.0609, lon: 108.2235, roles: [.cultureExplore, .scenicPhoto], cost: 60_000, indoor: true, hours: "07:00–17:00", mustTry: "Bộ sưu tập bảo vật quốc gia điêu khắc Chăm", note: "Kiến trúc cổ kính nằm ngay đầu Cầu Rồng."),
        item(id: "dn-cong-cafe-bach-dang", name: "Cà phê Ven Sông Hàn – Đường Bạch Đằng", address: "96–98 Bạch Đằng, Hải Châu, Đà Nẵng", area: "Hải Châu", lat: 16.0686, lon: 108.2248, roles: [.coffee, .relax], cost: 55_000, indoor: true, hours: "07:00–23:00", mustTry: "Cà phê cốt dừa nhìn ra sông Hàn", note: "Không gian mát mẻ nhìn thẳng ra bờ sông Hàn."),
        item(id: "dn-bien-my-khe", name: "Bãi biển Mỹ Khê & Công viên Biển Đông", address: "Võ Nguyên Giáp, Sơn Trà, Đà Nẵng", area: "Sơn Trà", lat: 16.0638, lon: 108.2464, roles: [.scenicPhoto, .relax, .nightWalk], cost: 20_000, indoor: false, hours: "Cả ngày", mustTry: "Dạo biển chiều & chụp ảnh hoàng hôn", note: "Một trong những bãi biển đô thị đẹp nhất Việt Nam."),
        item(id: "dn-banh-trang-thit-heo", name: "Ẩm thực Đặc sản Trần – Bánh tráng cuốn thịt heo", address: "04 Lê Duẩn, Hải Châu, Đà Nẵng", area: "Hải Châu", lat: 16.0706, lon: 108.2202, roles: [.mealNoon, .mealEvening], cost: 130_000, indoor: true, hours: "09:00–22:00", mustTry: "Bánh tráng cuốn thịt heo hai đầu da", note: "Nhà hàng rộng rãi, phù hợp đi cặp đôi, bạn bè hoặc gia đình."),
        item(id: "dn-cau-rong", name: "Cầu Rồng & Cầu Tình Yêu Sông Hàn", address: "Trần Hưng Đạo, Sơn Trà, Đà Nẵng", area: "Sơn Trà", lat: 16.0614, lon: 108.2294, roles: [.nightWalk, .scenicPhoto, .entertainment], cost: 30_000, indoor: false, hours: "Cả ngày", mustTry: "Đi dạo bờ Đông sông Hàn ngắm Cầu Rồng lên đèn", note: "Điểm dạo mát buổi tối biểu tượng của Đà Nẵng."),

        // --- Đà Lạt ---
        item(id: "dl-banh-can-nha-chung", name: "Bánh Căn Nhà Chung Đà Lạt", address: "13 Nhà Chung, Phường 3, Đà Lạt", area: "Trung tâm Đà Lạt", lat: 11.9355, lon: 108.4394, roles: [.mealMorning], cost: 45_000, indoor: true, hours: "06:30–11:30", mustTry: "Bánh căn trứng lòng đào xíu mại nóng", note: "Bữa sáng ấm bụng đúng chất sương sớm Đà Lạt."),
        item(id: "dl-ho-xuan-huong", name: "Hồ Xuân Hương & Quảng trường Lâm Viên", address: "Trần Quốc Toản, Đà Lạt", area: "Trung tâm Đà Lạt", lat: 11.9409, lon: 108.4452, roles: [.scenicPhoto, .coffee, .nightWalk], cost: 45_000, indoor: false, hours: "Cả ngày", mustTry: "Chụp ảnh Nụ hoa Atiso & dạo quanh hồ", note: "Trái tim cảnh quan của thành phố ngàn hoa."),
        item(id: "dl-ga-da-lat", name: "Ga Đà Lạt Cổ", address: "1 Quang Trung, Phường 10, Đà Lạt", area: "Phường 10 · Đà Lạt", lat: 11.9416, lon: 108.4552, roles: [.cultureExplore, .scenicPhoto], cost: 50_000, indoor: true, hours: "07:30–17:00", mustTry: "Toa tàu gỗ cổ & kiến trúc Art Deco", note: "Nhà ga cổ nhất Đông Dương với nhiều góc chụp ảnh hoài cổ."),
        item(id: "dl-lau-ga-la-e", name: "Lẩu Gà Lá É Tao Ngộ", address: "05 Đường 3 Tháng 4, Phường 3, Đà Lạt", area: "Phường 3 · Đà Lạt", lat: 11.9308, lon: 108.4439, roles: [.mealNoon, .mealEvening], cost: 135_000, indoor: true, hours: "09:00–22:00", mustTry: "Lẩu gà lá é măng tươi nóng hổi", note: "Món đặc sản cực hợp tiết trời se lạnh Đà Lạt."),
        item(id: "dl-cho-dem", name: "Chợ Đêm Đà Lạt & Phố Hòa Bình", address: "Nguyễn Thị Minh Khai, Phường 1, Đà Lạt", area: "Trung tâm Đà Lạt", lat: 11.9424, lon: 108.4367, roles: [.nightWalk, .entertainment], cost: 50_000, indoor: false, hours: "17:30–23:00", mustTry: "Sữa đậu nành nóng & bánh tráng nướng", note: "Không khí nhộn nhịp đặc trưng mỗi tối tại Đà Lạt.")
    ]

    static func placesNear(center: CLLocationCoordinate2D, radiusMeters: Double) -> [VerifiedPlace] {
        let origin = CLLocation(latitude: center.latitude, longitude: center.longitude)
        return allPlaces
            .filter { $0.clLocation.distance(from: origin) <= radiusMeters }
            .sorted { $0.clLocation.distance(from: origin) < $1.clLocation.distance(from: origin) }
    }
}
