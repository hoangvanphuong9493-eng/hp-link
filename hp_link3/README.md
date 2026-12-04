# HP LINK 3.40.0 — Liên kết giường như OneClick; mộng khoan mồi tự tránh nhau ở hồi / vách giữa chung

- **Giường tạo đúng 16 liên kết như OneClick.** Kiểm tra trên giường "PB G" trong file d764a064-Untitled.skp:
  - 4 tấm Hồi (Hồi kép trái, phải) ↔ Tấm nóc và ↔ Tấm đáy trong: D12.
  - Thanh chia đứng ↔ Tấm nóc và ↔ Tấm đáy trong: D12, 2 cam ở 50 và 135 mm. Đoạn tiếp xúc dài 185 mm vì đầu thanh khấc 65 mm để ôm Tấm ngang.
  - 3 Thanh chia ngang ↔ Hồi trái trong và ↔ Hồi phải trong: D12, 2 cam ở 50 và 135 mm.
  - **Đã hết 8 lỗi "CAM mặt: vượt biên tấm".** Nguyên nhân: với thanh có khấc ở đầu, HP LINK tìm tiếp xúc trên phần khấc rồi kiểm tra cam theo đúng phần khấc rộng 17,5 mm. Nay vị trí lỗ được kiểm tra theo hình thật của cả tấm.
  - **Thanh chia đứng và Thanh chia ngang cắt khấu vào nhau (halved joint):** không khoan cam, như OneClick. Trước đây HP LINK khoan cam ngay ở chỗ khấu. Danh sách bỏ qua ghi "Hai tấm cắt khấu vào nhau".
  - Tấm đứng / Tấm ngang 65 mm vẫn không liên kết vì dưới "Chiều dài tối thiểu cho liên kết" (90 mm), như OneClick.
- **Mặt cam trên giường:**
  - **Hồi kép:** cả 2 lớp đặt cam ở mặt quay vào trong giường, như OneClick. Trước đây Hồi ngoài bị đặt cam ra mặt ngoài giường, lộ ra ngoài.
  - **Giường là tủ OneClick nằm ngửa.** HP LINK nay xét mặt cam theo chiều đứng của chính tủ đó. Thanh chia ngang được coi là đợt của tủ: cam quay về phía chân giường (Tấm đáy) nếu cách đáy không quá "Cao đổi mặt cam", xa hơn thì quay về phía đầu giường.
  - Trong file mẫu, OneClick quay cam của thanh chia ngang gần đầu giường (cách đáy 1.576 mm) về phía đầu giường. Cài đặt của bạn đang là 1600 nên HP LINK quay về phía chân. Muốn giống hệt thì đặt "Cao đổi mặt cam" ≤ 1575, ví dụ 1500.
  - Tủ đứng bình thường không đổi gì.
- **Mộng có khoan mồi ở Mặt đối diện tự tránh nhau trên hồi / vách giữa chung** (đợt hai bên cùng cao độ):
  - Trước đây lỗ mồi của bên này rơi vào ổ mộng của bên kia.
  - Nay HP LINK tự dời vị trí mộng của một bên (bước 10 mm, tối đa 120 mm) cho tới khi:
    - lỗ mồi cách ổ mộng và lỗ của bên kia ít nhất "Lệch liên kết hai mặt cùng tấm" (10 mm);
    - hai ổ mộng không chồng nhau xuyên qua tấm.
  - Áp dụng khi chạy bộ quy tắc, khi tạo bằng tay và khi Cập nhật. Cập nhật nhiều lần vẫn giữ nguyên vị trí.
  - Ví dụ: vách có Đợt 1 và Đợt 1-1 cùng cao 360, mẫu Dogbone 60 có L3 = L4 = 20. Mộng bên phải dời 110 mm, lỗ mồi cách ổ mộng 27,8 mm.
  - Bộ quy tắc dùng camdogbone cho đợt hai bên vách: trước đây bỏ qua một liên kết vì "xung đột", nay tạo đủ cả hai.
  - Sửa lỗi "Dogbone âm: không nằm trên mặt thật của tấm" khi mộng bị dời sát mép tấm. Vị trí dời nay phải nằm hẳn trong tấm.

# HP LINK 3.39.0 — Mặt đối diện riêng cho D1 và D2 của mộng Dogbone

- **Mặt đối diện tách riêng**: nhóm Gia công D1 và nhóm Gia công D2 của mẫu Dogbone mỗi nhóm có ô **"Mặt đối diện (khoan từ mặt ngoài tấm nhận)"**. Tích ô nào thì lỗ đó nằm ở mặt ngoài tấm nhận (ví dụ mặt ngoài của hồi khi đợt bắt vào hồi). Ô không tích thì lỗ vẫn ở mặt mộng âm.
- Ô "Mặt đối diện" chung của mẫu Dogbone được bỏ khỏi trang cài đặt. Mẫu đã tích ô chung ở bản 3.38 tự chuyển thành tích cả D1 và D2. Liên kết lưu từ bản 3.38 vẫn đọc ô chung như trước.
- **Lưu cài đặt mẫu** nay nhắc: liên kết đã tạo vẫn giữ bản sao mẫu cũ, bấm **"Áp dụng cho liên kết đã tạo"** để chúng nhận thay đổi. Trong file Untitled.skp, 2 liên kết Dogbone 60_KHOANMOI (đợt – hồi) được tạo khi chưa tích Mặt đối diện, nên lỗ vẫn ở mặt mộng âm.

# HP LINK 3.38.0 — mộng Dogbone: kiểu đường cắt D1 / D2 và Mặt đối diện

- **Kiểu đường cắt cho lỗ D1, D2 của mộng Dogbone** (Mẫu liên kết → Dogbone, nhóm Gia công D1 / D2): chọn Khoan, Cắt trong, Cắt ngoài, Phay hốc… Mặc định là Khoan, đúng như trước. Mẫu đã lưu (ví dụ Dogbone 60_KHOANMOI) được tự thêm 2 ô này khi mở cài đặt.
- **Mặt đối diện** (ô tích trong mẫu Dogbone): trước đây tích vào thì báo lỗi "cần xác minh cấu hình". Nay lỗ D1 / D2 được khoan từ mặt ngoài của tấm nhận, đúng chỗ bắt vít từ ngoài vào mộng. Rãnh âm và mộng dương giữ nguyên. Nếu mặt ngoài đó có liên kết khác trùng chỗ, ví dụ đợt ở khoang bên kia thanh chia, liên kết bị bỏ qua và báo "xung đột".
- Mẫu Dogbone không đặt D1 / D2 thì không đổi gì.

# HP LINK 3.37.0 — lỗ khoan mồi bản lề trên cánh, Tìm theo ID nhẹ hơn nữa

- **Lỗ khoan mồi bản lề trên cánh (như OneClick)**: trong mẫu bản lề (Mẫu liên kết → Bản lề), các ô **L2** (khoảng cách 2 lỗ mồi), **L3** (cách mép cánh) và nhóm **Lỗ khoan mồi trên cánh (D1)** (đường kính, dao, độ sâu, số lượt, kiểu cắt) nay có tác dụng.
  - Mỗi chén có 2 lỗ D1, cách nhau L2 dọc cạnh cánh (mỗi bên tâm chén L2/2) và cách mép cánh L3; L3 = 0 thì nằm trên đường tâm chén (M).
  - Lỗ mồi đi cùng chén: xóa vị trí, di chuyển, đổi bên, Cập nhật đều theo chén.
  - Xuất dạng OneClick: mỗi chén có một đối tượng `hinge31` chứa 2 lỗ, cùng `minifixID` với chén `hinge35`, cấu hình giống hệt OneClick (đọc từ file Untitled.skp).
  - Mẫu chưa đặt D1 / L2 (bằng 0) thì bản lề giữ nguyên như trước.
- **Tìm theo ID nhẹ hơn**: mỗi lần tìm chỉ ẩn / hiện phần khác với lần trước. Tìm tiếp trong cùng tủ chỉ đổi 2 đối tượng thay vì hàng trăm. Không còn ghi dấu lên từng đối tượng bị ẩn, chỉ lưu một danh sách trong model. Chỉ mục ID được dựng sẵn ngay khi mở cửa sổ Tìm.

# HP LINK 3.36.0 — Tìm theo ID nhanh, chọn đúng tấm mang ID

- **Tìm theo ID không còn lag**: trước đây mỗi lần tìm phải duyệt lại cả model, kể cả bên trong từng tấm. Bước "hiện lại phần đã ẩn" còn quét mọi cạnh, mặt của mọi tấm (mỗi lỗ khoan tròn 96 nét). Nay:
  - HP LINK dựng chỉ mục ID một lần, giữ lại tới khi model thay đổi, và không đi vào bên trong tấm.
  - HP LINK nhớ những gì đã ẩn để hiện lại ngay.
  - Model thử 804 tấm, khoảng 916.000 nét lỗ khoan: lần đầu 1,5 s → 0,28 s, các lần sau 0,5 s → 2 ms.
- **ID thật của tấm**: tìm theo ID mà Đặt tên nhóm gán cho tấm, tức số in trên tem. Số trong ngoặc ở tên do OneClick tự ghi (tủ chưa Đặt tên nhóm) chỉ dùng khi không tấm nào mang ID HP LINK đó, nên không còn lẫn tấm khác trùng số.
- **Chọn đúng tấm**: HP LINK mở vào nhóm chứa tấm và chọn chính tấm, không chọn cả cụm tủ ngoài cùng. Tìm nhiều ID thì mở nhóm chung của chúng và chọn tất cả.
- **Danh sách kết quả** trong cửa sổ Tìm, mỗi dòng có ID, tên tấm và nhóm. Bấm một dòng để chọn riêng tấm đó và phóng tới.

# HP LINK 3.35.0 — giao diện gọn, dùng mượt hơn

- **Thanh chọn trang**: 5 thẻ trên một hàng (Tự động · Thủ công · Mẫu liên kết · Quy luật · Cài đặt). Các trang ít dùng nằm trong **Khác ▾** (Khôi phục liên kết, Kiểm tra & khảo sát, Tích hợp OneClick, Mô phỏng khoảng cách). Thanh này luôn nằm ở đầu cửa sổ khi cuộn. Trước đây là 10 nút xếp 3 hàng.
- **Bỏ phần lặp lại** trên mọi trang: tiêu đề lớn, nút Xuất / Nhập cấu hình, khung thông báo vàng. Xuất / Nhập cấu hình chuyển vào Cài đặt → Sao lưu cấu hình.
- **Cài đặt** chia nhóm: Cam / chốt / mộng, Mặt cam, Bản lề, Dán cạnh & rãnh, Nhận diện & đầu ra. Mỗi mục có đơn vị (mm, lần) và ghi chú ngắn. Ô số báo đỏ khi gõ sai. Mục bật / tắt là công tắc thay cho gõ 1 / 0. Nút **Áp dụng vào model** luôn nằm ở đáy cửa sổ. Mỗi thay đổi được lưu ngay, góc phải thanh trên hiện "✓ Đã lưu".
- **Quy luật**: chọn bộ quy luật bằng một ô chọn, thêm nút **Nhân bản** bộ quy luật. Bảng quy luật hiện đủ tên mẫu (trước bị cắt còn 1 chữ).
- **Mẫu liên kết**: một trang có nút chuyển "Liên kết giữa 2 tấm / Dán cạnh, rãnh, layer…".
- **Liên kết tự động**: nút **▶ Thực hiện** lớn, bên cạnh là "Kiểm tra trước". Sửa bộ quy luật và quản lý liên kết thành liên kết chữ phía dưới. Ghi chú mặt cam cập nhật theo quy tắc mặt khuất.
- **Khôi phục liên kết**: lọc (Cần xử lý / Tạm ngưng / Tất cả), tìm theo mẫu hoặc tên tấm, hiện 40 dòng mỗi lần ("Xem thêm"). Nút xóa từng vị trí gom vào mục thu gọn. Với 950 liên kết, trang dựng 103 nút thay vì 3.807. Dòng báo "… liên kết cần khôi phục" bấm được để mở thẳng danh sách.
- **Cửa sổ không còn nhảy kích thước** (520 ↔ 1250 px) khi đổi trang: giữ cỡ và vị trí bạn đặt; mọi trang tự co giãn từ 440 px trở lên.

# HP LINK 3.34.0 — tủ dựng bằng HP Dựng Hình, bản lề hai cánh chung thanh chia, icon mới

- **Tủ dựng bằng HP Dựng Hình (TuCauThang)**: tấm không có dữ liệu OneClick, nên HP LINK đoán vai trò theo tên và đoán sai. Len chân bị coi là chia đứng và bắt Dogbone vào đáy, dù giới hạn 90 mm và quy luật Len chân đang là "Không". Thành trái / Tấm trước / Tấm sau của ngăn kéo không được nhận là ngăn kéo, nên đáy ngăn kéo không phay rãnh. Nay HP LINK đọc loại tấm do HP Dựng Hình ghi (`TuCauThang_Tam/loai`) như loại tấm OneClick: hồi, nóc, đáy, hậu, cánh, chia đứng, đợt, len chân, thanh chân, giằng trên, thanh chặn cánh và các tấm ngăn kéo. Group tủ (`TuCauThang_Tu`) là một tủ khi Cập nhật. Mã tấm (`uid`) dùng để giữ liên kết khi dựng lại. Bên bản lề HP Dựng Hình vẽ (`ban_le` trái / phải) được ưu tiên.
- **Mã vật liệu trên tem**: lấy mã vật liệu của HP Dựng Hình (`vat_lieu`). Màu dán cạnh dạng "#70FFFF" không còn bị lấy làm mã vật liệu khi mặt tấm mất dấu dán cạnh.
- **Hai cánh chung một thanh chia**: cả hai dùng bản lề **B** (giữa hồi). Trước đây khe giữa hai cánh lệch khỏi tâm thanh chia vài mm thì một cánh ra A, cánh kia ra B hoặc C. Cập nhật cũng giữ B. Hồi ngoài vẫn A.
- **Icon và thanh công cụ**: vẽ lại theo nhóm màu, có vạch ngăn giữa các nhóm.
  - Liên kết (xanh dương): tự động, thủ công, cập nhật.
  - Sửa liên kết (tím / đỏ): đảo mặt / đổi bên bản lề, di chuyển, xóa vị trí, xóa tất cả.
  - Đặt tên / tìm ID (xanh lá).
  - Tem (cam): gắn tem, xoay tem, ẩn / hiện, xóa tem.
  - Công cụ (xám): cài đặt, khảo sát, giảm dung lượng.

# HP LINK 3.33.0 — hộp góc sau có cam chốt, cánh lật bản lề cạnh trên, dán cạnh cả group (A_TUY_N__P_NG_.skp, BM 1)

- **Hộp góc sau (corner_back của OneClick)**: hai tấm hộp góc sau trên không có liên kết nào vì hai lý do:
  - HP LINK coi chúng là hậu (tên có chữ "back").
  - Chỗ chúng tiếp xúc hồi nằm trong phần hồi bị khuyết, mà khung hộp chữ nhật của hồi vẫn coi chỗ đó là có gỗ.
  
  Nay HP LINK làm như sau:
  - Tấm "corners" của OneClick (hoặc tấm tên corner) có vai trò riêng: **Hộp góc sau**.
  - Thêm quy luật mới **Hộp góc sau (corner_back) – hồi / nóc / đợt**. Mặc định dùng mẫu của Hồi – nóc (D12, cam chốt). Đặt "Không liên kết" để tắt.
  - Kết quả: hồi bắt cam lên tấm ngang của hộp và vào tấm đứng của hộp ngay tại chỗ khuyết; nóc bắt vào tấm đứng; tấm ngang bắt vào tấm đứng. Hậu mỏng vẫn chỉ phay rãnh.
- **Tấm có khuyết vuông** (hồi khuyết góc, khuyết thanh chặn): HP LINK đọc thêm các phần chữ nhật của mặt tấm. Khi khung hộp đặt chỗ nối vào chỗ khuyết, HP LINK tìm tiếp xúc trên phần chữ nhật thật. Tấm vuông thường không đổi gì.
- **Cánh lật bắt bản lề cạnh trên**: Cài đặt chung → "Cánh lật: bản lề cạnh trên khi cánh rộng gấp … lần cao". Mặc định 0 (tắt). Đặt ví dụ 1.5 thì cánh rộng gấp 1,5 lần chiều cao bắt bản lề vào tấm nằm ngang ở mép trên (nóc, đợt, giằng): chén cách hai đầu đúng L. Tấm phủ hết (A) được chọn trước. Cập nhật giữ bản lề ở cạnh trên. Không có tấm ngang ở mép trên thì vẫn bắt vào hồi như cũ. Bản lề cạnh trên làm bằng Liên kết thủ công (cánh – nóc) cũng được giữ khi Cập nhật.
- **Dán cạnh thủ công khi chọn cả group** (group CÁNH, cả tủ) hoặc nhiều tấm: trước đây báo "cần chọn tấm có mặt trực tiếp, không phải cả cụm tủ". Nay mọi tấm trong vùng chọn được dán cạnh. "Dán tất cả các cạnh" vẫn theo ô chọn.
- Cập nhật phân biệt đúng hai tấm trùng sheet_id (hai tấm corner_back của OneClick), không tạo lại liên kết của chúng mỗi lần.

# HP LINK 3.32.1 — phay hậu khi hồi khuyết góc sau (kiểm tra trên A_TUY_N__P_NG_.skp, tủ BM 1)

- **Tủ có hồi khuyết góc sau phía trên** (hộp corner_back của OneClick, BM 1): hậu dừng đúng ở mép khuyết. HP LINK nới rãnh thêm 3 mm mỗi đầu (như OneClick), rồi kiểm tra cả đoạn nới 3 mm có nằm trên mặt hồi hay không. Đoạn đó lọt vào chỗ khuyết nên báo "Rãnh hậu / rãnh giao tấm: không nằm trên mặt thật của tấm" và bỏ rãnh hậu ở cả hai hồi. Nay chỉ kiểm tra đoạn hậu thật sự nằm trong hồi. Phần nới được chạy vào chỗ khuyết, giống như khi chạy quá mép tấm. Áp dụng cả cho rãnh làm thủ công.

# HP LINK 3.32.0 — cam nằm mặt khuất, dán tay cạnh quy tắc bỏ qua (kiểm tra trên A_TUY_N__P_NG_.skp)

- **Cam ưu tiên mặt khuất** (Cài đặt chung → "Cam ưu tiên mặt khuất", mặc định 1). HP LINK xem từng mặt của tấm mang cam ở chỗ liên kết. Mặt nào có tấm / tủ khác áp vào (khe tới 25 mm) hoặc có tường cách tới 100 mm thì cam nằm ở mặt đó. Áp dụng cho:
  - hồi hai tủ đứng sát nhau;
  - hồi áp cột hẹp hay áp tường (tường có ổ điện nhô ra vẫn nhận đúng mặt tường);
  - tấm đáy tủ trên đặt lên nóc tủ dưới: cam quay xuống dù tấm cao hơn mốc đổi mặt.
  
  Hai mặt đều bị che thì mặt sát hơn nhận cam. Hậu dày, thanh giằng đứng (quay trước–sau) đặt cam ở mặt sau. Tấm đứng trơ hai mặt (hồi đầu dãy, chia đứng) và tấm ngang không bị che vẫn theo quy tắc cũ: mặt trong tủ, và cao đổi mặt cam. Đặt 0 để quay về cách cũ.
- **Không đặt cam vào khe hẹp của cùng tủ**: mặt khuất mà có tấm của chính tủ đó cách 0,3–20 mm (khe không lắp được phụ kiện) thì cam sang mặt kia, không bị bỏ liên kết. Khe với tủ khác không tính, vì mỗi tủ được lắp riêng: cam được siết trước khi ghép tủ.
- **Dán 1 cạnh mà bộ quy tắc để trống** (cạnh sát tấm khác, ví dụ đợt sát hồi). Trước đây báo "Đã dán lại cạnh 21 …" mà không dán gì. Nay cạnh đó được dán thật. Cạnh vẫn được giữ khi Cập nhật và khi chạy lại Liên kết tự động. Cạnh ngắn hơn chiều dài dán cạnh tối thiểu thì có thông báo riêng.
- Liên kết đã tạo trước bản này giữ mặt cam cũ: chạy lại Liên kết tự động cho tủ để cam chuyển sang mặt khuất. Lần chạy đầu ghi thêm cài đặt mới, nên lần Cập nhật kế tiếp cũng tính lại các tủ còn lại một lần (chậm hơn bình thường một lần). Cam đã đảo mặt bằng tay vẫn giữ nguyên.

# HP LINK 3.31.1 — kiểm tra tương thích SketchUp đời mới (2024–2026)

- Toàn bộ bộ kiểm thử (201 bài) chạy được trên Ruby 3.2 và Ruby 3.3, kể cả chế độ chuỗi bất biến (frozen string literal) mà các bản Ruby tới đang chuyển sang. Không dùng hàm Ruby nào đã bị gỡ (File.exists?, Fixnum, taint …), chỉ dùng API SketchUp ổn định (có từ 2017–2021) và JavaScript mà trình duyệt nhúng của SketchUp 2021 trở lên đều chạy được. Dọn 3 cảnh báo biến không dùng.

# HP LINK 3.31.0 — ID đặt tên nhóm lần lượt theo thứ tự

- **Đặt tên nhóm cấp ID lần lượt**: nhóm đặt tên đầu tiên nhận 1–10, nhóm tiếp theo 11–20 … theo đúng thứ tự bạn đặt tên. Trước đây nhóm mới bắt đầu từ ID nhỏ nhất OneClick đã ghi trong tên tấm ([82] …) hoặc sau số lớn nhất của mọi tấm trong file (kể cả số OneClick của tủ chưa đặt tên), nên số nhảy lung tung. Nay chỉ tính các ID do Đặt tên nhóm cấp. Đặt tên lại một nhóm thì giữ dải số cũ; gõ "ID bắt đầu" thì theo số gõ.

# HP LINK 3.30.0 — không mất liên kết các tủ trong group tổng

- **Mất liên kết tủ đã làm trước khi làm tủ khác trong cùng group tổng**: khi group tổng (phòng / cụm tủ) có bản copy, mỗi lần HP LINK phải tách riêng nó (tạo liên kết, đặt tên nhóm, gắn tem một tủ bên trong) thì các tủ trong đó nhận mã mới. Đường dẫn tấm của liên kết được cập nhật nhưng "tủ của liên kết" vẫn giữ mã cũ, nên lần Cập nhật sau HP LINK tìm thấy tủ mang mã cũ ở BẢN COPY của group tổng và kéo hết liên kết sang đó — tủ thật mất liên kết, Cập nhật không tạo lại. Nay mã tủ đi cùng đường dẫn tấm.
- File cũ đã bị lệch mã tủ: lần Cập nhật đầu tiên tự lấy lại mã tủ từ đường dẫn tấm (khi tấm vẫn ở đúng chỗ). Liên kết đã bị kéo sang bản copy trước đây thì cần chạy lại Liên kết tự động cho tủ đó.

# HP LINK 3.29.0 — ngăn kéo vẫn phay rãnh khi hậu tủ bắt cam

- **Ngăn kéo không phay rãnh** trong tủ dùng bộ quy luật hậu 17 (Hồi – hậu bằng cam): rãnh đáy ngăn kéo theo quy luật riêng "Rãnh đáy hộc kéo" (tab Các loại hộc kéo), bộ quy luật mới để trống nên ngăn kéo không có rãnh dù Rãnh hậu là PHAY HẬU. Nay khi Rãnh đáy hộc kéo trống, ngăn kéo dùng mẫu rãnh của Rãnh hậu. Rãnh hậu là mẫu cam chốt thì không dùng cho ngăn kéo.
- Tấm hậu nằm trong hộp ngăn kéo cũng được phay rãnh vào thành hộc.

# HP LINK 3.28.0 — làm việc cùng HP Dogbone (kiểm tra trên C_LI_N__THANH_LONG_.skp)

- **Mất dán cạnh sau khi tạo mộng bằng HP Dogbone**: HP Dogbone dựng lại toàn bộ mặt của tấm có mộng dương (tấm trước / tấm sau hộc kéo), nên dấu dán cạnh của HP LINK trên mặt cũ mất theo; dán lại thủ công thì báo "đã dán". Nay: dán lại một cạnh mà mặt đã mất dấu thì HP LINK dán lại cho tấm; và HP Dogbone 2.12.4 (kèm theo) báo HP LINK cập nhật ngay sau khi tạo / cập nhật / khôi phục mộng, nên dán cạnh tự trở lại trên mặt mới — cạnh trên vẫn được dán.
- **Thành trái / phải hộc kéo có mộng âm của HP Dogbone (Ngam_layer)**: không dán cạnh dưới. Các cạnh khác giữ nguyên.
- `HPLink3.after_external_edit(model, đối_tượng)`: cho plugin khác báo HP LINK khi đã sửa hình học tấm.

# HP LINK 3.27.0 — quy luật liên kết cho hậu dày (hậu 17)

- **Quy luật mới** trong Quy luật liên kết tự động (Tủ áo, Tủ nhựa, Giường, Vách): **Hồi trái / phải – hậu**, **Chia ngang / đợt – hậu**, **Chia đứng – hậu**, **Nóc / đáy – hậu**. Gán mẫu (D12, Dogbone, camdogbone …) thì hậu lọt giữa các tấm được bắt liên kết cạnh–mặt tự động; trước đây hậu luôn bị loại khỏi liên kết cạnh–mặt nên hậu 17 phải làm thủ công. Để "Không liên kết" thì như cũ: hậu chỉ theo Rãnh hậu.

# HP LINK 3.26.0 — nan / lam vẽ tay được đặt tên, gắn nhãn

- **Nan, lam, nẹp hẹp vẽ tay** (Lam 001 … rộng 25 mm trong C_V_NH_P_KH_CH__B_P_2.skp): HP LINK chỉ nhận tấm có hai cạnh từ 30 mm, nên các nan 25 mm bị loại — không đặt tên nhóm, không có ID, không gắn nhãn, không dán cạnh. Nay nhận chi tiết từ 10 mm. Cam chốt vẫn theo ngưỡng chiều dài / bề dày riêng trong Cài đặt chung.

# HP LINK 3.25.0 — Cập nhật theo vùng chọn, chạy quy tắc nhanh hơn, rãnh hậu làm cam chốt (kiểm tra trên C_V_NH_P_KH_CH__B_P_2.skp)

- **Đổi bên bản lề cánh [1724]**: bản ghi nhớ "bên trái" (từ lần đổi trước) trong khi bản lề thật ở hồi phải — bản cũ đã tự kéo bản lề về mà giữ ghi nhớ cũ — nên công cụ tưởng bản lề đang ở trái và báo "bên kia không có hồi". Nay công cụ lấy bên thật của bản lề theo hình học.
- **Cập nhật theo vùng chọn**: đang chọn đối tượng thì Cập nhật chỉ tính các liên kết của tấm trong vùng chọn (và quy tắc của tủ đó); không chọn gì thì cả model như cũ.
- **Chạy quy tắc / Cập nhật nhanh hơn trên dự án lớn**: mỗi lần tạo liên kết (kể cả cho 1 tủ) HP LINK ghi lại dấu nhận diện cho TẤT CẢ liên kết trong file (849 trong file này — quét lại mọi tủ, đọc mọi tấm). Nay chỉ cho liên kết mới / thay đổi / bị dời. Đầu Cập nhật không còn đọc hình học mọi tấm của mọi liên kết để kiểm tra tấm còn hay không.
- Dữ liệu liên kết của file này: 9,2 MB → ~2,6 MB sau lần Cập nhật đầu với bản 3.23 trở lên.
- **Rãnh hậu làm cam chốt**: trong Quy luật liên kết tự động → Rãnh hậu, chọn được mẫu cam / chốt / mộng ("Cam chốt: D12" …): hậu dày bắt cam vào hồi / nóc / đáy thay vì phay rãnh.

# HP LINK 3.24.0 — đổi bên bản lề sang tấm ngoài tủ / tấm cách xa

- **Đổi bên bản lề báo "bên kia không có hồi / chia đứng"** (cánh [1724]): công cụ chỉ tìm trong group tủ và chỉ nhận tấm đúng chuẩn (cách mép cánh ≤ 10 mm). Nay khi đổi bên bằng tay: tìm từ group của cánh ra tới cả model (tấm ốp / vách phòng ngoài tủ cũng được), nhận tấm đứng cạnh mép cánh hoặc lùi sau cánh tới 25 mm (bản lề C). Không có thì thông báo nói rõ tấm đứng gần nhất bên đó và khoảng cách ngang / sâu tới mép cánh.
- Bên đã đổi được giữ khi Cập nhật, sửa tủ, chạy lại Liên kết tự động; bản lề chuyển sang tấm ngoài tủ thành bản lề làm tay (quy tắc tự động không thay).

# HP LINK 3.23.0 — đổi bên bản lề được giữ, Cập nhật nhẹ hơn

- **Đổi bên bản lề không bị trả về**: đổi bản lề sang thanh chia mà cánh chỉ đứng sát (C) thì lần Cập nhật sau HP LINK lại chọn bên có phủ thật, bản lề nhảy về chỗ cũ — "đổi không được". Nay bên đã chọn được ưu tiên trên hết: Cập nhật, sửa tủ, chạy lại Liên kết tự động đều giữ. Bấm vào cánh bằng công cụ Đảo mặt cũng đổi được bản lề (trước đây chỉ khi trỏ đúng nét chén).
- **Cập nhật nhanh hơn, file nhẹ hơn**: dữ liệu liên kết lưu trong model trước đây ~12 KB mỗi liên kết (lưu cả toạ độ mọi nét của lỗ/chén để so sánh, chép mẫu liên kết hai lần, kèm nhãn hiển thị) — vài MB với dự án lớn, đọc lại mỗi lần Cập nhật và ghi lại mỗi khi có thay đổi. Nay chỉ lưu mã băm và phần mẫu cần cho tạo hình: nhỏ hơn ~4 lần. File cũ được rút gọn một lần ở lần Cập nhật đầu tiên, không vẽ lại liên kết nào.
- Dấu vân tay tủ bỏ qua các nhóm HP LINK tạo ra (chỉ ghi có/mất), Đặt tên nhóm không chạy lại khi không tủ nào thay đổi và chỉ duyệt model một lần thay vì một lần mỗi tủ.

# HP LINK 3.22.0 — bản lề đúng khoảng cách L

- **Bản lề cách đầu cánh đúng L** (mẫu BẢN LỀ: L = 80): trước đây chén dưới (có khi cả chén trên) nằm ở 140 vì chức năng tránh đợt coi tấm đáy / tấm nóc / thanh chia ngay ở đầu cánh là đợt cần tránh và dời chén 60 mm (BM TỦ 2, TỦ 1, cánh ngắn 433 mm bị cả hai đầu). Nay tấm ở đầu cánh không dời bản lề: hai chén đầu cách hai đầu cánh đúng L, các chén giữa chia đều. Đợt thật nằm trong cánh vẫn dời chén gần nó như cũ.
- **Cánh cầu thang (mép xiên)**: L đo từ góc cánh trên mép bản lề (như thợ đo), không còn đo tại đường tâm chén lùi vào 22 mm.
- Đã đo lại các mẫu khác trên tủ thử: D12 (L1 50 từ đầu, L 34,5), camdogbone (50 hai đầu, mộng giữa), Dogbone 60 (L 40 tới mép rãnh), bản lề M 21,5 — đều đúng cài đặt.

# HP LINK 3.21.0 — tấm tam giác, liên kết đã xóa không quay lại (kiểm tra trên A_MINH_P_KH_CH__B_P.skp)

- **Tấm tam giác** (cánh cuối dưới mặt xiên tủ cầu thang: [1949] CTN, [54] CTT): tấm tam giác chỉ có 5 mặt, trước đây HP LINK đòi ít nhất 6 nên không coi là tấm — không liên kết, không dán cạnh, không bản lề, không gắn nhãn được. Nay nhận tấm từ 5 mặt.
- **Tem trên tấm không vuông** (tam giác, hình thang, vát góc): đặt ở giữa mặt thật của tấm và thu nhỏ cho nằm gọn trong tấm (trước đây đặt giữa khung bao, trên tam giác thì rơi ra ngoài cạnh huyền).
- **Liên kết đã xóa tự khôi phục khi Cập nhật**: HP LINK nhớ liên kết bị xóa theo mã tấm OneClick (sheet_id), nhưng khi trong tủ có tấm trùng sheet_id (tấm copy, khung OneClick copy — CTN có nóc / hồi / đáy trùng mã) thì Cập nhật gọi tấm theo mã SketchUp nên không nhận ra và tạo lại. Nay ghi nhớ theo cả hai mã.

# HP LINK 3.20.0 — cam không lộ mặt ngoài, bản lề không mất khi sửa tủ (kiểm tra trên TES_LK.skp)

- **Cam / chân cam / mộng quay ra ngoài** (BẾP DƯỚI: thanh chia đứng vẽ chồng qua giằng trên sau, OneClick khoét ôm giằng): trước đây tiếp xúc tính theo khung bao nên đầu thanh chia nằm ở mặt ngoài giằng, lỗ chân cam / mộng khoan ra mặt sau tủ. Nay khi tấm cạnh kết thúc bên trong bề dày tấm nhận và tấm nhận chạy xuyên qua, liên kết đặt trên mặt tấm nhận quay về phía thân tấm cạnh (mặt trong).
- **Mất bản lề khi sửa tủ**: từ 3.16 bản lề đo chiều dài thật cạnh hồi / cánh trên mặt lớn của tấm, nhưng chỉ lấy một mảnh mặt. Hồi BẾP DƯỚI có rãnh thanh chặn cánh cắt gần đứt góc trước-trên nên mặt lớn bị SketchUp chia 2 mảnh; lấy nhầm mảnh nhỏ thì cạnh chỉ 40 mm → bỏ bản lề khi Cập nhật / tính lại. Nay đo trên mọi mảnh của mặt.

# HP LINK 3.19.0 — cánh phủ hồi lùi sau trụ (kiểm tra trên C_V_NH_P_NG_.skp, bản 2)

- **Cánh phủ hồi nhưng hồi lùi sau cánh** (tủ trên CT TỦ: hồi uốn cong ôm ra trước, sau có tấm đứng 60 mm, hồi thật [6237] lùi 22 mm sau lưng cánh [6418]): trước đây khe cánh – hồi quá 10 mm thì không nhận hồi đó, nên bản lề treo vào tấm đứng bên cạnh thành loại C, trong khi cánh bên kia là A. Nay cánh phủ lên hồi / chia đứng (từ 1/5 bề dày trở lên) được nhận khi hồi lùi tới 25 mm → BẢN LỀ A trên [6237]. Cánh chỉ đứng sát cạnh vẫn giữ giới hạn 10 mm.
- **Cánh ngăn kéo của OneClick (DRAWER_DOOR)** là chi tiết ngăn kéo: không bao giờ đánh bản lề.

# HP LINK 3.18.0 — loại bản lề chọn tay được giữ

- **Bản lề làm thủ công giữ đúng loại bạn chọn**: trước đây mọi bản lề (kể cả làm tay) tự đổi A/B/C theo hình học khi Cập nhật, nên chọn BẢN LỀ A trên cánh HP LINK đo ra C thì lại về C — "đánh lại thủ công cũng không được". Nay chọn tay một loại khác loại đo được thì loại đó được khóa: Cập nhật, sửa tủ, chạy lại Liên kết tự động đều giữ nguyên (mục bỏ qua ghi "Bản lề chọn tay (khóa loại A/B/C)"). Chọn tay đúng loại đo được thì vẫn tự đổi theo tủ như cũ.
- Dấu chữ (A/B/C) và layer HP_BANLE_… của chén theo mẫu đã chọn.

# HP LINK 3.17.0 — cánh phủ ngoài không che dán cạnh

- **Mọi chi tiết sau cánh phủ ngoài đều được dán cạnh**: cánh đóng áp sát không còn được tính là vật che cạnh của bất kỳ tấm nào — hồi, nóc, đáy, đợt, thanh chia, ngăn kéo… (3.16 mới áp dụng cho hồi). Cạnh vẫn không dán khi bị tấm cố định khác che (hồi kẹp đầu nóc, hậu, tấm áp sát). Khác OneClick (OneClick để trống cạnh sau cánh), theo yêu cầu xưởng.

# HP LINK 3.16.0 — mặt ngăn kéo, cánh tủ cầu thang chéo, dán cạnh hồi sau cánh

- **Mặt ngăn kéo không còn bản lề**: cánh có hộc kéo ngay phía sau (thành / đáy / tấm trước hộc kéo trong vòng 100 mm sau cánh, nằm trong khung cánh và chiếm phần giữa cánh) là mặt ngăn kéo — không tạo bản lề (trước đây nhận bản lề như cánh thường, vd. cánh [148], [149] tủ OB). Cánh cao có ngăn kéo âm bên trong (ngăn kéo chỉ ở phần dưới) vẫn có bản lề.
- **Cánh tủ cầu thang chéo (cánh hình thang) nhận bản lề cạnh ngắn**: trước đây vị trí chén tính theo khung bao của cánh, nên ở cạnh ngắn dưới mặt xiên chén trên nằm ngoài cánh và cả liên kết bị bỏ. Nay đo chiều dài thật của cạnh cánh tại đường tâm chén (và phần thật của hồi / chia đứng nếu hồi cũng xiên), đặt chén trong đoạn đó; cạnh quá ngắn cho hai chén thì đặt 1 chén ở giữa; cạnh dưới 60 mm thì chọn bên khác.
- **Hồi bị cánh phủ sát vẫn dán cạnh**: cạnh trước của hồi có cánh đóng áp sát trước đây bị coi là bị che nên không dán; nay vẫn dán (khác OneClick, theo yêu cầu xưởng). (3.17: áp dụng cho mọi tấm.)

# HP LINK 3.15.0 — liên kết tự động cho tấm không vẽ bằng OneClick, chọn tấm thủ công dễ hơn

- **Tấm không vẽ bằng OneClick** (group / component tự vẽ, tên bất kỳ hoặc "Group#12"): trước đây vai trò đoán theo tên hoặc hình dạng chỉ có Hồi / Chia đứng cho mọi tấm đứng, nên hai tấm đứng ghép nhau (khung giường, thành hộp, vai, đón dát, chia đứng chạm hồi) không có quy tắc và không ra cam chốt — trong C_V_NH_P_NG_.skp phần giường chỉ có dán cạnh, 35 cặp bị bỏ qua. Nay các cặp đó dùng quy tắc "Tấm chưa xác định tiếp xúc" của bộ quy tắc (mặc định D12), như OneClick làm với chi tiết nó không phân loại được. Tấm OneClick giữ nguyên quy tắc cũ. Giường trong file: 27 liên kết D12 và rãnh đáy hộc.
- **Tấm ngăn kéo nhận theo tên** ("Hộc - Thành trái", "Hộc - Đáy", "Ngăn kéo…", "Drawer…"): không bị bắt cố định vào hồi / vai; đáy hộc nhận rãnh đáy hộc kéo.
- **Liên kết thủ công: chọn tấm dễ hơn**. Bỏ X-ray tự bật; tấm sáng lên là tấm có mặt nằm ngay dưới con trỏ (trước đây là tấm có tâm gần mắt nhất, khi X-ray mọi tấm trong suốt nên hay sáng nhầm tấm phía sau). ↑/↓ vẫn chọn tấm bị che phía sau và giữ lựa chọn khi rê chuột trên cùng chỗ; **Tab** bật / tắt X-ray khi cần.

# HP LINK 3.14.0 — bản lề cánh sát thanh chia, mẫu tổ hợp trên tấm ngắn (kiểm tra trên C_V_NH_P_NG_.skp)

- **Bản lề cánh đứng sát thanh chia**: cánh chỉ đè lên thanh chia một chút (0,75 mm ở cánh [150] tủ OB, 1,75 mm ở cánh [2264] CT GS — phần dư của khe giữa hai cánh) trước đây không được nhận là vị trí bản lề nên không có bản lề. Nay cánh đứng sát hoặc đè dưới 1/5 bề dày thanh chia nhận bản lề **C** trên thanh chia, đúng như OneClick đã làm trên hai cánh này (trước đây HP LINK xếp trường hợp này vào loại B). Đè từ 1/5 bề dày trở lên vẫn là B, phủ gần hết là A.
- **Cánh đã có bản lề của OneClick / plugin khác** thì Liên kết tự động giữ nguyên, không khoan chồng thêm bộ chén thứ hai (trong mục "bỏ qua" có ghi lý do). Muốn HP LINK tạo lại: xóa bản lề cũ trước.
- **Mẫu tổ hợp (camdogbone) trên tấm ngắn**: trước đây đoạn tiếp xúc ≤ 2 × "Cách hai đầu" (≤ 100 mm với camdogbone) báo lỗi "Đoạn tiếp xúc không đủ cho hai liên kết đầu" và không tạo gì, nên liên kết thủ công trên thanh chặn, nẹp, tấm hẹp không hoạt động; đoạn 100–170 mm thì mộng giữa đè lên cam. Nay tạo phần vừa: tấm hẹp có 1 cam ở giữa; đủ chỗ hai đầu nhưng không đủ cho mộng thì chỉ có 2 cam; đủ chỗ thì đủ 2 cam + mộng giữa.

# HP LINK 3.13.0 — tủ copy / đối xứng có ID riêng

- **Đặt tên nhóm cho tủ copy hoặc đối xứng (mirror) ra số ID mới**: trước đây tủ copy dùng chung tấm với tủ gốc nên khi đặt tên vẫn lấy lại ID của tủ gốc. Nay ID được tính theo từng vị trí tấm trong model: tủ copy / đối xứng được đánh số tiếp theo (vd. tủ gốc 1–7 thì tủ copy 8–14), tủ gốc giữ nguyên ID. Tủ copy được tách riêng phần vỏ tủ trước khi đổi tên nên không làm đổi tên tấm của tủ gốc.
- Khi Cập nhật: nếu hai chỗ trùng ID thì chi tiết có trước (tủ gốc) giữ số, chi tiết copy được đánh số mới — dù tủ copy nằm trước tủ gốc trong model. Tem nhãn cập nhật theo ID mới.

# HP LINK 3.12.0 — nhanh hơn, mũi tên vân theo cạnh dài

- **Mũi tên vân theo cạnh dài**: trong TES_LK, 6 tấm (4 Hồi phải, 2 Cánh) có góc xoay riêng 90° — đã xoay để chữa mũi tên sai của 3.10; 3.11 tính đúng nên cộng thêm thành sai. Lần Cập nhật đầu tiên của 3.12 đặt lại mọi góc xoay cũ về 0 (một lần). Xoay tem: gõ 0 để trở về tự động.
- **Cập nhật nhanh hơn nhiều với model lớn**: mỗi tấm chỉ đọc một lần trong một lệnh; tủ không thay đổi kể từ lần Cập nhật trước thì không tính lại liên kết, không kiểm tra lại tem (dấu vân tay mỗi tủ: vị trí, kích thước, tên, vật liệu các tấm). 12 tủ: Cập nhật khi không đổi 7,8 s → 1,4 s; sửa 1 tủ thì chỉ tủ đó được tính lại.
- Mọi thay đổi trong tủ vẫn được phát hiện: dời / kéo dài tấm, đổi vật liệu mặt, dựng lại tủ, đổi tên.

# HP LINK 3.11.0 (kiểm tra trên file TES_LK.skp)

- **Tem nằm trong chính tấm** khi tấm chỉ dùng ở một chỗ: explode tủ thì tem đi theo từng tấm, không gom thành một group. Tấm dùng chung giữa các tủ copy vẫn để tem trong nhóm tem của tủ (không tách riêng tấm, file không phình).
- **Mũi tên vân đúng khi tấm đổi kích thước**: mã tem có kích thước và cạnh dài của tấm — tấm kéo cao / đổi chiều thì tem được vẽ lại (trước đây chỉ dời tem, mũi tên giữ hướng cũ: 4 tem sai trong TES_LK).
- **Tem bị explode thành cạnh rời được vẽ lại** bằng component (44 tem trong TES_LK, ~7 MB). Nét chữ nằm trên tag HP_NHAN và có đánh dấu, nên phần cạnh rời của tem bị explode vẫn ẩn / xóa được.
- **Gộp chữ bị nhân bản** khi copy tủ giữa các file ("HP_LINK3_CHU_U+0068#145"): tự gộp khi Cập nhật, Giảm dung lượng xóa bản thừa (~8 MB trong TES_LK).
- **Xóa tem** xóa mọi tem dưới vùng chọn: trong tấm, trong nhóm tem, tem của tấm đã explode, cạnh rời của tem; không chọn gì: cả file. Tem mồ côi (tấm đã mất) tự dọn khi Cập nhật.
- **Xóa liên kết dán cạnh xóa hết màu dán cạnh**, kể cả khi tấm đã bị dời / copy / explode; lần Cập nhật đầu tiên dọn các mặt còn sót của file cũ (4 mặt trong TES_LK). Giảm dung lượng cũng dọn và báo ảnh vật liệu quá lớn.
- Tủ copy: xoay tem / đặt tên trên tủ copy không ảnh hưởng tủ gốc, kể cả cánh trong khung con dùng chung.

# HP LINK 3.10.0 — tem nhẹ, đúng chiều vân

- **File không còn nặng lên khi gắn tem**: tem của mỗi tủ nằm trong một nhóm "HP LINK 3 — Tem" bên trong tủ, không còn nằm trong từng tấm. Gắn tem không bao giờ tách riêng (Make Unique) tấm nữa — tấm dùng chung giữa các tủ copy vẫn dùng chung, hình học không bị nhân lên. Tủ copy chỉ được tách riêng phần vỏ tủ (danh sách tấm), rất nhẹ.
- **Tem nhẹ hơn ~3 lần**: mỗi từ ("Nhóm:", "TỦ", "Thanh", "AC050T" …) là một component dùng chung cho cả file; mỗi tem chỉ còn khoảng 12 bản sao thay vì ~35. Nét chữ rút gọn 35 % điểm.
- **Chiều vân / hướng tem đúng với tấm lật (mirror), xoay, co giãn**: tem tính theo vị trí thật của từng tấm, kích thước thật (mm). Mũi tên vân theo cạnh dài thật của tấm.
- **Copy tủ để gán tem riêng**: tủ gốc giữ nguyên tem, tủ copy có tem riêng, không còn sót tem chép từ tủ gốc. Đặt tên nhóm / xoay tem trên tủ copy không làm đổi cánh, hậu của tủ gốc (khung con dùng chung được tách riêng phần danh sách tấm).
- **Góc xoay tem nhớ theo từng tấm** (tủ copy xoay riêng), vẫn giữ khi OneClick dựng lại tấm.
- **Nút mới**: "Ẩn / hiện tem" (bật tắt tag HP_NHAN) và "Xóa tem" (tủ / tấm đang chọn, không chọn gì thì cả file).
- Tìm theo ID giữ tem của chính các chi tiết tìm được.
- Tên mặc định của SketchUp (Group2000#9 …) không còn hiện ở dòng "Nhóm".
- Tem cũ (trong tấm, của 3.9 trở về trước) tự chuyển ra nhóm tem ở lần Cập nhật đầu tiên.

# HP LINK 3.9.0 (kiểm tra trên file TES.skp)

- **ID theo loại chi tiết**: hồi trái, hồi phải, nóc, đáy, chia ngang (dưới → trên), chia đứng (trái → phải), hậu, len chân, cánh (trái → phải), hộc kéo, còn lại — theo thẻ OneClick (sheet_type), không có thì theo tên. Trước đây đánh theo vị trí nên cánh chen vào giữa các tấm thân.
- **Tem của bản cũ được vẽ lại**: tem có phiên bản bố cục; tem do 3.7 vẽ (cả tem xoay, chữ lộn ngược trên cánh) được vẽ lại ở lần Cập nhật đầu tiên — chữ nằm ngang, đứng thẳng.
- **Vật liệu kế thừa** (thanh chia, cánh không gán vật liệu riêng, lấy AC050T của group tủ) hiện đúng trên tem (từ 3.8).
- Lý do "tạm ngưng" của liên kết không còn bị mất sau Cập nhật.
- Kiểm thử thêm: dựng lại tủ "TỦ 1" từ chính file TES.skp (kích thước, vị trí, vật liệu, thuộc tính đọc từ file) — Cập nhật cho ID đúng thứ tự, vật liệu AC050T ở cả 10 tấm, tem cánh đứng thẳng ở mặt trước; chạy bộ quy tắc: 23 liên kết, không lỗi.

# HP LINK 3.8.0

- **Vật liệu trên tem**: lấy như SketchUp hiển thị tấm — vật liệu của tấm, nếu không có thì vật liệu nhiều nhất trên các mặt (cả mặt trước lẫn mặt sau của mặt, bỏ mặt dán cạnh), nếu không có thì vật liệu kế thừa từ group / tủ bên ngoài, cuối cùng là thuộc tính vật liệu của OneClick. Bấm Cập nhật liên kết là tem viết lại.
- **Xoay tem**: chữ trên tem luôn nằm ngang, đứng thẳng, dễ đọc; chỉ mũi tên hướng vân xoay theo góc gõ vào (mặc định 90°). Mũi tên nằm ngang thì ở dưới chữ, các góc khác thì đứng cạnh chữ, không đè lên chữ.

# HP LINK 3.7.0

- **ID luôn theo thứ tự**: Đặt tên nhóm và mỗi lần Cập nhật đánh số lại cả nhóm theo thứ tự trái → phải, dưới → trên, trước → sau, liền nhau, từ ID đầu của nhóm (ID gõ vào, hoặc ID đầu đã có). Thêm / bớt chi tiết thì các ID phía sau dời theo, không còn số lẻ loi ở cuối. ID đang dùng ở nhóm khác được bỏ qua để không trùng.
- **Tem cập nhật vật liệu**: Cập nhật liên kết luôn kiểm tra tem (cả khi file chưa có liên kết nào): đổi vật liệu, tên nhóm, ID là tem viết lại.
- **Xoay tem theo góc**: nút Xoay tem — gõ góc (mặc định 90°, vd 45, -90, 180) rồi Enter, bấm vào tấm hoặc tem: tem và mũi tên hướng vân xoay theo góc đó, cỡ chữ tự co để vẫn nằm gọn trong tấm. Góc nhớ theo mã tấm OneClick.
- **Tem dễ quan sát**: tấm đứng (hồi, vách, cánh, hậu) đặt tem ở mặt quay ra ngoài tủ, chữ nằm ngang và đứng thẳng; tấm nằm đặt ở mặt trên, đọc từ phía trước. Mũi tên vân vẫn theo chiều dài tấm.

# HP LINK 3.6.0

## Đặt tên nhóm

- Nút mới **Đặt tên nhóm** (thanh công cụ, menu, chuột phải): chọn khối tủ (một hoặc nhiều), nhập tên nhóm → mọi chi tiết bên trong có **tên nhóm**, **tên chi tiết** và **ID đánh số tự động theo thứ tự** (trái → phải, dưới → trên, trước → sau), ghi vào tên chi tiết như OneClick: "[82]   Tấm nóc". Khối tủ cũng được đặt đúng tên nhóm.
- ID **không trùng** trong cả file: tủ thứ hai đánh tiếp sau tủ thứ nhất; tủ chép (copy) đặt tên nhóm thì nhận ID mới.
- Đặt lại tên nhóm giữ nguyên ID; chọn "Đánh lại ID đã có = Có" (có thể nhập ID bắt đầu) để đánh số lại từ đầu.
- **Tự động**: OneClick dựng lại tủ → bấm Cập nhật liên kết: chi tiết cũ nhận lại đúng ID cũ (nhớ theo mã tấm OneClick), chi tiết thêm mới nhận số tiếp theo, tem cập nhật theo.
- Tem dùng tên nhóm này (dòng "Nhóm"); Tìm theo ID tìm được ngay.

# HP LINK 3.5.0

## Tìm theo ID

- Nút mới **Tìm theo ID** (thanh công cụ, menu Extensions, chuột phải): gõ ID chi tiết — số trong ngoặc vuông ở tên chi tiết, vd "[82]   Tấm nóc" → gõ 82 — hoặc tên, nhiều giá trị cách nhau bằng dấu phẩy, bấm **Thực hiện** (hoặc Enter): chỉ các chi tiết đó còn hiện, mọi thứ khác ẩn, khung nhìn phóng tới chúng. Tìm được cả chi tiết nằm trong group lồng nhiều cấp.
- **Tìm theo tên**: không phân biệt hoa thường và dấu ("tam noc" tìm được "Tấm nóc"). Có thể bật cả hai cách tìm.
- **Hiện lại tất cả**: hiện lại đúng những gì lệnh tìm đã ẩn; đối tượng bạn tự ẩn từ trước vẫn ẩn. Đóng cửa sổ cũng tự hiện lại, trừ khi tích **Giữ trạng thái ẩn**.
- Kết quả ghi số chi tiết tìm được và các ID không thấy. Mỗi lần tìm hoàn tác được bằng Ctrl+Z.

# HP LINK 3.4.0

## Xóa, đảo mặt cam, di chuyển cả liên kết của plugin khác

- Ba công cụ **Xóa vị trí liên kết**, **Đảo mặt cam** và **Di chuyển liên kết** nay dùng được cho liên kết do plugin khác tạo (OneClick …): mọi group / component nằm trong tấm mà không phải của HP LINK, không phải tem, không phải tấm.
- Các phần của một vị trí được nhận theo mã minifixID của OneClick (cam trên mặt tấm A, lỗ bulông trên tấm B, lỗ cạnh ở cạnh tấm A) và luôn được xử lý cùng nhau. Giữ Ctrl: cả liên kết (mọi vị trí cùng loại giữa hai tấm đó).
- **Đảo mặt cam**: cam đổi sang mặt kia, lỗ bulông ở tấm kia và lỗ cạnh dời theo (đối xứng qua mặt giữa tấm có cam). Trỏ vào mặt tấm có cam: cam của HP LINK và của plugin khác trên mặt đó cùng chuyển sang mặt đối diện. Bản lề, rãnh, mộng của plugin khác không đảo.
- **Di chuyển**: dời dọc đường liên kết giữa hai tấm; vị trí chỉ nằm trên một tấm thì dời theo chiều dài hoặc chiều rộng tấm, tùy hướng bấm.
- **Xóa tất cả liên kết trong đối tượng**: nếu trong đối tượng có liên kết của plugin khác, hộp thoại hỏi xóa cả chúng (Có) hay chỉ của HP LINK (Không).
- Tủ chép (copy) dùng chung định nghĩa tấm: chỉ tủ đang sửa thay đổi, tủ chép giữ nguyên.
- Liên kết thủ công của HP LINK cũng né lỗ khoan của plugin khác trên hai tấm.
- Mọi thao tác hoàn tác được bằng Ctrl+Z.

# HP LINK 3.3.0

## Liên kết thủ công

- **Giao diện gọn, một màn hình**: hàng thẻ loại liên kết (chỉ loại có mẫu, kèm số mẫu), mẫu xếp lưới, hàng **Gần đây** (6 mẫu dùng gần nhất, bấm là chạy ngay), chỉ hiện tùy chọn của loại đang chọn (cam: mặt cam + dãy / số vị trí / khoảng cách mép trên một dòng; dán cạnh: dán tất cả các cạnh; rãnh, bản lề: không cần tùy chọn). Đổi tùy chọn khi công cụ đang chạy có tác dụng ngay, không phải chọn lại mẫu.
- **Né điểm khoan trùng**: liên kết tạo tay tự dời các vị trí trùng với lỗ đã có trên hai tấm — trùng chỗ trên cùng mặt, hoặc ở mặt bên kia gần hơn "Lệch liên kết hai mặt" (mặc định 10 mm) — dời 10, 20 … 60 mm dọc đường liên kết. Không né được thì báo trong Kết quả.
- **Rãnh thủ công** chạy với mọi mẫu rãnh (PHAY HẬU, PHAY LED, ÂM 1/3/6/10/13/16.8, ÂM 3MM T1, CẮT ĐỨT): tấm chỉ chạm mặt tấm nhận (không cắm vào) vẫn tạo rãnh sâu theo mẫu; tấm cắm sâu hơn độ sâu mẫu thì rãnh lấy theo độ cắm thật; CẮT ĐỨT (17.7 trên tấm 17.5) được phép; bấm hai tấm theo thứ tự nào cũng được.

## Tem

- Bỏ dòng ID (chi tiết đã có ID): tem còn Nhóm, Chi tiết, Vật liệu và mũi tên hướng vân.

# HP LINK 3.2.0

## Tem tấm gọn, có mũi tên hướng vân

- Tem trên mặt tấm chỉ còn 4 dòng: **ID** (mã tấm OneClick), **Nhóm** (tên tủ / nhóm chứa tấm), **Chi tiết** (tên tấm), **VL** (vật liệu), và một **mũi tên hai đầu chỉ hướng vân**.
- Hướng vân mặc định theo chiều dài tấm (mũi tên nằm dưới chữ). Nút **Đổi hướng vân** (thanh công cụ, menu, chuột phải): bấm vào tấm hoặc vào tem của tấm để xoay vân 90° (mũi tên đứng cạnh chữ); bấm lần nữa để quay lại. Hướng vân được nhớ theo mã tấm OneClick nên giữ nguyên khi dựng lại tủ.
- Vẫn nhẹ: chữ và mũi tên là component dùng chung cho cả file (mũi tên chỉ có 1 component), tem chỉ là các bản sao.

# HP LINK 3.1.0

## Mặt cam tính từ gốc tọa độ SketchUp

- Quy ước "tấm ngang thấp hơn 1700 mm: cam quay xuống, cao hơn: cam quay lên" nay **mặc định đo từ gốc tọa độ SketchUp (Z = 0, coi là mặt sàn)**, không đo từ chân tủ. Tủ treo đặt cao 1500 mm: đợt cao 1860 mm so với sàn → cam quay lên; tủ đứng dưới đất không đổi.
- Cài đặt chung → "Mốc đo cao đổi mặt cam": 1 = gốc tọa độ (mặc định), 0 = chân tủ (như trước). Áp dụng cho bộ quy tắc, cam thủ công "tự động" và khi Cập nhật.
- Cần dựng tủ đúng cao độ thật trong SketchUp (chân tủ bếp dưới ở Z = 0, tủ treo ở cao độ treo).

## Nhãn viết trực tiếp trên mặt tấm

- Nhãn nằm **trên mặt tấm** như OneClick (tấm nằm: mặt trên; tấm đứng: mặt nhìn vào trong tủ), chữ chạy theo chiều dài tấm, cỡ chữ tự co theo tấm (tối đa 40 mm), đủ thông tin: tên tấm, tủ, mã, kích thước, vật liệu, dán cạnh, gia công.
- **Nhẹ**: mỗi ký tự là một component dùng chung cho cả file (nét viền chữ, không có mặt), nên chữ "A" chỉ được vẽ một lần dù xuất hiện ở nghìn tấm; mỗi nhãn chỉ là các bản sao trỏ tới component đó. Nhãn nằm đúng mặt phẳng mặt tấm, không làm thay đổi kích thước tấm.
- Font: Liberation Sans (giấy phép SIL Open Font License), có đủ dấu tiếng Việt.
- Nhãn chữ màn hình của bản 2.1 / 3.0 được thay bằng nhãn mới ở lần Gắn nhãn hoặc Cập nhật kế tiếp.

# HP LINK 3.0.0 — bộ dữ liệu mới

HP LINK 3 là một plugin **tách biệt hoàn toàn** với HP LINK 1.x / 2.x, để không thể trùng hay xung đột dữ liệu:

| | HP LINK cũ | HP LINK 3 |
|---|---|---|
| File nạp / thư mục | hp_link.rb / hp_link | hp_link3.rb / hp_link3 |
| Module Ruby | HPLink | HPLink3 |
| Dữ liệu trong model | HP_LINK_RC1 | HP_LINK3 |
| File cấu hình | %APPDATA%\HP_LINK | %APPDATA%\HP_LINK3 |
| Cài đặt SketchUp, cửa sổ, thanh công cụ, menu | HP_LINK / "HP LINK" | HP_LINK3 / "HP LINK 3" |

- **File cũ**: lần đầu dùng một lệnh HP LINK 3 trên file làm bằng bản cũ, dữ liệu được **chuyển** sang kho HP_LINK3 và kho cũ bị xóa (dữ liệu chỉ còn một bản), các quan hệ trùng (cùng mã hoặc cùng cặp tấm / loại liên kết) bị bỏ. Có thể Ctrl+Z.
- **Cấu hình** (mẫu liên kết, bộ quy tắc): lần đầu chạy, HP LINK 3 chép một bản từ cấu hình cũ, sau đó hai file độc lập. Không đọc registry nữa (nguyên nhân lỗi nạp chậm trên Windows).
- **Bản cũ còn cài**: HP LINK 3 báo ngay khi SketchUp mở và cho tắt bản cũ (ngừng theo dõi model). Nên gỡ hẳn bản cũ trong Extension Manager.
- **Đỡ khựng máy**: khi tắt tự cập nhật (mặc định), mỗi thao tác sửa model không còn làm gì ngoài một dòng nhắc "bấm Cập nhật" (trước đây mỗi sự kiện — OneClick dựng tủ sinh hàng nghìn — đều được ghi nhận và đổi thanh trạng thái).

# HP LINK 2.1.0

## Dán cạnh theo mặt cạnh thật của tấm

- Dán cạnh nay lấy **từng mặt cạnh thật** của tấm thay vì 4 cạnh của khung bao chữ nhật. Tấm có **góc bo**, **đầu tròn**, **cạnh cong**, **cạnh vát**, hốc khuyết — kể cả nằm trong group lồng nhiều cấp — đều dán được; không còn lỗi "Dán cạnh 21: không nằm trên mặt thật của tấm".
- "Dán tất cả các cạnh": dán mọi mặt cạnh, gồm cả phần cong / vát và mặt trong hốc khuyết.
- Dán tự động / bấm giữa mặt lớn: cạnh thẳng theo luật OneClick như cũ (cạnh bị tấm khác che ≥ 1/2 thì không dán), cạnh cong và cạnh vát luôn dán, mặt trong hốc khuyết (chỗ thanh giằng chui vào) không dán.
- Dán 1 cạnh: trỏ vào một đoạn cong thì cả đoạn cong đó được chọn (sáng xanh) và dán.

## Mặt cam

- Công cụ **Đảo mặt cam**: trỏ vào **mặt tấm đang có cam** → các cam trên mặt đó chuyển sang mặt đối diện. Trỏ vào một cam: đảo riêng cam đó (giữ Ctrl: cả liên kết), như cũ.
- **Cam thủ công**: chọn "Mặt cam: theo mặt bấm" (mặc định) → cam nằm ở mặt của tấm có cam mà bạn nhìn thấy khi bấm vào tấm đó (cả khi đang X-ray). Vẫn chọn được tự động theo chiều cao / mặt 1 / đảo mặt.

## Gắn nhãn tấm (mới)

- Nút **Gắn nhãn tấm** (thanh công cụ, menu Extensions và chuột phải): chọn tủ hoặc tấm → mỗi tấm có một nhãn gồm: tên tấm, tủ, mã tấm OneClick, kích thước (dài x rộng x dày), vật liệu, dán cạnh (2 cạnh dài / 2 cạnh ngắn / cạnh cong-vát), gia công (cam, lỗ chốt, bản lề, rãnh, mộng — của HP LINK và của OneClick).
- **Nhẹ**: mỗi nhãn chỉ là một đối tượng chữ của SketchUp (không tạo mặt / cạnh như chữ 3D), nằm trên tag **HP_NHAN** (tắt tag để ẩn), nằm trong tấm nên đi theo tấm.
- Tủ đã gắn nhãn: bấm **Cập nhật liên kết** sau khi sửa / dựng lại tủ thì nhãn tự viết lại (tấm mới cũng có nhãn). Tủ chép (copy) có nhãn với mã riêng của nó. **Xóa nhãn tấm** để gỡ.

## Kiểm thử

117 kịch bản tự động (thêm: tấm góc bo trong group lồng, tấm đầu tròn, tấm vát cạnh trong tủ chạy bộ quy tắc, dán 1 đoạn cong bằng nẹp khác, hốc khuyết; cam theo mặt bấm, đảo mặt theo mặt có cam; nhãn: đủ thông tin, không thêm hình học, đi theo tủ khi dựng lại, tủ chép, xóa nhãn).

# HP LINK 2.0.0

## Liên kết đi theo tủ khi sửa

- **Liên kết tạo bằng bộ quy tắc được tạo lại từ hình học hiện tại mỗi lần Cập nhật**, thay vì cố tìm lại từng tấm cũ. OneClick dựng lại tủ (mã tấm mới), đổi kích thước cánh / tủ, thêm / bớt đợt, vách chia, di chuyển hồi: liên kết luôn đúng như vừa chạy bộ quy tắc trên tủ đó.
- Giữ nguyên những gì đã chỉnh tay (gắn theo mã tấm OneClick – sheet_id): đảo mặt cam, vị trí đã dời, vị trí đã xóa, bên bản lề đã đổi, cạnh đã dán bằng nẹp khác, vai trò tấm gán tay. Liên kết đã **xóa hẳn** không bị tạo lại (chạy lại bộ quy tắc cho tủ thì làm mới hoàn toàn). Cặp tấm đã có liên kết thủ công thì bộ quy tắc không tạo trùng.
- Bản lề luôn theo quy ước **phủ hồi A · giữa hồi B · lọt hồi C**, kể cả bản lề tạo thủ công (đổi trong cùng họ mẫu BẢN LỀ … / BẢN LỀ KÍNH …).
- Tủ không đổi thì không tính lại (nhanh); 8 tủ: Cập nhật ~1,5 s.

## Sửa lỗi

- Mất chỉ dán cạnh khi OneClick dựng lại cánh (mặt cạnh mới chưa tô mà vẫn coi là xong).
- Mất toàn bộ liên kết khi OneClick đổi mã khung con / cánh ("Không xác định duy nhất cụm tủ").
- Liên kết thủ công báo "Ánh xạ chi tiết xung đột" sau khi tủ được dựng lại.
- Dán cạnh thủ công **"Dán tất cả các cạnh"**: bấm gần mép vẫn chỉ dán 1 cạnh; tích ô khi công cụ đang chạy không có tác dụng; sau Cập nhật bị thêm quan hệ dán cạnh tự động trùng.
- Cạnh chọn tay để dán vẫn bị bỏ vì có tấm chạm vào.
- Ẩn cánh / nhóm cánh rồi Cập nhật làm xóa liên kết của cánh.
- Tủ nằm trong group phòng, tủ chép (copy) rồi xóa tủ gốc, chạy lại bộ quy tắc trên khung con: không còn nhân đôi liên kết. Gom tủ vào group mới: liên kết vẫn được tìm lại.
- Một tủ đang khóa không còn làm hỏng Cập nhật của cả model (chỉ báo lỗi ở tủ đó).
- Xóa vị trí trên tấm chép không còn xóa nhầm liên kết của tấm gốc; mặt dán cạnh của tủ chép thuộc về tủ chép.
- Bản lề: tên vị trí trên / dưới không còn đảo khi hồi bị lật (mirror); một cánh chỉ có một bộ bản lề.
- Xóa quan hệ mồ côi dọn cả biên dạng và mặt dán cạnh còn sót.
- Công cụ Di chuyển đo từ vị trí liên kết hiện tại; rê chuột trong công cụ Đảo mặt / Di chuyển nhẹ hơn.

## Cách dùng

Sửa tủ bằng OneClick (hoặc tay) xong → bấm **Cập nhật**. Muốn tự cập nhật sau mỗi thao tác: Cài đặt chung → "Tự cập nhật liên kết sau mỗi thao tác" = 1 (mặc định tắt để không chen vào lúc OneClick đang dựng tủ).

## Kiểm thử

103 kịch bản tự động, gồm 32 kịch bản sửa tủ đầu-cuối trên mô hình SketchUp giả lập (dựng lại tủ, đổi kích thước, thêm / bớt tấm, A/B/C, tủ chép, tủ khóa, tủ trong phòng, ẩn cánh, chỉnh tay giữ sau khi dựng lại, Cập nhật lần hai không đổi gì).

# HP LINK 1.9.2 RC27

## Sửa trong RC27 (file HOAN)

- Cánh lọt lòng (nằm giữa hai mặt trong của hồi) nay luôn nhận **bản lề C**, kể cả khi hồi không nhô ra ôm cạnh cánh (ví dụ hồi trái sâu 599, hồi phải sâu 580: trước đây bên trái ra C, bên phải ra B). Trường hợp "cánh đứng sát mép" chỉ ra B khi tấm đỡ là thanh chia (cánh giữa của tủ 3 cánh).
- Tủ đã tạo bằng bộ quy tắc: bấm Cập nhật, bản lề tự đổi B → C.

# HP LINK 1.9.1 RC26

## Bảng Quy luật liên kết tự động theo chuẩn OneClick (theo setting_20261020_172641.data)

- Bố cục như OneClick: danh sách **Bộ quy luật** bên trái (Thêm / xóa), Tên + Mã quy luật, các tab Tủ áo / tủ trang trí · Tủ nhựa · Giường · Các hệ vách · Các loại hộc kéo · Tấm chưa xác định · Dán cạnh · Rãnh hậu · **Thao tác trên một tấm** (chống cong vênh).
- Hai bảng **Liên kết giữa các tấm** và **Quy luật cho cánh**; ô tích để chọn dòng + **Chọn nhanh liên kết** gán một mẫu cho mọi dòng đã chọn; "Không liên kết" = tắt quy luật.
- Xuất .data cho OneClick ghi bộ quy luật đúng cấu trúc OneClick (anti_warp, back_groove, code, edge_banding, id, name, products); quy luật trống không ghi, rãnh hậu / dán cạnh trống ghi null. Kiểm tra: nhập rồi xuất lại file .data của xưởng → bộ quy luật giống hệt từng ký tự.
- Cấu hình mặc định của HP LINK cập nhật theo file .data mới (57 mẫu, 4 bộ quy luật).
- Quy luật riêng theo cặp vai trò vẫn có (khung "Thêm quy luật riêng"), chỉ dùng trong HP LINK, không xuất sang OneClick.

# HP LINK 1.9.0 RC25

## Mới trong RC25 — bảng Quy luật liên kết tự động đầy đủ

- Mỗi loại đối tượng có đủ các quy luật như OneClick: Bắt vít tấm không lộ vít, Hồi – nóc, Hồi – đáy, Hồi – đợt cố định, Hồi – đợt di động, Chia đứng – nóc / đáy, Chia ngang / chia đứng tiếp xúc, Chia ngang / chia đứng cắt qua nhau, Len chân – đáy, Len chân – hồi, Len nóc – nóc, Len nóc – hồi, Bản lề (quy luật cho cánh). Hộc kéo: Liên kết các tấm hộc kéo, Rãnh đáy ngăn kéo.
- **Thêm / xóa quy luật**: nút Xóa trên từng dòng; khung "Thêm quy luật" để thêm lại quy luật OneClick đã xóa hoặc tạo **quy luật riêng theo cặp vai trò** (ví dụ Đợt cố định – Chia đứng dùng mẫu khác). Quy luật riêng được xét trước quy luật OneClick.
- **Thêm / xóa bộ quy luật** (bộ mới chép từ bộ đang chọn), sửa tên và mã quy luật.
- Len chân / len nóc: mặc định "Không liên kết" như OneClick; chọn mẫu thì HP LINK khoan theo mẫu đó.
- Bản lề: "Không liên kết" = không tạo bản lề; chọn mẫu (ví dụ BẢN LỀ KÍNH A) thì A / B / C lấy cùng họ mẫu đó.
- Xuất .data cho OneClick mang theo bộ quy luật thêm / xóa; quy luật riêng theo cặp vai trò chỉ có trong HP LINK.

# HP LINK 1.8.5 RC24

## Sửa trong RC24 — chống đơ máy

- Rê chuột trong các công cụ (Xóa vị trí, Đảo mặt / đổi bên bản lề, Di chuyển liên kết) trước đây đọc lại toàn bộ dữ liệu quan hệ (vài MB JSON) và quét lại cả tủ ở **mỗi lần chuột nhích** → máy khựng / đơ. Nay dữ liệu được đọc một lần và kết quả rê chuột được nhớ lại cho tới khi đổi đối tượng hoặc dữ liệu đổi.
- Danh sách liên kết trong bảng HP LINK không còn mở lại mọi group liên kết sau mỗi thao tác (chỉ tính lại quan hệ vừa đổi).
- Chọn nhiều đối tượng một lúc (Ctrl+A, quét chọn) chỉ gửi một lần cập nhật sang bảng HP LINK thay vì một lần cho mỗi đối tượng.

# HP LINK 1.8.4 RC23

## Sửa trong RC23

- Lỗi **"RC giới hạn 500 quan hệ/model"**: giới hạn cũ của bản thử nghiệm. Một tủ có khoảng 100–170 quan hệ (kể cả dán cạnh), nên 3–4 tủ trong một file đã chạm ngưỡng. Nay: tối đa 20 000 quan hệ / model, 1 500 tấm / lần chạy bộ quy tắc, 50 000 đối tượng khi quét.
- Chạy bộ quy tắc nhanh hơn với vùng chọn lớn: bước tránh gia công hai mặt chỉ so các vị trí trên cùng một tấm (8 tủ / 800 tấm: 18 s → 7 s).

# HP LINK 1.8.3 RC22

## Sửa trong RC22 (theo file TES_LK)

- **Cam hồi – đáy không tạo được** ("mặt gia công ở khe hở dưới 20 mm"): thành hộc kéo cách mặt cam trên hồi 13,5 mm nên bị coi là khe hẹp. Hộc kéo và cánh là chi tiết di động, OneClick không tính khi xét khe hở → nay HP LINK cũng bỏ qua.
- **Mất bản lề khi đổi kích thước**: cánh thấp (300 mm) có 2 đợt, bước tránh đợt đẩy hai bản lề về 140 / 160 mm → lỗi "Hai lỗ gia công chồng nhau" và quan hệ không theo tủ nữa. Tránh đợt nay: dời xuống 60 mm → nếu không được thì sát dưới đợt → lên 60 mm → sát trên đợt; vị trí mới luôn cách mép cánh ≥ bán kính chén + khoảng tránh và cách bản lề khác ≥ đường kính chén + khoảng tránh. Không có chỗ hợp lệ thì giữ nguyên.

# HP LINK 1.8.2 RC21

## Sửa trong RC21 — không đụng vào dữ liệu của OneClick

- **Giảm dung lượng file** không còn gọi lệnh dọn (purge) vật liệu / component / style của SketchUp. Lệnh đó xóa cả vật liệu và component OneClick cất sẵn trong file (thư viện cho bảng thuộc tính), dù chưa dùng. Nay chỉ dọn phần thừa của chính HP LINK.
- HP LINK **không ghi thêm thuộc tính** lên khung / tấm của OneClick nữa (trước đây ghi dấu `source_uuid` để khôi phục). Liên kết được nhận lại theo mã của OneClick (sheet_id, node_id…). Menu **Gỡ dấu HP LINK khỏi tủ OneClick** xóa các dấu cũ.
- Menu **Chế độ an toàn (không theo dõi model)**: gỡ mọi observer của HP LINK, để kiểm tra HP LINK có chen vào OneClick hay không. Liên kết vẫn cập nhật bằng nút Cập nhật.

# HP LINK 1.8.1 RC20

## Sửa trong RC20 (theo khảo sát oneclick8.1 / 8.2)

- **Lỗi khi mở file** ("SyntaxError … read_default"): SketchUp trên Windows tự chạy (eval) chuỗi cấu hình dài lưu trong registry. Cấu hình nay lưu ở file `%APPDATA%\HP_LINK\configuration.json`; mọi lỗi đọc cấu hình cũ đều được bỏ qua, không còn chặn lúc nạp plugin. Mở bảng HP LINK một lần để cấu hình được ghi sang file mới.
- **Len chân / thanh chân không khoan liên kết** — đúng như OneClick (khảo sát 3, 4, 7 đều không có liên kết ở len chân, thanh chân). Trước đây HP khoan cam len chân ↔ hồi.
- **Dán cạnh không vẽ thêm group**: OneClick chỉ cần mặt cạnh được tô màu + thuộc tính fuji_dict. Bỏ 217 group "HP LINK — Dán cạnh" vẽ đè trên tủ hồng → file nhẹ hơn, thao tác nhanh hơn. Xóa riêng 1 cạnh dán: dùng nút Xóa vị trí, trỏ vào mặt cạnh đã dán. Bấm Cập nhật một lần để dọn các group cũ.
- Cập nhật báo số **quan hệ mồ côi** (tấm đã bị xóa / khung tủ cũ) và gợi ý xóa bằng Giảm dung lượng file.

# HP LINK 1.8.0 RC19

## Sửa trong RC19 — nhẹ máy, không chen vào lúc OneClick đổi kích thước

- **Tự cập nhật sau mỗi thao tác: mặc định TẮT.** Trước đây sau mỗi thao tác (kể cả lúc OneClick đang đổi kích thước / dựng lại tủ qua nhiều bước), HP LINK chạy lại toàn bộ liên kết và sửa model ngay giữa chừng — gây khựng và có thể làm OneClick chia sai. Nay HP LINK chỉ ghi nhận tấm nào đã đổi và báo ở thanh trạng thái; bấm **Cập nhật** khi xong. Bật lại trong Cài đặt chung → "Tự cập nhật liên kết sau mỗi thao tác" (khi bật: chờ model rảnh 1,5 s và chỉ cập nhật liên kết của các tấm vừa đổi).
- Cập nhật ngầm bỏ qua các quan hệ đã lỗi mà tấm không còn (ví dụ tủ cũ đã xóa) thay vì thử khôi phục lại mỗi lần.
- Danh sách liên kết chỉ được dựng khi bảng HP LINK đang mở.
- Giảm dung lượng file: thêm tùy chọn **Xóa quan hệ mồ côi** (cả hai tấm đã bị xóa và không khôi phục được).

# HP LINK 1.7.1 RC18

## Sửa trong RC18

- Tránh gia công hai mặt cùng tấm: thay vì dời cả hàng về một phía, các vị trí cam của liên kết ở mặt thứ hai **lùi vào phía giữa 10 mm** (vị trí đầu +10, vị trí cuối −10); liên kết mặt kia giữ nguyên. Liên kết đã dời kiểu cũ được chuyển sang kiểu mới khi bấm Cập nhật.

# HP LINK 1.7.0 RC17

## Sửa trong RC17 — tránh gia công trùng ở hai mặt cùng một tấm

- Bước "lệch liên kết hai mặt" nay chạy cả khi **Cập nhật**, nên áp dụng cho liên kết tạo thủ công, liên kết trong file cũ và tủ đã sửa — không chỉ lúc chạy bộ quy tắc.
- Tính cả **mộng dogbone** (trước chỉ tính lỗ tròn). Vết gia công tham chiếu (biên mộng dương, dán cạnh) không tính.
- Liên kết ở mặt thứ hai của tấm dời cả hàng 10 mm (cài đặt "Lệch liên kết hai mặt cùng tấm") để tâm các vị trí cách nhau ≥ 10 mm.
- Nếu hai vết gia công vẫn chồng lên nhau mà tổng độ sâu ≥ dày tấm (ví dụ mộng dogbone sâu 13 mm ở cả hai mặt đợt dày 17,5 mm — sẽ thủng), riêng vị trí đó được dời tiếp dọc theo mép đến khi hai vết cách nhau ≥ 10 mm; lỗ cam của liên kết giữ nguyên. Không dời được thì báo cảnh báo trong kết quả.

# HP LINK 1.6.0 RC16

## Mới / sửa trong RC16

- **Bản lề cánh đôi**: các cánh đứng cạnh nhau được mở theo cặp — cánh 1 bản lề trái, cánh 2 bản lề phải, cánh 3 trái, cánh 4 phải (tủ 4 cánh: 2 cánh giữa cùng bắt bản lề B lên thanh chia giữa).
- **Đổi bên bản lề bằng tay**: dùng nút Đảo mặt, trỏ vào bản lề hoặc vào cánh → bản lề chuyển sang hồi / chia đứng ở bên kia cánh (tự đổi mẫu A/B/C). Lựa chọn được giữ khi Cập nhật và khi chạy lại bộ quy tắc.
- **Bản lề trùng đợt**: nếu chén bản lề (bán kính chén + "Khoảng tránh bản lề") chạm vào đợt bắt trên cùng hồi / chia, bản lề tự dời xuống 60 mm (không đủ chỗ thì dời lên). Chỉnh trong Cài đặt chung → "Dời bản lề khi trùng đợt".
- **Nhận diện lại A / B / C khi di chuyển hồi**: khi Cập nhật, bản lề theo bộ quy tắc được ghép lại với tấm đỡ đúng quy tắc ở cùng bên cánh (phủ thật / lọt thật trước, cánh chỉ đứng sát chia đứng là phương án cuối). Hồi bị đẩy ra trước lấn vào cánh → nhận là C (lọt), không còn nhảy sang chia đứng thành B.
- **Mới — Di chuyển liên kết** (icon mới): bấm vào vị trí liên kết (cam, chốt, mộng, bản lề), bấm về phía muốn dời, nhập khoảng cách mm (hoặc gõ số rồi Enter). Giữ Ctrl khi chọn = dời cả liên kết. Vị trí đã dời được giữ khi Cập nhật / chạy lại bộ quy tắc. Ctrl+Z hoàn tác.

# HP LINK 1.5.0 RC15

## Sửa trong RC15 (theo khảo sát tủ oneclick6)

- **Dán cạnh**: trước đây khi xét cạnh có bị chặn không, HP LINK chỉ nhìn các tấm trong cùng group, nên cánh, hậu, hộc kéo (nằm trong group con riêng) không thấy các tấm của tủ. Nay xét toàn bộ tủ như OneClick: hậu chỉ dán trên/dưới, đáy và thành hộc kéo không dán cạnh bị cánh áp sát.
- **Thanh chia đứng có khấc** (khấc giằng trên) trước đây bị bỏ dán cạnh do lỗi kiểm tra mặt; nay dán đúng phần mặt cạnh thật.
- **Dán cạnh thủ công**: không bật X-ray; chọn đúng tấm và mặt nhìn thấy dưới con trỏ. Vùng "gần mép" tính theo màn hình (~20 px), nên phóng to sẽ không còn dễ chọn nhầm cạnh khác.
- **Bản lề**: cánh giữa của tủ 3 cánh (thanh chia đứng đã bị cánh bên cạnh phủ, cánh này nằm sát cạnh chia) nay nhận bản lề **B** trên thanh chia.
- **Mới — lệch liên kết hai mặt**: khi một tấm có liên kết khoan từ cả hai mặt (thanh chia đứng có đợt hai bên, đợt có chia đứng trên và dưới), bộ quy tắc tự dời các vị trí ở mặt thứ hai 10 mm dọc theo mép để mũi khoan không trùng vị trí. Chỉnh trong Cài đặt chung → "Lệch liên kết hai mặt cùng tấm (mm, 0 = tắt)". Cam và lỗ chốt của liên kết đó dời cùng nhau.

# HP LINK 1.4.0 RC14

## Mới trong RC14

- **Đảo mặt cam**: trỏ vào mặt lớn của một chi tiết (không trúng vị trí cam) → mọi cam gắn với chi tiết đó (ví dụ 4 chi tiết nối vào nóc) chuyển về mặt đang trỏ, một lần Ctrl+Z hoàn tác. Trỏ đúng một vị trí cam → chỉ đảo vị trí đó (Ctrl: cả liên kết).
- **Dán cạnh** theo đúng quy tắc OneClick (đã đối chiếu 31/31 tấm với file khảo sát): một cạnh chỉ bỏ dán khi các tấm nằm sát cạnh đó che ≥ 50% diện tích mặt cạnh. Cạnh không bị tấm nào chặn luôn được dán.
- **Dán 1 cạnh dễ hơn**: không cần trỏ đúng mặt cạnh mỏng — trỏ trên mặt lớn gần mép (khoảng 15% bề rộng, tối đa 60 mm) cũng chọn cạnh đó (sáng xanh); trỏ giữa mặt lớn → dán các cạnh của tấm.
- **Bản lề nhận khe hở**: cánh cách hồi/vách tới 10 mm vẫn nhận bản lề (trước đây chỉ ~0.5 mm).
- **Giảm dung lượng file** (nút mới + menu): dọn component / vật liệu / style không còn dùng (giữ nguyên layer), rút gọn dữ liệu HP LINK lưu trong model (bỏ bản sao mẫu OneClick, ghi chú; chữ ký quan hệ lưu dạng mã băm). Lưu file sau khi chạy để thấy dung lượng mới. Lần cập nhật đầu tiên sau khi nâng cấp, các liên kết cũ sẽ được vẽ lại một lần.

# HP LINK 1.3.0 RC13

## Mới trong RC13

- Bản lề tạo theo bộ quy tắc tự đổi mẫu khi cánh / vách thay đổi: cánh phủ hồi → A, phủ một phần → B, lọt lòng → C (theo mẫu tên kết thúc A/B/C). Bản lề tạo thủ công giữ mẫu đã chọn.
- Đảo mặt chỉ áp dụng cho cam: bấm = đảo **một vị trí cam**, giữ Ctrl khi bấm = đảo **cả liên kết** (mọi vị trí cam); mộng, rãnh, bản lề giữ nguyên. Có hai mục menu / nút riêng. Lựa chọn được giữ khi cập nhật và chạy lại bộ quy tắc.
- Liên kết thủ công: model tự chuyển X-ray khi bấm chọn (trả lại khi thoát); mũi tên ↑/↓ chuyển giữa các tấm nằm dưới con trỏ (gần → xa) để chọn tấm bị che.
- Dán cạnh thủ công: trỏ vào mặt cạnh của tấm → chỉ dán cạnh đó (tô sáng cạnh); bấm mặt lớn → dán các cạnh như trước. Mỗi cạnh có thể dùng loại nẹp khác nhau: dán một cạnh bằng nẹp khác sẽ chuyển cạnh đó sang loại nẹp mới.

# HP LINK 1.2.0 RC12

## Sửa trong RC12

- Bản lề không còn mất khi di chuyển / đổi tủ: OneClick dựng lại mọi tấm (mã persistent ID mới) nhưng giữ `sheet_id`; HP LINK tìm lại cánh theo `sheet_id`, rồi gắn lại vào hồi / chia đứng mà cánh đang phủ hoặc lọt. Trước đây chỉ gắn lại được khi cánh còn nguyên.
- Bản lề C có chữ khắc C (cùng kiểu và khung toạ độ với chữ A, B của OneClick).
- Rãnh hậu nới dài đủ `nới dài rãnh` ở mỗi đầu như OneClick (hậu 60→1500, nới 3 → rãnh 57→1503), không cắt bớt ở mép tấm. Trước đây chỉ nới một nửa và bị cắt ở mép.
- Khảo sát OneClick xuất thêm danh sách quan hệ HP LINK (trạng thái, lỗi) để chẩn đoán.

# HP LINK 1.1.0 RC11

## Sửa trong RC11 (theo khảo sát tủ HP LINK so với tủ OneClick)

- Tổ hợp camdogbone ghi `config_data` của mẫu con (D12, Dogbone 60) như OneClick; trước đây ghi tên `camdogbone` với độ sâu, dao, H rỗng — nguyên nhân nesting báo lỗi.
- `config_data` của mộng đủ các khoá `d1_*` / `d2_*` và đúng thứ tự OneClick; thêm khoá `hinge_type` (bản lề) và `groove_type_id` (rãnh) như OneClick.
- `chot_side` dùng cạnh siêu nhỏ như OneClick thay cho điểm dựng (hết dấu nhỏ ở đầu đợt).
- Chữ khắc bản lề theo mẫu đã chọn: BẢN LỀ A → chữ A, B → chữ B, **C không khắc** (kể cả khi cánh phủ hồi).
- Khi đổi đối tượng làm cánh không còn khớp tấm đỡ cũ, Cập nhật tự gắn lại bản lề vào hồi / chia đứng mà cánh đang phủ hoặc lọt.
- Vị trí bản lề lấy từ L của mẫu bản lề (OneClick: 80). Nếu bản lề cách đầu 100, sửa L trong mẫu BẢN LỀ A/B/C.


## Mới trong RC10 — ghi liên kết đúng định dạng OneClick

Dựa trên file Khảo sát OneClick của tủ liên kết bằng OneClick, HP LINK giờ tạo các group giống hệt OneClick để nesting nhận (cài đặt `Đầu ra theo định dạng OneClick` = 1, mặc định):

| Liên kết | Group (layer) | Nằm trong | Gốc / trục | Bên trong |
| --- | --- | --- | --- | --- |
| Cam `oc_cam` | Fuji_miscellaneous | tấm A | tâm lỗ trên mặt cam, Z ra ngoài mặt | đường tròn 24 đoạn, Ø cam |
| Chốt `chot_cam` | Fuji_miscellaneous | tấm B | tâm lỗ trên mặt B, Z ra ngoài | đường tròn Ø chốt |
| `chot_side` | Fuji_miscellaneous | tấm A | cùng điểm, Z hướng sang B | điểm đánh dấu (OneClick luôn có, kể cả không khoan cạnh) |
| Mộng âm `dogbone_female` | Fuji_dogbone_female | tấm nhận | tâm rãnh, Y dọc rãnh | 10 cạnh: `dogbone_edge`, `edge1/2`, `mark1/2` cách cạnh = bán kính dao |
| Mộng dương `dogbone_male` | Fuji_dogbone_male | tấm cạnh | giữa chân tai, -Y vào tấm nhận | khối 55 × 10 × dày, 6 cạnh `dogbone_male_edge` |
| Rãnh `chanel` | Fuji Groove, vật liệu màu mẫu | tấm nhận | toạ độ tấm | 1 mặt chữ nhật trên mặt tấm |
| Bản lề `hinge35` | Fuji_miscellaneous | cánh | tâm chén, Y dọc trục bản lề, Z ra mặt trong | Ø35 + group `direction_line` |
| Dấu bản lề `tool_path` | Fuji_miscellaneous | cánh | toạ độ tấm | chữ A / B khắc trong chén (C không có, như OneClick) |

Các khoá `fuji_dict` (`type`, `config_data`, `minifixID` chung cho các phần của một vị trí, `pairs` = sheet_id A~B, `persit_pairs`, `minifix_modal`, `side_modal`, `dogbone_modal`, …) ghi đúng như OneClick. Dán cạnh: sơn mặt cạnh + 5 khoá OneClick (như RC9). Biên dạng dán cạnh của HP LINK chuyển sang layer `HP_DAN_CANH`.

Sửa thêm: H của cam đo từ mặt cam như OneClick (trước lệch 0,5 mm). Layer `Fuji_miscellaneous` tạo mới có màu như OneClick.

Đặt `Đầu ra theo định dạng OneClick` = 0 để quay lại biên dạng HP cũ. Liên kết cũ được vẽ lại ở lần Cập nhật kế tiếp.

# HP LINK 0.9.1 RC9

0.9.1: sửa lỗi "no block given" khi chạy Khảo sát OneClick.

## Mới trong RC9

- Mộng dương là khối 3D thật nhô khỏi cạnh tấm (55 × 10 × dày tấm), màu layer `Fuji_dogbone_male` như OneClick. Mộng âm và rãnh hậu có mặt tô màu (rãnh theo màu mẫu, vd PHAY HẬU `#d00243`; mộng âm theo màu layer `Fuji_dogbone_female`). Layer mới tạo lấy màu như trong model OneClick.
- Dán cạnh ghi mặc định các khóa OneClick trên mặt cạnh (`automatic_edge_banding`, `edge_banding`, `edge_color`, `edge_type_name`, `edge_type_thick`) để nesting nhận. Mặt đã có dán cạnh do OneClick ghi được giữ nguyên.
- Icon mới **Đảo mặt liên kết cam / chốt**: bấm icon, rê vào cam / chốt / mộng (hoặc mặt tấm gần đó) — cả liên kết được tô tím — bấm để đảo sang mặt kia. Lựa chọn được giữ khi Cập nhật và khi chạy lại bộ quy tắc.
- Icon **Khảo sát OneClick (mẫu chuẩn)**: chọn một tủ liên kết bằng OneClick → xuất JSON đầy đủ thuộc tính và hình học của cam, mộng, rãnh, dán cạnh, bản lề. Dùng file này để HP LINK ghi đúng định dạng OneClick cho nesting.
- Thử nghiệm (mặc định tắt): `oneclick_native_records = 1` ghi lên biên dạng HP LINK các khóa OneClick đã giải mã (`type` oc_cam / chot_cam / chot_side / dogbone_female / dogbone_male / chanel, `config_data`, `minifixID`, `pairs`, `persit_pairs`). Hình học bên trong vẫn là của HP LINK, phải kiểm tra nesting trước khi cắt.

# HP LINK 0.8.0 RC8

## Mới trong RC8

- Mộng (Dogbone) theo đúng OneClick: rãnh âm dài L1 (60), mép rãnh cách đầu tấm L (80) — tấm 550 có rãnh 80→140 và 410→470; tai mộng dương nhô L2 (10), rộng L1 − 2 × nới dài rãnh (60 − 2 × 2.5 = 55).
- Tấm có hốc khuyết ở cạnh liên kết (vd thanh chia đứng khuyết góc cho giằng trên): vị trí liên kết chỉ rải trên phần mặt cạnh thật, không còn lỗi "Biên mộng dương: không nằm trên mặt thật của tấm".
- Dán cạnh hiện màu như OneClick: mặt cạnh của tấm được sơn vật liệu đặt tên theo màu của mẫu (vd `#70FFFF` cho nẹp 21); xóa / cập nhật liên kết trả lại vật liệu cũ. Đường viền dán cạnh cũng mang màu đó.
- Tùy chọn `Ghi dán cạnh vào thuộc tính OneClick` (mặc định 0 = tắt): khi bật, ghi thêm trên mặt cạnh đúng các khóa OneClick dùng (`automatic_edge_banding`, `edge_banding`, `edge_color`, `edge_type_name`, `edge_type_thick`). Chưa kiểm chứng OneClick xuất nesting từ các khóa này.
- Liên kết tạo bằng bản cũ được vẽ lại một lần ở lần Cập nhật kế tiếp.

# HP LINK 0.7.0 RC7

## Mới trong RC7

- Liên kết tự động: một cặp tấm lỗi (vd hai lỗ chồng nhau) không còn chặn cả lượt; cặp lỗi bị bỏ qua và liệt kê rõ ở đầu kết quả, các cặp khác vẫn được tạo.
- Mặt cam theo chiều cao: tấm ngang từ chân tủ tới `Cao đổi mặt cam` (mặc định 1700 mm, ở Cài đặt chung) có cam quay xuống, cao hơn quay lên; tấm đứng quay vào trong tủ. Liên kết thủ công có tùy chọn Mặt cam: tự động / mặt 1 / đảo.
- Bản lề theo cấu hình OneClick: chén Ø35 sâu 13, tâm cách cạnh cánh `M` = 21.5, cách hai đầu `L` = 80, số lượng theo phạm vi (≤1000: 2…). Tự chọn mẫu theo vị trí cánh: **A phủ hồi**, **B giữa hồi**, **C lọt hồi** (mẫu tên kết thúc bằng A/B/C). Ưu tiên hồi ngoài, sau đó độ phủ lớn hơn. Chén tránh đợt theo `Khoảng tránh bản lề`. Layer `HP_BANLE_A/B/C`.
- Chi tiết hộc kéo của OneClick (ENDL/ENDR/BACK/FRONT/BOTTOM_DRAWER) không còn bị liên kết như hồi tủ; đáy hộc kéo nhận rãnh theo quy tắc `ranh_day_ngan_keo` của nhóm Hộc kéo.
- Liên kết thủ công làm theo giao diện OneClick: Khoảng cách tới mép, Tạo một dãy vị trí (+ số vị trí), Dán tất cả các cạnh, danh sách nhóm Mẫu liên kết / Dán cạnh / Rãnh / Cam chốt / Mộng / … / Bản lề / Khấu; bấm tên mẫu là vào chế độ bấm tấm trên model. Liên kết thủ công không bị chặn bởi ngưỡng chiều dài (như thanh nẹp 60 mm làm bằng OneClick).

## Mới trong RC6

- Hai icon riêng trên toolbar HP LINK: **Xóa vị trí liên kết** (bấm icon rồi bấm vào cam/chốt/mộng/rãnh trên model, kể cả trong group lồng nhiều cấp, không cần mở group) và **Xóa tất cả liên kết trong đối tượng**.
- Vai trò tấm đọc trước từ thẻ OneClick `fuji_dict` (`sheet_type`: TOP, BOTTOM, ENDL/ENDR, VER_DIV, HOZ_DIV, TOEBASE, smart_back, smart_door…; `comp_type`: door, back, no_hole). Tấm `no_hole` không khoan liên kết.
- Quy tắc theo cặp vai trò, không phụ thuộc tấm nào mang cạnh: nóc nằm giữa hai hồi hay hồi đứng trên đáy đều dùng `hoi_noc` / `hoi_day` của bộ quy tắc.
- `Chiều dài tối thiểu cho liên kết` đo trên đoạn liên kết (cạnh được nối), giống OneClick: thanh 60×1600 vẫn có cam dọc cạnh 1600, không có cam ở đầu 60.
- Mặt cam theo quy tắc chiều cao (xem RC7).
- Nhập được cả file nesting `.data` của OneClick (chứa sẵn cấu hình và bộ quy tắc).
- `Khoảng tránh bản lề` mặc định 10 mm theo `.data` của xưởng.

RC5 áp dụng cùng lúc các quy tắc cam/chốt/mộng, rãnh hậu và dán cạnh đã bật; dùng ngưỡng chung cho tạo tự động, thủ công và cập nhật sau đổi kích thước. Có lệnh xóa từng vị trí, toàn bộ quan hệ hoặc tất cả liên kết trong đối tượng đang chọn. Đầu ra là biên dạng theo layer bên trong từng chi tiết, giữ nguyên hình học tấm.

## Cài đặt và dùng lại model cũ

SketchUp → Extension Manager → Install Extension → HP_LINK_0.5.0_RC5.rbz → khởi động lại SketchUp. Cài đè HP LINK cũ, giữ nguyên OneClick. Nếu chưa thấy icon: View → Toolbars → HP LINK.

Mở model cũ, bấm Cập nhật một lần để chuyển biên dạng và lưu dấu nguồn trước khi đổi kích thước. Nếu quan hệ đã mất toàn bộ đường dẫn trước khi có dấu, dùng tab Khôi phục liên kết, chọn lại các tấm và bấm Gắn lại ở dòng tương ứng. Một tấm cho dán cạnh, hai tấm cho cam/chốt/mộng/rãnh. Không đoán sang cụm khác khi nhận dạng mơ hồ.

## Cài đặt liên quan nhau

- Cam/chốt/mộng: đoạn liên kết (chiều dài cạnh được nối giữa hai tấm) phải từ `Chiều dài tối thiểu cho liên kết` trở lên; chiều dày mỗi tấm phải đạt ngưỡng riêng. Với ngưỡng 90 mm, chi tiết nối bằng cạnh dài 89 mm không sinh liên kết; 90 mm đủ điều kiện kích thước nhưng vẫn phải thỏa bố trí, biên lỗ và độ sâu. Chi tiết hẹp (vd 60 mm) nối bằng cạnh dài vẫn có cam như OneClick. Mẫu có một vị trí dùng giữa đoạn; mẫu nhiều vị trí phải đủ chỗ cho khoảng cách hai đầu.
- Khi thu nhỏ dưới ngưỡng, plugin xóa biên dạng HP LINK không còn hợp lệ, giữ công thức ở trạng thái Tạm ngưng. Khi tăng kích thước đủ điều kiện, tính lại vị trí và số lượng từ công thức. Không co giãn đường kính cam/chốt theo kích thước tủ.
- `Ngưỡng khe hở` loại liên kết có mặt khoan bị chắn trong khe hẹp, đồng thời loại đoạn cạnh dán bị che. Ngưỡng này không cho phép nối hai tấm đang cách rời nhau: tiếp xúc cam/chốt vẫn có sai số tối đa 0.3 mm.
- Rãnh có ngưỡng ăn sâu riêng, không dùng ngưỡng chiều dài/chiều dày cam. Chiều rộng rãnh lấy chiều dày thật của hậu cộng nới rộng. Cạnh hậu phải xuyên vào mặt hữu hạn của tấm nhận; chỉ chạm đường biên hoặc đặt hậu áp ngoài không tự sinh rãnh. Độ sâu từ mẫu phải đủ chứa phần hậu ăn vào và không vượt tấm nhận. Nới dài rãnh được giới hạn ở biên tấm.
- Dán cạnh có ngưỡng chiều dày và chiều dài đoạn riêng. Tính các đoạn cạnh hở sau khi trừ phần bị chi tiết khác che; cạnh của hậu cắm trong rãnh không nhận dán cạnh. Không lấy ngưỡng 90 mm của cam để chặn dán cạnh.
- `Số đoạn tham khảo` điều khiển số đoạn của đường tròn, từ 12–720. Độ dày chi tiết/hậu tham khảo hỗ trợ nhận diện vai trò, không thay độ dày thật của model.
- `Khoảng tránh bản lề` được lưu/xuất cho OneClick. HP LINK chưa sinh bản lề nên không tuyên bố đã kiểm tra ngưỡng này.

Cài đặt chung → Áp dụng cài đặt vào model để kiểm tra lại ngay. Liên kết giữa 2 tấm / Liên kết khác → Lưu cài đặt, hoặc Áp dụng cho liên kết đã tạo để cập nhật mẫu và các mẫu con trong tổ hợp. Với Dogbone, Sâu âm và độ sâu dao được đồng bộ; cấu hình nhập có hai giá trị mâu thuẫn bị báo lỗi.

## Áp dụng bộ quy tắc

Chọn cụm tủ → Liên kết tự động → chọn bộ quy luật / loại đối tượng → Kiểm tra → Thực hiện. Vai trò tấm lấy theo thứ tự: gán tay → thẻ OneClick (`sheet_type`/`comp_type`) → tên tấm → hình học. Mỗi cặp tấm tiếp xúc tra quy tắc theo cặp vai trò (hồi–nóc, hồi–đáy, hồi–đợt cố định/di động, chia đứng–nóc/đáy, chia ngang–chia đứng); quy tắc nào bật và gán mẫu thì tạo đúng mẫu đó, quy tắc tắt hoặc thiếu mẫu được liệt kê ở mục bỏ qua kèm lý do. Bộ quy tắc dùng từng mẫu được gán, không suy từ tên bộ. Rãnh hậu và dán cạnh là thao tác cấp bộ; rãnh đáy hộc kéo dùng mục riêng của nhóm Hộc kéo. Vai trò Hậu/Đợt/Cánh mơ hồ cần gán lại trong kết quả kiểm tra.

Kết quả liệt kê từng thao tác, mẫu, số biên dạng, layer và lý do không sinh. Khi bật Thay thế, áp dụng lại sẽ xóa các thao tác tự động cũ không còn bật trong vùng chọn, thêm/cập nhật các thao tác đang bật. Các quan hệ thủ công khác và các tủ ngoài vùng chọn được giữ. Lỗi hình học/mẫu của lượt tạo chặn toàn bộ lượt ghi, tránh tạo thiếu một phần bộ quy tắc.

Không có tấm hậu xuyên vào tấm nhận thì mục rãnh báo lý do, không tự đoán vị trí rãnh. Quy tắc không có vai trò/hình học tương ứng được báo trong các mục bỏ qua. Chống cong đang bật hoặc mẫu chưa có bộ sinh được báo rõ.

Thủ công: chọn mẫu trong cài đặt → chọn hai tấm hoặc Bấm A→B. Với rãnh, chọn hậu và tấm nhận giao nhau. Với dán cạnh, chọn một tấm hoặc bấm vào tấm. Cam/chốt có dãy theo mẫu, khoảng cách hai đầu riêng, vị trí đơn theo tỷ lệ/điểm bấm và đảo mặt.

## Xóa liên kết

Các lệnh có ở tab Khôi phục liên kết, menu Extensions → HP LINK và menu chuột phải HP LINK.

- Xóa vị trí: bấm icon đỏ **Xóa vị trí liên kết** (hoặc nút cùng tên ở tab Khôi phục liên kết), rê chuột vào cam/chốt/mộng/rãnh: vị trí được tô đỏ, phần đi kèm trên tấm đối ứng tô cam; bấm để xóa. Bấm trúng nét biên dạng hoặc bấm lên mặt tấm gần vị trí đều được, ở bất kỳ cấp group/component lồng nào. Công cụ giữ nguyên để xóa tiếp; Esc để thoát. Biên dạng của tủ copy chưa gắn quan hệ cũng xóa được (xóa vị trí đó và phần đi kèm trong cùng cụm). Xóa cả cam/chốt hoặc cặp mộng dương/âm thuộc vị trí đó, giữ vị trí khác. Vị trí đã xóa không tự hiện lại khi cập nhật/đổi kích thước; áp dụng lại bộ quy tắc với Thay thế là một lượt tạo mới.
- Xóa toàn bộ quan hệ này: xóa tất cả vị trí và công thức của dòng đó, kể cả biên dạng đi kèm trên tấm đối ứng.
- Xóa tất cả trong đối tượng: chọn tấm/cụm rồi bấm icon, hoặc chưa chọn gì thì bấm icon rồi bấm vào cụm trên model (giữ Ctrl để chỉ lấy tấm dưới chuột); có hộp xác nhận số quan hệ/biên dạng → xóa toàn bộ quan hệ liên quan và biên dạng HP LINK sót trong đối tượng, kể cả bản sao chưa gắn quan hệ. Biên dạng OneClick hoặc group chỉ trùng tên layer không bị coi là HP LINK.

Các thao tác có Undo. Tách định nghĩa dùng chung trước khi xóa để không làm mất liên kết của bản sao khác. Biên dạng RC cũ chưa có mã vị trí cần Cập nhật một lần trước khi dùng lệnh xóa từng vị trí. Nếu đang sửa bên trong chính group biên dạng, thoát group đó trước.

## Mộng và layer đối chiếu mẫu

Đã kiểm tra lại tên layer đọc được trong tám file SKP có thể tải trong môi trường này, và các kích thước trong file `.data` gốc. Các tên mặc định sau xuất hiện trong các file mẫu:

| Thao tác | Layer mặc định | Nơi đặt |
| --- | --- | --- |
| Mộng dương | `Fuji_dogbone_male` | Tấm A, biên dương có phần nhô theo L2 |
| Mộng âm | `Fuji_dogbone_female` | Tấm B, biên hốc có bù góc dao |
| Rãnh | `Fuji Groove` | Tấm nhận rãnh |
| Dán cạnh | `OneClick_edge_banding` | Mặt cạnh của tấm nhận nẹp |
| Cam / chốt | `HP_CAM_D<Ø>` / `HP_CHOT_D<Ø>` | Từng tấm tương ứng |

Có thể nhập layer Fuji/ABF riêng của xưởng trong từng mẫu. Tổ hợp giữ layer của mẫu con. Dogbone 60 mặc định từ `.data`: L1=60, L2=10, nới dài rãnh=2.5, nới rộng=0, sâu âm=13, dao=5 mm. Mộng dương là biên dạng tham chiếu phần nhô; không Boolean/khoét trực tiếp tấm.

Mỗi biên dạng nằm trong group trực tiếp ở chi tiết sở hữu; group và cạnh cùng layer. Circle/ArcCurve dùng add_circle; profile chỉ có đường bao kín. Không tạo mặt, đường tâm, đường chiều sâu hoặc nét nối phụ. Độ sâu, số lượt, dao và vật tư được giữ trong metadata HP LINK.

Tên layer đọc từ SKP chưa xác minh được quan hệ entity–layer hay định dạng record gia công native của OneClick. Giống tên layer không đủ chứng minh CNC đọc đúng. Plugin không giả mạo record gia công OneClick và không giải mã Ruby mã hóa.

## Đổi kích thước cả cụm

Lưu dấu phạm vi cụm, nhận dạng instance/ID logical đọc được trong fuji_dict và vị trí/hướng theo cụm. Khi OneClick thay persistent ID của tấm, tìm lại trong đúng cụm rồi tính lại biên. Nếu cả root tủ bị thay, cần nhận dạng logical của cụm còn tồn tại và duy nhất. Không đoán cụm từ tên hoặc vị trí toàn model. Bản sao có ID trùng hoặc nhiều tấm giống nhau cần gắn lại rõ ràng.

Observer gộp sự kiện 0.65 giây và đợi transaction kết thúc. Undo/Redo không tự chèn operation mới; có thể bấm Cập nhật. Theo dõi tự động tiếp tục khi người dùng bắt đầu thao tác mới.

## Phạm vi kiểm tra

Hỗ trợ sinh CAM, Dogbone, tổ hợp CAM+Dogbone, khoan, chốt đợt X1/X3, rãnh giao hậu vuông góc và biên dán cạnh. Những nhóm khác vẫn có cài đặt/nhập xuất `.data` nhưng nút tạo bị khóa. File `.data` giữ các trường và post processor không chỉnh sửa; layer riêng HP không thêm vào schema OneClick.

Tối đa 250 tấm, 500 quan hệ/model, 5000 instance/20 cấp quét. Chỉ nhận tấm có sáu mặt biên trực giao theo trục local, dày 3–60 mm; không hỗ trợ tấm cong/vát/shear. Rãnh thực nghiệm trên tấm chữ nhật, không tự suy rãnh từ hậu áp ngoài, rãnh LED theo đường vẽ hay các giao cắt phức tạp. Chưa nghiệm thu native SketchUp/OneClick 4.7.4, Undo/observer trên Desktop, CNC hoặc post máy thực tế.

86 kiểm tra tự động và ba luồng Chromium sử dụng hình học thuần, cây instance/biến đổi affine và native bridge giả lập. Kết quả mô phỏng không chứng minh tương thích gia công trên máy thực.

```sh
ruby tests/rules_test.rb
ruby tests/delete_tool_test.rb
node --test tests/engine.test.js tests/data.test.js
ruby tests/core_test.rb
ruby tests/workflow_test.rb
ruby tests/controller_test.rb
ruby tests/output_test.rb
ruby tests/recovery_test.rb
ruby tests/production_test.rb
node tests/ui_check.js
node tests/workflow_browser.js
node tests/settings_browser.js
python3 tools/build.py
```
