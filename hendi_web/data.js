window.HENDI_DATA = (() => {
  const checked = "30/09/2026";
  const venues = [
    {id:"hoan-kiem",name:"Hồ Hoàn Kiếm",type:"Đi dạo",area:"Hoàn Kiếm",address:"Hồ Hoàn Kiếm, Hoàn Kiếm, Hà Nội",spend:[0,80000],tags:["outdoor","free","sunset"],rating:4.3,reviews:13829},
    {id:"hidden-gem",name:"Hidden Gem Coffee",type:"Café",area:"Hoàn Kiếm",address:"1 Hàng Mắm, Hoàn Kiếm, Hà Nội",spend:[100000,200000],tags:["cafe","quiet","first-date"],rating:4.8,reviews:4550},
    {id:"ceramic-club",name:"Ceramic Club - Hàng Buồm",type:"Workshop",area:"Hoàn Kiếm",address:"119 Hàng Buồm, Hoàn Kiếm, Hà Nội",spend:[300000,900000],tags:["workshop","pottery","indoor"],rating:4.8,reviews:599},
    {id:"authentic-pottery",name:"Authentic Bát Tràng - Ceramic Workshop",type:"Workshop",area:"Hoàn Kiếm",address:"115 Hàng Gai, Hoàn Kiếm, Hà Nội",spend:[350000,900000],tags:["workshop","pottery","indoor"],rating:4.9,reviews:1200},
    {id:"cloud-nine",name:"Cloud Nine Restaurant Hanoi",type:"Ăn tối",area:"Hoàn Kiếm",address:"27 Hàng Bè, Hoàn Kiếm, Hà Nội",spend:[900000,1800000],tags:["dinner","romantic","premium"],rating:4.9,reviews:948},
    {id:"le-ciel",name:"Le Ciel Sky Bar",type:"Rooftop",area:"Hoàn Kiếm",address:"35 Hàng Trống, Hoàn Kiếm, Hà Nội",spend:[400000,800000],tags:["rooftop","sunset","romantic"],rating:4.9,reviews:1772},
    {id:"viet",name:"VIET Restaurant Hanoi",type:"Ăn tối",area:"Hoàn Kiếm",address:"16 Hàng Da, Hoàn Kiếm, Hà Nội",spend:[500000,1100000],tags:["dinner","vietnamese","date"],rating:4.9,reviews:3142},
    {id:"tenement",name:"Tenement Coffee and Wine Bar",type:"Café / Wine",area:"Hoàn Kiếm",address:"1B Lê Phụng Hiểu, Hoàn Kiếm, Hà Nội",spend:[120000,450000],tags:["cafe","wine","quiet"],rating:4.9,reviews:1368},
    {id:"social-club",name:"Hanoi Social Club",type:"Café / Ăn",area:"Hoàn Kiếm",address:"6 ngõ Hội Vũ, Hoàn Kiếm, Hà Nội",spend:[250000,650000],tags:["cafe","dinner","cozy"],rating:4.4,reviews:4280},
    {id:"coffee-station",name:"Hanoi Coffee Station & Restaurant",type:"Café",area:"Hoàn Kiếm",address:"44 Hàng Bè, Hoàn Kiếm, Hà Nội",spend:[100000,220000],tags:["cafe","daytime"],rating:4.8,reviews:2576},
    {id:"khue",name:"Khuê Restaurant",type:"Ăn tối",area:"Ba Đình",address:"46A Nguyễn Trường Tộ, Ba Đình, Hà Nội",spend:[550000,1200000],tags:["dinner","quiet","make-up"],rating:4.9,reviews:1816},
    {id:"tranquil",name:"Tranquil Books & Coffee",type:"Café",area:"Ba Đình",address:"19 Cao Bá Quát, Ba Đình, Hà Nội",spend:[80000,220000],tags:["cafe","quiet","rainy"],rating:4.5,reviews:884},
    {id:"miss-terry",name:"Miss Terry - Escape Rooms",type:"Trò chơi",area:"Ba Đình",address:"168 Ngọc Khánh, Ba Đình, Hà Nội",spend:[450000,800000],tags:["game","indoor","fun"],rating:4.8,reviews:578},
    {id:"puppet",name:"Nhà Hát Múa Rối Thăng Long",type:"Biểu diễn",area:"Hoàn Kiếm",address:"57B Đinh Tiên Hoàng, Hoàn Kiếm, Hà Nội",spend:[200000,400000],tags:["culture","family","indoor"],rating:4.4,reviews:23966},
    {id:"hoa-phu",name:"Hoa Phu - Local Art & Workshop & Coffee",type:"Workshop / Café",area:"Hoàn Kiếm",address:"25 Hàng Mành, Hoàn Kiếm, Hà Nội",spend:[180000,500000],tags:["workshop","cafe","art"],rating:5.0,reviews:74},
    {id:"hoang",name:"Nhà Hàng Hoàng",type:"Ăn Việt",area:"Hoàn Kiếm",address:"54 Hàng Buồm, Hoàn Kiếm, Hà Nội",spend:[250000,600000],tags:["vietnamese","family","casual"],rating:4.9,reviews:33537},
    {id:"hong-hoai",name:"Hong Hoai's Restaurant",type:"Ăn Việt",area:"Hoàn Kiếm",address:"20 Hàng Bồ, Hoàn Kiếm, Hà Nội",spend:[250000,600000],tags:["vietnamese","family","casual"],rating:4.9,reviews:24885},
    {id:"ethnology",name:"Bảo tàng Dân tộc học Việt Nam",type:"Bảo tàng",area:"Cầu Giấy",address:"Nguyễn Văn Huyên, Nghĩa Đô, Cầu Giấy, Hà Nội",spend:[80000,180000],tags:["museum","family","daytime"],rating:4.6,reviews:15603},
    {id:"hanoi-museum",name:"Bảo tàng Hà Nội",type:"Bảo tàng",area:"Nam Từ Liêm",address:"Phạm Hùng, Nam Từ Liêm, Hà Nội",spend:[0,150000],tags:["museum","family","daytime"],rating:4.3,reviews:4941},
    {id:"aeon-long-bien",name:"AEON Mall Long Biên",type:"Mall",area:"Long Biên",address:"27 Cổ Linh, Long Biên, Hà Nội",spend:[300000,1200000],tags:["mall","family","rainy"],rating:4.6,reviews:19919},
    {id:"timezone-center",name:"Timezone Hanoi Centre",type:"Bowling / Arcade",area:"Ba Đình",address:"175 Nguyễn Thái Học, Ba Đình, Hà Nội",spend:[300000,850000],tags:["bowling","game","indoor"],rating:4.9,reviews:657},
    {id:"timezone-aeon",name:"Timezone AEON Mall Hà Đông",type:"Bowling / Arcade",area:"Hà Đông",address:"AEON Mall Hà Đông, Dương Nội, Hà Đông, Hà Nội",spend:[300000,850000],tags:["bowling","game","family"],rating:4.9,reviews:2672},
    {id:"mizumi",name:"Mizumi Westlake",type:"Ăn Nhật",area:"Tây Hồ",address:"Fraser Suites, 51 Xuân Diệu, Tây Hồ, Hà Nội",spend:[1200000,2500000],tags:["dinner","premium","romantic"],rating:4.8,reviews:704},
    {id:"tim-ho-wan",name:"Tim Ho Wan - L7 West Lake",type:"Dimsum",area:"Tây Hồ",address:"Ngõ 683 Lạc Long Quân, Tây Hồ, Hà Nội",spend:[800000,1400000],tags:["dinner","family","premium"],rating:4.7,reviews:264},
    {id:"au-lac",name:"Au Lac Family Restaurant",type:"Ăn gia đình",area:"Hoàn Kiếm",address:"23 Ngõ Huyện, Hoàn Kiếm, Hà Nội",spend:[300000,750000],tags:["family","vietnamese"],rating:4.9,reviews:2912},
    {id:"west-lake",name:"Hồ Tây",type:"Đi dạo",area:"Tây Hồ",address:"Hồ Tây, Tây Hồ, Hà Nội",spend:[0,120000],tags:["outdoor","sunset","free"]},
    {id:"tran-quoc",name:"Chùa Trấn Quốc",type:"Tham quan",area:"Tây Hồ",address:"46 Thanh Niên, Tây Hồ, Hà Nội",spend:[0,50000],tags:["culture","family","sunset"]},
    {id:"lotte-sky",name:"Lotte Observation Deck",type:"Ngắm cảnh",area:"Ba Đình",address:"54 Liễu Giai, Ba Đình, Hà Nội",spend:[400000,700000],tags:["view","sunset","indoor"]},
    {id:"times-city",name:"VinKE & Thủy cung Times City",type:"Vui chơi",area:"Hai Bà Trưng",address:"458 Minh Khai, Hai Bà Trưng, Hà Nội",spend:[500000,1400000],tags:["kids","family","indoor"]},
    {id:"water-park",name:"Công viên nước Hồ Tây",type:"Vui chơi",area:"Tây Hồ",address:"614 Lạc Long Quân, Tây Hồ, Hà Nội",spend:[300000,900000],tags:["kids","family","outdoor","summer"]},
    {id:"temple-literature",name:"Văn Miếu - Quốc Tử Giám",type:"Tham quan",area:"Đống Đa",address:"58 Quốc Tử Giám, Đống Đa, Hà Nội",spend:[60000,180000],tags:["culture","family","daytime"]},
    {id:"hoa-lo",name:"Di tích Nhà tù Hỏa Lò",type:"Bảo tàng",area:"Hoàn Kiếm",address:"1 Hỏa Lò, Hoàn Kiếm, Hà Nội",spend:[100000,250000],tags:["museum","culture","indoor"],rating:4.5,reviews:23505},
    {id:"bat-trang",name:"Làng gốm Bát Tràng",type:"Đi chơi nửa ngày",area:"Gia Lâm",address:"Làng gốm Bát Tràng, Gia Lâm, Hà Nội",spend:[300000,1000000],tags:["pottery","family","daytrip"]},
    {id:"long-bien-bridge",name:"Cầu Long Biên",type:"Ngắm hoàng hôn",area:"Long Biên",address:"Cầu Long Biên, Hà Nội",spend:[0,80000],tags:["sunset","outdoor","free"]},
    {id:"lotte-mall",name:"Lotte Mall West Lake Hanoi",type:"Mall",area:"Tây Hồ",address:"272 Võ Chí Công, Tây Hồ, Hà Nội",spend:[300000,1800000],tags:["mall","family","rainy"]},
    {id:"quan-an-ngon",name:"Quán Ăn Ngon",type:"Ăn gia đình",area:"Hoàn Kiếm",address:"18 Phan Bội Châu, Hoàn Kiếm, Hà Nội",spend:[400000,900000],tags:["family","vietnamese"]}
  ].map(v => ({...v, checked}));

  const C = {
    first:{name:"Lần đầu hẹn hò",emoji:"💗"},
    dating:{name:"Đang tìm hiểu",emoji:"💕"},
    love:{name:"Đang yêu",emoji:"❤️"},
    makeup:{name:"Làm lành",emoji:"🥺"},
    kids:{name:"Gia đình riêng & con cái",emoji:"👨‍👩‍👧"},
    family:{name:"Bố mẹ / anh chị",emoji:"🏡"}
  };

  const p = (id,category,title,area,duration,budget,stops,vibe,note,rainy=true) =>
    ({id,category,title,area,duration,budgetMin:budget[0],budgetMax:budget[1],stops,vibe,note,rainy});

  const plans = [
    p("f01","first","Không ngại lần đầu","Hoàn Kiếm","4–5 giờ",[550000,1200000],["ceramic-club","hidden-gem","hoan-kiem"],"Có hoạt động chung • dễ nói chuyện","Làm gốm trước để đỡ bí chủ đề, cuối buổi đi dạo."),
    p("f02","first","Café → Ăn tối → Rooftop","Hoàn Kiếm","4 giờ",[950000,1800000],["hidden-gem","viet","le-ciel"],"Chỉn chu vừa đủ","Đi từ nhẹ đến lãng mạn, không cần di chuyển xa."),
    p("f03","first","Văn hóa phố cổ","Hoàn Kiếm","4 giờ",[500000,950000],["coffee-station","puppet","hong-hoai"],"Nhẹ nhàng • nhiều chuyện để nói","Hợp nếu cả hai thích trải nghiệm Hà Nội."),
    p("f04","first","Game nhẹ rồi ăn","Ba Đình","3–4 giờ",[850000,1500000],["timezone-center","khue"],"Vui • bớt ngượng","Bowling/arcade tạo nhịp vui trước khi ngồi ăn."),
    p("f05","first","Art date trong nhà","Hoàn Kiếm","3–4 giờ",[500000,1050000],["hoa-phu","tenement","hoan-kiem"],"Nghệ thuật • chill","Hợp ngày mưa hoặc muốn buổi hẹn gọn."),
    p("f06","first","Sách & bữa tối yên tĩnh","Ba Đình","3 giờ",[600000,1250000],["tranquil","khue"],"Ít ồn • dễ nói chuyện","Ưu tiên cuộc trò chuyện hơn check-in."),
    p("f07","first","Hoàng hôn Hồ Tây","Tây Hồ","3–4 giờ",[850000,1550000],["tran-quoc","west-lake","tim-ho-wan"],"Sunset • lịch sự","Bắt đầu trước hoàng hôn khoảng 60 phút.",false),
    p("f08","first","Phố cổ tiết kiệm","Hoàn Kiếm","3–4 giờ",[350000,750000],["hidden-gem","hoan-kiem","hoang"],"Dễ đi • chi phí vừa","Không cần đặt bàn cầu kỳ."),

    p("d01","dating","Escape room → Dinner","Ba Đình","4 giờ",[1000000,1900000],["miss-terry","khue"],"Có teamwork • vui","Hợp khi đã nói chuyện khá thoải mái."),
    p("d02","dating","Workshop → Rooftop","Hoàn Kiếm","4–5 giờ",[850000,1650000],["authentic-pottery","viet","le-ciel"],"Có kỷ niệm mang về","Có thể đổi pottery sang art workshop."),
    p("d03","dating","Skyline Tây Hồ","Ba Đình","4 giờ",[1700000,3200000],["lotte-sky","west-lake","mizumi"],"View đẹp • premium","Đặt bàn Mizumi trước nếu đi cuối tuần."),
    p("d04","dating","Bowling Hà Đông","Hà Đông","4 giờ",[700000,1500000],["timezone-aeon"],"Năng động • indoor","Ăn tối ngay trong mall, ít phải di chuyển."),
    p("d05","dating","Hẹn hò nghệ thuật","Hoàn Kiếm","4 giờ",[650000,1300000],["hoa-phu","cloud-nine"],"Art • dinner","Workshop nhẹ rồi chuyển sang bữa tối đẹp."),
    p("d06","dating","Một buổi Bát Tràng","Gia Lâm","5–6 giờ",[600000,1500000],["bat-trang"],"Roadtrip ngắn • pottery","Nên đi ban ngày và tránh giờ cao điểm."),
    p("d07","dating","Long Biên sunset","Long Biên","3–4 giờ",[350000,850000],["long-bien-bridge","aeon-long-bien"],"Hoàng hôn • casual","Plan rẻ, thoải mái và dễ kéo dài."),
    p("d08","dating","Museum → Wine","Hoàn Kiếm","4 giờ",[450000,950000],["hoa-lo","tenement"],"Có chiều sâu • yên tĩnh","Hợp người thích lịch sử và trò chuyện."),

    p("l01","love","Anniversary phố cổ","Hoàn Kiếm","4 giờ",[1500000,2800000],["cloud-nine","le-ciel","hoan-kiem"],"Kỷ niệm • premium","Đặt bàn đẹp và đi bộ sau bữa tối."),
    p("l02","love","Japanese date Hồ Tây","Tây Hồ","4 giờ",[1500000,2900000],["west-lake","mizumi"],"Riêng tư • premium","Đi sunset trước bữa tối."),
    p("l03","love","Tự tay làm quà cho nhau","Hoàn Kiếm","4–5 giờ",[850000,1700000],["ceramic-club","tenement","viet"],"Có vật kỷ niệm","Giữ sản phẩm làm kỷ niệm ngày hẹn."),
    p("l04","love","Sky view & dinner","Ba Đình","4 giờ",[1200000,2300000],["lotte-sky","khue"],"View cao • dinner","Hợp sinh nhật hoặc dịp đặc biệt."),
    p("l05","love","Chill cả chiều","Hoàn Kiếm","5 giờ",[700000,1500000],["social-club","hoan-kiem","cloud-nine"],"Chậm • thoải mái","Không nhồi quá nhiều hoạt động."),
    p("l06","love","Date ngày mưa","Tây Hồ","4 giờ",[1100000,2200000],["lotte-mall","tim-ho-wan"],"Indoor • không lo thời tiết","Có thể thêm phim trong mall."),
    p("l07","love","Kỷ niệm Hà Nội","Hoàn Kiếm","5 giờ",[850000,1650000],["hoa-lo","coffee-station","cloud-nine"],"Culture • dinner","Ban ngày tham quan, tối ăn đẹp."),
    p("l08","love","Half-day Bát Tràng","Gia Lâm","6 giờ",[800000,1800000],["bat-trang","hong-hoai"],"Đi xa nhẹ • có ảnh đẹp","Cuối buổi quay về phố cổ ăn tối."),

    p("m01","makeup","Nói chuyện trước, ăn sau","Ba Đình","3 giờ",[600000,1300000],["tranquil","khue"],"Yên tĩnh • ít áp lực","Không xếp hoạt động ồn trước khi nói chuyện."),
    p("m02","makeup","Café kín đáo → đi bộ","Hoàn Kiếm","2–3 giờ",[150000,500000],["tenement","hoan-kiem"],"Đơn giản • không gượng ép","Nếu ổn mới quyết định ăn tiếp."),
    p("m03","makeup","Hồ Tây nhẹ nhàng","Tây Hồ","3 giờ",[350000,950000],["tran-quoc","west-lake","tim-ho-wan"],"Không gian mở • sunset","Có thể bỏ bữa tối nếu cần thời gian riêng.",false),
    p("m04","makeup","Art therapy date","Hoàn Kiếm","3–4 giờ",[450000,1000000],["hoa-phu","hidden-gem"],"Nhẹ nhàng • cùng làm gì đó","Workshop giúp giảm áp lực phải nói liên tục."),
    p("m05","makeup","Bữa tối chỉn chu","Hoàn Kiếm","2–3 giờ",[900000,1800000],["cloud-nine","hoan-kiem"],"Tập trung vào nhau","Không thêm nhiều điểm để tránh mệt."),
    p("m06","makeup","Sách → Dinner","Ba Đình","3 giờ",[650000,1250000],["tranquil","khue"],"Quiet date","Hợp khi cần một buổi bình tĩnh."),
    p("m07","makeup","Phố cổ tối giản","Hoàn Kiếm","3 giờ",[350000,750000],["hidden-gem","hong-hoai"],"Dễ tiếp cận • không quá formal","Không tạo cảm giác buổi hẹn quá nặng."),
    p("m08","makeup","Mưa vẫn đi được","Tây Hồ","3–4 giờ",[800000,1600000],["lotte-mall","tim-ho-wan"],"Indoor • tiện","Không phải di chuyển ngoài trời."),

    p("k01","kids","Times City cả buổi","Hai Bà Trưng","5–6 giờ",[900000,2200000],["times-city"],"Trẻ em • indoor","Tính ngân sách theo số người lớn/trẻ em."),
    p("k02","kids","Dân tộc học → ăn gia đình","Cầu Giấy","4–5 giờ",[500000,1100000],["ethnology","au-lac"],"Giáo dục • nhẹ nhàng","Bảo tàng ban ngày, ăn tối sớm."),
    p("k03","kids","Múa rối → Hồ Gươm","Hoàn Kiếm","4 giờ",[500000,1200000],["puppet","hoan-kiem","au-lac"],"Trẻ nhỏ • trung tâm","Đi cuối tuần để khu hồ đi bộ vui hơn."),
    p("k04","kids","AEON Long Biên","Long Biên","5 giờ",[800000,2000000],["aeon-long-bien"],"Indoor • ăn chơi một chỗ","Hợp ngày mưa hoặc nắng nóng."),
    p("k05","kids","Bowling + Mall","Hà Đông","5 giờ",[850000,1900000],["timezone-aeon"],"Năng động • indoor","Có nhiều lựa chọn ăn ngay trong mall."),
    p("k06","kids","Bảo tàng Hà Nội → Mall","Nam Từ Liêm","5 giờ",[500000,1500000],["hanoi-museum","lotte-mall"],"Giáo dục • dễ nghỉ","Không nhồi hoạt động quá dày."),
    p("k07","kids","Công viên nước Hồ Tây","Tây Hồ","5–6 giờ",[700000,1800000],["water-park","tim-ho-wan"],"Mùa hè • vận động","Kiểm tra lịch mở cửa theo mùa.",false),
    p("k08","kids","Bát Tràng gia đình","Gia Lâm","6 giờ",[800000,1900000],["bat-trang"],"Làm gốm • trải nghiệm","Trẻ có đồ tự làm mang về."),

    p("a01","family","Văn Miếu → ăn Việt","Đống Đa","4 giờ",[500000,1100000],["temple-literature","quan-an-ngon"],"Lịch sự • nhiều thế hệ","Đi ban ngày và ăn sớm."),
    p("a02","family","Hồ Gươm → Múa rối → Ăn","Hoàn Kiếm","5 giờ",[700000,1500000],["hoan-kiem","puppet","au-lac"],"Truyền thống • dễ đi","Ít phải di chuyển xa."),
    p("a03","family","Dân tộc học gia đình","Cầu Giấy","5 giờ",[600000,1300000],["ethnology","quan-an-ngon"],"Văn hóa • ban ngày","Hợp cả bố mẹ và trẻ lớn."),
    p("a04","family","Hồ Tây thong thả","Tây Hồ","4 giờ",[800000,1600000],["tran-quoc","west-lake","tim-ho-wan"],"View hồ • ngồi thoải mái","Tránh giờ nắng gắt.",false),
    p("a05","family","Phố cổ truyền thống","Hoàn Kiếm","4 giờ",[550000,1200000],["hoan-kiem","hoang","coffee-station"],"Ăn Việt • đi bộ nhẹ","Có thể rút ngắn nếu có người lớn tuổi."),
    p("a06","family","Bát Tràng nhiều thế hệ","Gia Lâm","6 giờ",[900000,2100000],["bat-trang"],"Đi chơi nửa ngày","Ưu tiên xe riêng/Grab 7 chỗ."),
    p("a07","family","Mall ngày mưa","Tây Hồ","5 giờ",[1000000,2300000],["lotte-mall","tim-ho-wan"],"Indoor • tiện nghỉ","Có chỗ ngồi và nhiều lựa chọn ăn."),
    p("a08","family","Bảo tàng → bữa tối","Hoàn Kiếm","4 giờ",[600000,1400000],["hoa-lo","au-lac"],"Lịch sử • gia đình","Phù hợp nhóm người lớn, ít trẻ nhỏ.")
  ];

  return {checked, venues, categories:C, plans};
})();
