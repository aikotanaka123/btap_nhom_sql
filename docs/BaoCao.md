# BÁO CÁO BÀI TẬP NHÓM – CƠ SỞ DỮ LIỆU

> Nội dung để chép vào mẫu Google Docs của cô. Các chỗ `[ẢNH: …]` là vị trí chèn ảnh chụp: sơ đồ lấy trong `diagrams/`, ảnh lấy trong `demo/`: ảnh 01–10 là giao diện Java (mục 3.5 gợi ý 4 ảnh tiêu biểu, có thể thay bằng ảnh khác), ảnh 11–17 là kết quả chạy `05_demo_chuong10.sql` trên SSMS (mục 3.3–3.4), ảnh 18–22 là số dòng các bảng và kết quả Q1–Q11 trên SSMS (mục 2.6–2.7).

## 1. Thông tin nhóm

| Mục | Nội dung |
|---|---|
| Lớp | D24CQCN01 – INT1313 03 · GV: Nguyễn Thị Tuyết Hải |
| Thành viên | Bùi Minh Khuê (N24DCAT042) · Bùi Duy Khánh (N24DCAT038) |
| Đề tài Phần 1 | Hệ thống quản lý thư viện (mượn – trả sách) |
| Chương Phần 2 | Chương 10 – Introduction to SQL Programming Techniques (Elmasri & Navathe, *Fundamentals of Database Systems*, 7th ed.) |
| GitHub | https://github.com/aikotanaka123/btap_nhom_sql |

**Phân công và tỷ lệ đóng góp** *(điền theo thực tế)*

| Thành viên | Nhiệm vụ | Đóng góp |
|---|---|---|
| Bùi Minh Khuê | … | …% |
| Bùi Duy Khánh | … | …% |

---

## 2. PHẦN 1 – THIẾT KẾ VÀ CÀI ĐẶT CSDL

### 2.1 Mô tả bài toán

Thư viện quản lý các **đầu sách** (ISBN 13 chữ số, tên, năm XB, số trang, giá bìa). Mỗi đầu sách thuộc 1 thể loại, 1 nhà xuất bản và có 1..n tác giả. Mỗi đầu sách có nhiều **bản sao** vật lý, đánh số 1, 2, 3… riêng trong đầu sách đó; mỗi bản sao có tình trạng (TOT/HONG/MAT), vị trí kệ, ngày nhập. **Độc giả** thuộc một **loại độc giả**. Loại độc giả quy định số sách tối đa, số ngày được mượn và tiền phạt mỗi ngày trễ. Mỗi lần mượn lập một **phiếu mượn** gồm nhiều bản sao; khi trả từng cuốn, hệ thống ghi ngày trả và tiền phạt.

**Quy tắc nghiệp vụ**

| # | Quy tắc | Cài bằng |
|---|---|---|
| R1 | Không cho mượn nếu thẻ bị khóa | `sp_MuonSach` (50011) |
| R2 | Không cho mượn nếu thẻ hết hạn | `sp_MuonSach` (50012) |
| R3 | Không cho mượn nếu đang nợ sách quá hạn | `sp_MuonSach` (50013) |
| R4 | Đang mượn + mượn mới ≤ số tối đa của loại độc giả | `sp_MuonSach` (50016) |
| R5 | Một bản sao chỉ nằm trong tối đa 1 lượt mượn chưa trả | chỉ mục UNIQUE có lọc `UX_CTM_DangMuon` + thủ tục |
| R6 | Chỉ cho mượn bản sao TOT và đang rảnh | `sp_MuonSach` (50017) |
| R7 | Hạn trả = ngày mượn + số ngày theo loại độc giả, chốt lúc mượn | `sp_MuonSach` |
| R8 | Phạt = số ngày trễ × mức phạt; mất đền 100% giá bìa, hỏng 50% | `sp_TraSach` |
| R9 | Ngày trả không trước ngày mượn; không trả 1 cuốn 2 lần | `sp_TraSach` (50023, 50022) |
| R10 | Quá hạn > N ngày thì khóa thẻ; chỉ mở khóa khi hết nợ | `sp_KhoaTheQuaHan` (cursor) + `sp_MoKhoaThe` (50042) |

### 2.2 Sơ đồ ERD (ký hiệu Chen)

[ẢNH: diagrams/ERD_ThuVien.png]

- **Thực thể mạnh:** LOAI_DOC_GIA, DOC_GIA, PHIEU_MUON, DAU_SACH, TAC_GIA, NHA_XUAT_BAN, THE_LOAI.
- **Thực thể yếu:** BAN_SAO, có khóa bộ phận SoBanSao, phụ thuộc DAU_SACH qua liên kết định danh CÓ_BẢN_SAO (tham gia toàn bộ).
- **Thuộc tính dẫn xuất:** DOC_GIA.SoSachDangMuon, BAN_SAO.TrangThai (đang mượn/sẵn sàng).
- **Liên kết:** THUỘC_LOẠI (1:N), LẬP (1:N), MƯỢN (M:N, thuộc tính NgayTra, TienPhat), CÓ_BẢN_SAO (1:N, định danh), VIẾT (M:N), XUẤT_BẢN (1:N), THUỘC_TL (1:N).

### 2.3 Chuyển ERD sang mô hình quan hệ

| Bước (chương 9) | Áp dụng |
|---|---|
| 1. Thực thể mạnh | Mỗi thực thể → 1 quan hệ: LoaiDocGia, DocGia, PhieuMuon, DauSach, TacGia, NhaXuatBan, TheLoai |
| 2. Thực thể yếu | BanSao(**ISBN**, **SoBanSao**, …): PK = khóa của thực thể chủ + khóa bộ phận; ISBN là FK → DauSach |
| 4. Liên kết 1:N | Đặt FK ở phía N: DocGia.MaLoai, PhieuMuon.MaDG, DauSach.MaTL, DauSach.MaNXB |
| 5. Liên kết M:N | DauSach_TacGia(**ISBN**, **MaTG**); ChiTietMuon(**MaPhieu**, **ISBN**, **SoBanSao**, NgayTra, TienPhat) với FK kép (ISBN, SoBanSao) → BanSao |
| Thuộc tính dẫn xuất | Không lưu, tính bằng hàm `fn_SoSachDangMuon`, `fn_TraCuuBanSao` |

**Lược đồ quan hệ** (gạch chân = PK, *nghiêng* = FK):

- TheLoai(<u>MaTL</u>, TenTL)
- TacGia(<u>MaTG</u>, TenTG, QuocTich)
- NhaXuatBan(<u>MaNXB</u>, TenNXB, DiaChi)
- DauSach(<u>ISBN</u>, TenSach, *MaTL*, *MaNXB*, NamXB, SoTrang, GiaBia)
- DauSach_TacGia(<u>*ISBN*</u>, <u>*MaTG*</u>)
- BanSao(<u>*ISBN*</u>, <u>SoBanSao</u>, TinhTrang, ViTriKe, NgayNhap)
- LoaiDocGia(<u>MaLoai</u>, TenLoai, SoSachToiDa, SoNgayMuon, PhatMoiNgay)
- DocGia(<u>MaDG</u>, HoTen, *MaLoai*, Email, SoDienThoai, NgayHetHanThe, TrangThaiThe)
- PhieuMuon(<u>MaPhieu</u>, *MaDG*, NgayMuon, HanTra)
- ChiTietMuon(<u>*MaPhieu*</u>, <u>*ISBN*</u>, <u>*SoBanSao*</u>, NgayTra, TienPhat)

[ẢNH: diagrams/MoHinhQuanHe_ThuVien.png]

### 2.4 Cài đặt trên SQL Server (trích `01_schema.sql`)

CSDL `QLThuVien`, collation `Vietnamese_CI_AS`. Mọi ràng buộc đều được đặt tên (`PK_`, `FK_`, `UQ_`, `CK_`, `DF_`). Script tự xóa CSDL cũ nên chạy lại được nhiều lần.

```sql
CREATE TABLE dbo.ChiTietMuon (
    MaPhieu  int           NOT NULL,
    ISBN     varchar(13)   NOT NULL,
    SoBanSao smallint      NOT NULL,
    NgayTra  date          NULL,
    TienPhat decimal(10,0) NULL,
    CONSTRAINT PK_ChiTietMuon PRIMARY KEY (MaPhieu, ISBN, SoBanSao),
    CONSTRAINT FK_CTM_PhieuMuon FOREIGN KEY (MaPhieu) REFERENCES dbo.PhieuMuon(MaPhieu),
    CONSTRAINT FK_CTM_BanSao    FOREIGN KEY (ISBN, SoBanSao) REFERENCES dbo.BanSao(ISBN, SoBanSao),
    CONSTRAINT CK_CTM_TienPhat  CHECK (TienPhat IS NULL OR TienPhat >= 0)
);

-- R5: một bản sao chỉ nằm trong tối đa 1 lượt mượn CHƯA TRẢ
CREATE UNIQUE NONCLUSTERED INDEX UX_CTM_DangMuon
    ON dbo.ChiTietMuon (ISBN, SoBanSao) WHERE NgayTra IS NULL;
```

Ràng buộc CHECK tiêu biểu: `CK_DauSach_ISBN CHECK (LEN(ISBN) = 13 AND ISBN NOT LIKE '%[^0-9]%')`, `CK_PhieuMuon_HanTra CHECK (HanTra > NgayMuon)`, `CK_BanSao_TinhTrang CHECK (TinhTrang IN ('TOT','HONG','MAT'))`.

### 2.5 Chuẩn hóa

**a) Dạng chưa chuẩn hóa.** Một "phiếu mượn" giấy có dạng:

`PHIEU(MaPhieu, NgayMuon, HanTra, MaDG, HoTen, LoaiDG, SoSachToiDa, SoNgayMuon, PhatMoiNgay, {ISBN, TenSach, TacGia{…}, TheLoai, NXB, SoBanSao, ViTriKe, NgayTra, TienPhat})`

- **Nhóm lặp:** danh sách các cuốn trong một phiếu `{ISBN, …, TienPhat}`.
- **Thuộc tính đa trị:** TacGia (một sách có nhiều tác giả).
- **Dư thừa:** HoTen và quy định của loại độc giả lặp lại ở mọi phiếu của cùng độc giả; TenSach, TheLoai, NXB lặp lại ở mọi lần mượn cùng đầu sách.
- **Dị thường thêm:** không thể thêm đầu sách mới hoặc độc giả mới khi chưa có phiếu mượn.
- **Dị thường xóa:** xóa phiếu mượn duy nhất của một sách thì mất luôn thông tin về sách đó.
- **Dị thường sửa:** đổi mức phạt của loại "Sinh viên" phải sửa ở hàng loạt phiếu, sót một chỗ là dữ liệu mâu thuẫn.

**b) 1NF.** Bỏ nhóm lặp: mỗi dòng ứng với 1 cuốn trong 1 phiếu. Tách tác giả ra quan hệ riêng.
`R1(MaPhieu, ISBN, SoBanSao, NgayMuon, HanTra, MaDG, HoTen, MaLoai, TenLoai, SoSachToiDa, SoNgayMuon, PhatMoiNgay, TenSach, MaTL, TenTL, MaNXB, TenNXB, ViTriKe, NgayTra, TienPhat)`, khóa (MaPhieu, ISBN, SoBanSao).
`R_TG(ISBN, MaTG, TenTG)`.

**c) 2NF.** Loại các phụ thuộc bộ phận vào khóa (MaPhieu, ISBN, SoBanSao):

- `MaPhieu → NgayMuon, HanTra, MaDG, HoTen, MaLoai, …` ⇒ tách PHIEU(MaPhieu, NgayMuon, HanTra, MaDG, HoTen, MaLoai, …)
- `ISBN → TenSach, MaTL, TenTL, MaNXB, TenNXB, …` ⇒ tách SACH(ISBN, TenSach, MaTL, TenTL, MaNXB, TenNXB, …)
- `(ISBN, SoBanSao) → ViTriKe` ⇒ tách BANSAO(ISBN, SoBanSao, ViTriKe, …)
- Còn lại: ChiTietMuon(MaPhieu, ISBN, SoBanSao, NgayTra, TienPhat).
- Tương tự với R_TG: `MaTG → TenTG` ⇒ TacGia(MaTG, TenTG), DauSach_TacGia(ISBN, MaTG).

**d) 3NF.** Loại các phụ thuộc bắc cầu:

- `MaPhieu → MaDG → HoTen, MaLoai` và `MaLoai → SoSachToiDa, SoNgayMuon, PhatMoiNgay` ⇒ PhieuMuon(MaPhieu, MaDG, NgayMuon, HanTra), DocGia(MaDG, HoTen, MaLoai, …), LoaiDocGia(MaLoai, …).
- `ISBN → MaTL → TenTL` ⇒ TheLoai(MaTL, TenTL).
- `ISBN → MaNXB → TenNXB` ⇒ NhaXuatBan(MaNXB, TenNXB, DiaChi).

**e) BCNF.** Tập phụ thuộc hàm của các quan hệ cuối cùng:

| Quan hệ | Phụ thuộc hàm | Vế trái là siêu khóa? |
|---|---|---|
| TheLoai | MaTL → TenTL; TenTL → MaTL | ✔ (cả hai là khóa) |
| TacGia | MaTG → TenTG, QuocTich | ✔ |
| NhaXuatBan | MaNXB → TenNXB, DiaChi; TenNXB → MaNXB | ✔ |
| DauSach | ISBN → TenSach, MaTL, MaNXB, NamXB, SoTrang, GiaBia | ✔ |
| DauSach_TacGia | (không có PTH không hiển nhiên) | ✔ |
| BanSao | (ISBN, SoBanSao) → TinhTrang, ViTriKe, NgayNhap | ✔ |
| LoaiDocGia | MaLoai → …; TenLoai → MaLoai | ✔ |
| DocGia | MaDG → HoTen, MaLoai, Email, SoDienThoai, NgayHetHanThe, TrangThaiThe | ✔ |
| PhieuMuon | MaPhieu → MaDG, NgayMuon, HanTra | ✔ |
| ChiTietMuon | (MaPhieu, ISBN, SoBanSao) → NgayTra, TienPhat | ✔ |

Vế trái của mọi phụ thuộc hàm đều là siêu khóa, nên mọi quan hệ đều đạt **BCNF**.

**f) Ba quyết định thiết kế**

1. **`HanTra` và `TienPhat` có lưu.** Đây là giá trị lịch sử, được chốt tại thời điểm mượn/trả. Quy định của loại độc giả có thể đổi về sau, nên `HanTra` **không** phụ thuộc hàm vào (NgayMuon, MaLoai) theo nghĩa dữ liệu. Vì vậy lưu chúng không vi phạm 3NF.
2. **Trạng thái "đang mượn" của bản sao không lưu.** Nó được suy ra từ ChiTietMuon (`NgayTra IS NULL`), tránh dư thừa và mâu thuẫn giữa hai nơi.
3. **Chỉ mục UNIQUE có lọc** `UX_CTM_DangMuon(ISBN, SoBanSao) WHERE NgayTra IS NULL` cài được R5 ("tối đa 1 lượt mượn chưa trả"). Khóa chính thông thường không làm được điều này, vì một bản sao được mượn nhiều lần trong lịch sử.

### 2.6 Dữ liệu mẫu (`03_data.sql`)

6 thể loại, 5 NXB, 9 tác giả, 10 đầu sách, 23 bản sao (1 đầu sách chỉ có 1 bản, 1 bản HONG), 3 loại độc giả (SV 5 cuốn/14 ngày/2.000đ; GV 10/30/1.000đ; Cao học 7/21/1.500đ), 8 độc giả. Bản sao, phiếu mượn và trả sách đều được tạo **qua thủ tục**; mọi ngày tính lùi từ ngày chạy.

| Độc giả | Tình huống |
|---|---|
| SV An | đang mượn 3 cuốn, 2 cuốn quá hạn 6 ngày |
| SV Bình | đang mượn "Nhà giả kim" (chỉ có 1 bản → hết bản) |
| SV Cường | đã trả 2 cuốn, 1 cuốn trễ 3 ngày (phạt 6.000đ) |
| SV Duy | thẻ hết hạn |
| SV Em | đang mượn 2 cuốn quá hạn 26 ngày |
| GV Gia | đang mượn 3 cuốn còn hạn, đã mượn đủ 2 sách của Robert C. Martin |
| GV Hân | đã trả đúng hạn |
| Cao học Khoa | chưa mượn lần nào |

[ẢNH: demo/18_ssms_dem_so_dong_cac_bang.png – Số dòng từng bảng sau khi chạy 03_data.sql]

### 2.7 Truy vấn (`04_queries.sql`)

| # | Nội dung | Kỹ thuật |
|---|---|---|
| Q1 | Sách đang được mượn và hạn trả | JOIN nhiều bảng + hàm |
| Q2 | Số lượt mượn theo thể loại (kể cả 0 lượt) | LEFT JOIN, GROUP BY |
| Q3 | Đầu sách có ≥ 2 tác giả | HAVING, STRING_AGG |
| Q4 | Độc giả chưa từng mượn | NOT EXISTS |
| Q5 | Độc giả nợ quá hạn + phạt tạm tính | GROUP BY + hàm |
| Q6 | Độc giả đã mượn tất cả sách của một tác giả | Phép chia (NOT EXISTS lồng) |
| Q7 | Top 3 sách được mượn nhiều nhất | TOP … WITH TIES |
| Q8 | Tiền phạt đã thu theo loại độc giả | LEFT JOIN nhiều bảng |
| Q9 | Đầu sách không còn bản sẵn sàng | NOT EXISTS + hàm trả về bảng |
| Q10 | Sách có lượt mượn > trung bình | CTE + truy vấn con |
| Q11 | Lịch sử mượn trả | VIEW `vw_LichSuMuon` |

Ví dụ **Q6 – phép chia** ("không tồn tại sách nào của tác giả mà độc giả chưa mượn"):

```sql
SELECT dg.MaDG, dg.HoTen
FROM dbo.DocGia dg
WHERE NOT EXISTS (
        SELECT 1 FROM dbo.DauSach_TacGia dt
        WHERE dt.MaTG = @MaTG
          AND NOT EXISTS (SELECT 1 FROM dbo.PhieuMuon pm
                          JOIN dbo.ChiTietMuon ct ON ct.MaPhieu = pm.MaPhieu
                          WHERE pm.MaDG = dg.MaDG AND ct.ISBN = dt.ISBN));
```

Kết quả với dữ liệu mẫu: Q4 → Duy, Khoa; Q5 → Em (104.000đ), An (24.000đ); Q6 → Gia; Q9 → Nhà giả kim.

[ẢNH: demo/19_ssms_Q1_Q3.png – Kết quả Q1–Q3]

[ẢNH: demo/20_ssms_Q4_Q6.png – Kết quả Q4–Q6 (Q6: phép chia)]

[ẢNH: demo/21_ssms_Q7_Q9.png – Kết quả Q7–Q9]

[ẢNH: demo/22_ssms_Q10_Q11.png – Kết quả Q10–Q11]

---

## 3. PHẦN 2 – CHƯƠNG 10: INTRODUCTION TO SQL PROGRAMMING TECHNIQUES

### 3.1 Tóm tắt lý thuyết

**10.1.1 – Ba cách tiếp cận lập trình CSDL**

1. **Nhúng SQL** (*embedded SQL*): viết lệnh SQL ngay trong chương trình C/COBOL/Java, có tiền tố `EXEC SQL`. Một **bộ tiền biên dịch** (precompiler) thay các lệnh này bằng lời gọi hàm của DBMS. Biến thể động của cách này là **dynamic SQL**.
2. **Thư viện hàm/lớp** (*API*): chương trình gọi hàm thư viện và truyền câu SQL dưới dạng chuỗi, ví dụ SQL/CLI, ODBC, JDBC.
3. **Ngôn ngữ lập trình CSDL**: một ngôn ngữ được thiết kế riêng cho CSDL, như SQL/PSM, Oracle PL/SQL, T-SQL.

**10.1.2 – Impedance mismatch** (độ lệch trở kháng) gồm hai mặt:
(a) hệ kiểu của SQL và của ngôn ngữ chủ khác nhau, nên phải ánh xạ kiểu;
(b) SQL trả về một **tập** bộ, còn ngôn ngữ chủ xử lý **từng biến**, nên cần **cursor/iterator** để duyệt từng bộ.

**10.1.3 – Trình tự tương tác:** mở kết nối (CONNECT) → gửi lệnh, nhận kết quả → đóng kết nối (DISCONNECT).

**10.2.1 – Host variable và lấy một bộ.** Biến chủ được khai báo trong `BEGIN/END DECLARE SECTION` và dùng trong SQL với dấu `:`. `SELECT … INTO :v1, :v2` lấy đúng **một** bộ. Sau mỗi lệnh, chương trình kiểm tra **SQLCODE**: 0 là thành công, 100 là không còn/không có dữ liệu, < 0 là lỗi. **SQLSTATE** là mã chuẩn gồm 5 ký tự.

**10.2.2 – Cursor.** Trình tự `DECLARE c CURSOR FOR <query>` → `OPEN c` → lặp `FETCH c INTO …` cho đến khi SQLCODE ≠ 0 → `CLOSE c`. Khai báo `FOR UPDATE OF <cột>` cho phép `UPDATE … WHERE CURRENT OF c`. Cursor `SCROLL` hỗ trợ `FETCH NEXT / PRIOR / FIRST / LAST / ABSOLUTE i / RELATIVE i`.

**10.2.3 – Dynamic SQL.** Câu lệnh được dựng lúc chạy (dưới dạng chuỗi), sau đó `PREPARE` rồi `EXECUTE`, hoặc dùng `EXECUTE IMMEDIATE`. Khó khăn: với truy vấn, chương trình không biết trước số cột và kiểu của kết quả.

**10.2.4–10.2.5 – SQLJ.** Đây là SQL nhúng trong Java: `#sql { … }`. Kết quả được duyệt bằng **iterator**: *named iterator* (truy cập theo tên cột) và *positional iterator* (`FETCH … INTO` theo vị trí).

**10.3.1 – SQL/CLI** (nền tảng của ODBC) làm việc qua các **handle**: môi trường (environment), kết nối (connection), câu lệnh (statement), mô tả (description). Câu lệnh được `SQLPrepare` → `SQLExecute` → `SQLBindCol` → `SQLFetch`.

**10.3.2 – JDBC.** `DriverManager.getConnection` → `Connection` → `PreparedStatement` (tham số `?`) → `ResultSet` (duyệt bằng `next()`). `CallableStatement` dùng để gọi thủ tục lưu trữ, có `registerOutParameter`.

**10.4.1 – Stored procedure/function** là module chương trình lưu và chạy tại server. Lợi ích: dùng chung cho nhiều ứng dụng, giảm truyền dữ liệu qua mạng, kiểm soát ràng buộc phức tạp, tăng mô hình hóa. Tham số có thể là `IN / OUT / INOUT`; gọi bằng `CALL`.

**10.4.2 – SQL/PSM** cung cấp cấu trúc điều khiển: `IF … THEN … ELSEIF … ELSE … END IF`, `WHILE … DO … END WHILE`, `REPEAT … UNTIL … END REPEAT`, `FOR … DO … END FOR`. Ví dụ trong sách: hàm `Dept_size`.

**10.5 – So sánh ba cách tiếp cận**

| Tiêu chí | Nhúng SQL (tĩnh) | Thư viện hàm (JDBC/ODBC) | Ngôn ngữ CSDL (PSM/T-SQL) |
|---|---|---|---|
| Kiểm tra cú pháp/ngữ nghĩa | lúc tiền biên dịch | lúc chạy | lúc tạo đối tượng |
| Linh hoạt (câu lệnh lúc chạy) | thấp (trừ dynamic SQL) | cao | trung bình (có SQL động) |
| Impedance mismatch | có | có | không (cùng hệ kiểu với SQL) |
| Độ dễ viết | trung bình | dài dòng hơn, cần quản lý tài nguyên | dễ với logic gần dữ liệu |
| Khả năng chuyển DBMS | tốt (theo chuẩn) | tốt (driver) | kém (mỗi DBMS một ngôn ngữ) |

### 3.2 Bảng đối chiếu: sách ↔ SQL Server/Java ↔ đề tài

SQL Server **không hỗ trợ** Embedded SQL kiểu C (`EXEC SQL`) và SQLJ. Vì vậy nhóm minh họa *bản chất* các kỹ thuật này bằng T-SQL và JDBC:

| Khái niệm trong sách | Cách làm trong SQL Server / Java | Đối tượng trong đề tài |
|---|---|---|
| Host variable `:var`, DECLARE SECTION | biến cục bộ `DECLARE @var` | mọi thủ tục |
| `SELECT … INTO :v` (1 bộ) | `SELECT @v = cột …` | `sp_MuonSach`, `sp_TraSach` |
| SQLCODE = 100 | `@@ROWCOUNT = 0` | `sp_MuonSach` (50010), `sp_TraSach` (50022) |
| SQLCODE < 0, SQLSTATE | `TRY…CATCH`, `ERROR_NUMBER()`, `THROW 50xxx` | mọi thủ tục ghi dữ liệu |
| Cursor DECLARE/OPEN/FETCH/CLOSE | `DECLARE … CURSOR`, `@@FETCH_STATUS` | `sp_BaoCaoQuaHan` |
| `FOR UPDATE OF` + `WHERE CURRENT OF` | giữ nguyên cú pháp | `sp_KhoaTheQuaHan` |
| PREPARE/EXECUTE USING | `sp_executesql` có tham số | `sp_TimSach` |
| EXECUTE IMMEDIATE | `EXEC(@sql)` (chỉ phân tích, **không** dùng) | mục 3.4 |
| SQLJ iterator / ResultSet | `ResultSet.next()` trong JDBC | GUI `Db.toModel` |
| Không biết trước cột (dynamic SQL) | `ResultSetMetaData` | GUI tab Báo cáo thống kê |
| SQL/CLI handle | `Connection` / `Statement` của JDBC (ODBC tương ứng) | GUI `Db` |
| CALL procedure, tham số OUT | `CallableStatement {call …}`, `registerOutParameter` | GUI tab Mượn – trả sách |
| Stored function | `CREATE FUNCTION` (scalar, inline TVF) | `fn_SoNgayQuaHan`, `fn_SoSachDangMuon`, `fn_TraCuuBanSao` |
| SQL/PSM IF/ELSEIF | `IF … ELSE IF …` | `fn_XepHangDocGia` (khuôn `Dept_size`) |
| SQL/PSM WHILE | `WHILE … BEGIN … END` | `sp_ThemBanSao` |

### 3.3 Các đối tượng SQL đã cài (`02_chuong10.sql`)

**a) `fn_XepHangDocGia` – SQL/PSM IF/ELSEIF (10.4.2), theo khuôn `Dept_size`**

```sql
DECLARE @SoLuot int;                -- ~ DECLARE No_of_emps INTEGER;
SELECT @SoLuot = COUNT(*) FROM …    -- ~ SELECT COUNT(*) INTO No_of_emps …
IF @SoLuot >= 3        SET @XepHang = N'Mọt sách';
ELSE IF @SoLuot = 2    SET @XepHang = N'Chăm chỉ';
ELSE IF @SoLuot = 1    SET @XepHang = N'Thỉnh thoảng';
ELSE                   SET @XepHang = N'Chưa mượn';
RETURN @XepHang;
```
Kết quả demo 1: đủ 4 mức (An, Gia: Mọt sách; Cường, Em: Chăm chỉ; Bình, Hân: Thỉnh thoảng; Duy, Khoa: Chưa mượn).

[ẢNH: demo/11_ssms_demo1_xep_hang_doc_gia.png – Demo 1 trên SSMS: xếp hạng độc giả bằng IF/ELSE IF]

**b) `sp_MuonSach` – host variable, SELECT INTO, SQLCODE (10.2.1) + thủ tục có OUT (10.4.1)**

```sql
SELECT @HoTen = dg.HoTen, @TrangThai = dg.TrangThaiThe, @HetHan = dg.NgayHetHanThe,
       @SoMax = ldg.SoSachToiDa, @SoNgay = ldg.SoNgayMuon
FROM dbo.DocGia dg WITH (UPDLOCK, HOLDLOCK) JOIN dbo.LoaiDocGia ldg ON …
WHERE dg.MaDG = @MaDG;
IF @@ROWCOUNT = 0 THROW 50010, …;      -- ~ SQLCODE = 100
```
Sau đó thủ tục kiểm tra R1–R4, R6, tự chọn bản sao rảnh có số nhỏ nhất, tính `HanTra` (R7) và trả `@MaPhieu OUTPUT`. Toàn bộ chạy trong một transaction với khóa `UPDLOCK, HOLDLOCK`, để hai người không mượn cùng một bản sao. Demo 3–4: Bình mượn thành công; An → 50013, Duy → 50012, Khoa mượn sách hết bản → 50017.

[ẢNH: demo/12_ssms_demo3_4_muon_sach_va_ma_loi.png – Demo 3–4 trên SSMS: mã phiếu OUTPUT và các mã lỗi 50013, 50012, 50017]

**c) `sp_BaoCaoQuaHan` – cursor chỉ đọc (10.2.2) và impedance mismatch (10.1.2)**

`DECLARE cur_QuaHan CURSOR LOCAL FAST_FORWARD FOR …` → `OPEN` → `FETCH NEXT … INTO @…` → `WHILE @@FETCH_STATUS = 0` (~ SQLCODE = 0) → `CLOSE`/`DEALLOCATE`. Mỗi bộ được đưa vào biến để soạn một thông báo nhắc trả. Kết quả: 4 thông báo (Em ×2, An ×2) và dòng tổng 128.000đ.

[ẢNH: demo/13_ssms_demo5_cursor_nhac_tra.png – Demo 5 trên SSMS: tab Messages với 4 thông báo nhắc trả của cursor chỉ đọc]

**d) `sp_KhoaTheQuaHan` – cursor cập nhật (10.2.2), theo khuôn ví dụ E2**

```sql
DECLARE cur_DocGia CURSOR LOCAL FORWARD_ONLY FOR
    SELECT MaDG, HoTen FROM dbo.DocGia WHERE TrangThaiThe = 'HOAT_DONG'
    FOR UPDATE OF TrangThaiThe;
…
IF @MaxTre > @SoNgay
    UPDATE dbo.DocGia SET TrangThaiThe = 'KHOA' WHERE CURRENT OF cur_DocGia;
```
Demo 6: `[KHÓA] DG005 – Hoàng Thị Em: quá hạn 26 ngày`, `[NHẮC NHỞ] DG001 – Nguyễn Văn An: quá hạn 6 ngày`. Sau đó Em mượn → 50011.

[ẢNH: demo/14_ssms_demo6_cursor_khoa_the.png – Demo 6 trên SSMS: cursor FOR UPDATE khóa thẻ Em, sau đó Em mượn bị lỗi 50011]

**e) `sp_TimSach` – SQL động (10.2.3)**

Thủ tục ghép thêm mệnh đề `AND …` chỉ cho những tham số khác NULL. Giá trị luôn được truyền qua tham số `@pMau, @pMaTL, @pNamTu, @pNamDen` của `sp_executesql`. Tên cột sắp xếp không truyền được qua tham số, nên chỉ nhận từ **danh sách trắng** (`TenSach / NamXB / SoBanSan`). Câu SQL sinh ra được `PRINT` để quan sát. Demo 9: 3 bộ tham số cho ra 3 câu SQL khác nhau.

[ẢNH: demo/15_ssms_demo9_sql_dong_ket_qua.png – Demo 9 trên SSMS: 3 bảng kết quả của 3 bộ tham số]

[ẢNH: demo/16_ssms_demo9_sql_dong_messages.png – Demo 9, tab Messages: câu SQL động được PRINT, mỗi bộ tham số sinh mệnh đề WHERE / ORDER BY khác nhau]

**f) Các đối tượng còn lại**

| Đối tượng | Mục | Ghi chú |
|---|---|---|
| `fn_SoNgayQuaHan(@HanTra, @NgayTra)` | 10.4.1 | NgayTra NULL thì tính đến hôm nay; không trễ trả 0 |
| `fn_SoSachDangMuon(@MaDG)` | 10.4.1 | thuộc tính dẫn xuất |
| `fn_TraCuuBanSao(@ISBN)` | 10.4.1 | inline TVF: SAN_SANG / DANG_MUON / HONG / MAT |
| `sp_ThemBanSao` | 10.4.2 | vòng `WHILE` thêm N bản, đánh số nối tiếp (50001, 50002) |
| `sp_TraSach` | 10.4.1 | phạt R8; HONG/MAT cập nhật BanSao (50020–50023). Demo 7: An trễ 6 ngày → 12.000đ; Em mất sách → 26×2.000 + 720.000 = 772.000đ |
| `sp_MoKhoaThe` | 10.4.1 | 50040/50041/50042 |

Mọi thủ tục dùng `SET NOCOUNT ON`. Thủ tục ghi dữ liệu dùng `SET XACT_ABORT ON` + `TRY…CATCH`, gặp lỗi thì `ROLLBACK` rồi `THROW` lại.

### 3.4 Phân tích SQL injection

**Cách sai** (tương đương `EXECUTE IMMEDIATE`): ghép giá trị người dùng vào chuỗi rồi `EXEC(@sql)`. Chỉ trình bày ở đây, **không** tạo trong CSDL.

```sql
SET @sql = N'SELECT * FROM dbo.DauSach WHERE TenSach LIKE N''%' + @TuKhoa + N'%''';
EXEC (@sql);
-- @TuKhoa = '''; DROP TABLE dbo.ChiTietMuon; --'
-- → SELECT * FROM dbo.DauSach WHERE TenSach LIKE N'%'; DROP TABLE dbo.ChiTietMuon; --%'
-- → bảng ChiTietMuon bị xóa!
```

**Cách đúng** (tương đương `PREPARE … EXECUTE USING`): câu lệnh chỉ chứa **chỗ giữ tham số**, giá trị đi riêng.

```sql
SET @sql += N' AND (ds.TenSach LIKE @pMau OR …)';
EXEC sys.sp_executesql @sql, N'@pMau nvarchar(102), …', @pMau = @Mau, …;
```

Demo 10: đưa chuỗi `'; DROP TABLE dbo.ChiTietMuon; --` vào `@TuKhoa` → 0 dòng; `OBJECT_ID('dbo.ChiTietMuon')` vẫn khác NULL và số dòng không đổi. Với `@SapXep = 'TenSach; DROP TABLE …'`, giá trị nằm ngoài danh sách trắng nên thủ tục sắp xếp theo TenSach. Ở phía Java, GUI cũng chỉ dùng `PreparedStatement`/`CallableStatement` có tham số.

[ẢNH: demo/17_ssms_demo10_sql_injection.png – Demo 10 trên SSMS: chuỗi injection trả 0 dòng, ChiTietMuon vẫn còn 14 dòng trước và sau]

### 3.5 GUI Java Swing (phụ trợ)

GUI chỉ là lớp vỏ, gồm lớp `Db` (JDBC) và mỗi tab một Panel. GUI không chứa logic nghiệp vụ. Giao diện dùng từ ngữ thông thường cho người dùng phổ thông; menu **Hiển thị → Chi tiết kỹ thuật** bật thêm phần dành cho người học (câu SQL động, tên thủ tục, mã lỗi).

- **Tra cứu sách:** gọi `sp_TimSach`; ở chế độ kỹ thuật hiện câu SQL động. Các dòng PRINT đến client dưới dạng `SQLWarning`.
- **Mượn – trả sách:** chọn sách từ danh sách rồi gọi `CallableStatement {call dbo.sp_MuonSach(?, ?, ?, ?)}` với `registerOutParameter(4, INTEGER)`. Lỗi 50xxx hiện bằng hộp thoại qua `SQLException.getErrorCode()`.
- **Nhắc trả & khóa thẻ (cursor):** nút Lập danh sách nhắc trả, Khóa thẻ, Mở khóa; khung thông báo hiện các dòng PRINT.
- **Báo cáo thống kê:** Q1–Q11, bảng kết quả dựng bằng `ResultSetMetaData` (không biết trước cột, đúng vấn đề của 10.2.3). Các câu Q1–Q11 được đọc lại từ `database/04_queries.sql` mỗi lần mở tab.
- **Cài đặt kết nối:** ứng dụng tự kết nối `localhost:1433` bằng tài khoản Windows (không được thì thử `localhost\SQLEXPRESS`), tự tạo CSDL và dữ liệu mẫu từ các file `database/01 → 04` nếu máy chủ chưa có `QLThuVien`. Nếu SQL Server trên máy chưa bật TCP/IP (driver JDBC chỉ kết nối qua TCP/IP), ứng dụng phát hiện và đề nghị tự bật TCP/IP cổng 1433 (cần người dùng cấp quyền quản trị).

**Đóng gói:** toàn bộ ứng dụng kèm Java runtime nằm trong một file `run.exe`, nên máy chấm bài không cần cài Java. Ứng dụng ưu tiên đọc các file SQL trong thư mục `database/` bên cạnh, nên sửa SQL không cần build lại exe.

[ẢNH: demo/02_tra_cuu_sql_dong_chi_tiet_ky_thuat.png – Tra cứu sách, hiện câu SQL động của `sp_TimSach`]

[ẢNH: demo/05_muon_sach_thanh_cong.png – Mượn sách qua `CallableStatement`, nhận mã phiếu từ tham số OUT]

[ẢNH: demo/07_nhac_tra_va_khoa_the_cursor.png – Nhắc trả & khóa thẻ bằng cursor, khung thông báo hiện các dòng PRINT]

[ẢNH: demo/08_bao_cao_Q5_no_qua_han.png – Báo cáo Q5, bảng dựng bằng `ResultSetMetaData`]

---

## 4. Kết luận

Nhóm đã thiết kế CSDL thư viện từ ERD đến BCNF và cài đặt trên SQL Server với đầy đủ ràng buộc có tên. Ràng buộc R5 được cài bằng chỉ mục UNIQUE có lọc. Ở Phần 2, nhóm minh họa các kỹ thuật chương 10 (host variable, SQLCODE, cursor chỉ đọc/cập nhật, SQL động có tham số, stored procedure/function, SQL/PSM) bằng T-SQL. Phía ứng dụng, JDBC thể hiện cách tiếp cận "thư viện hàm" và cách giải quyết impedance mismatch. Qua bài, nhóm thấy rõ ba điều: đặt nghiệp vụ trong CSDL giúp mọi ứng dụng tuân thủ cùng một bộ quy tắc; transaction giữ dữ liệu nhất quán; tham số hóa câu lệnh là cách căn bản để chống SQL injection.

## 5. Tài liệu tham khảo

1. R. Elmasri, S. B. Navathe, *Fundamentals of Database Systems*, 7th ed., Pearson, 2016 – Chương 9, 10, 14, 15.
2. Microsoft Learn – Transact-SQL reference: `DECLARE CURSOR`, `sp_executesql`, `THROW`, Filtered indexes.
3. Microsoft JDBC Driver for SQL Server – documentation.
