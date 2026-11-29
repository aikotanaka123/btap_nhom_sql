/* =====================================================================
   03_data.sql – Dữ liệu mẫu cho QLThuVien
   Chạy SAU 02_chuong10.sql: bản sao, phiếu mượn, trả sách đều tạo QUA THỦ TỤC
   (cũng là cách chứng minh thủ tục chạy đúng).
   Mọi ngày tháng tính lùi từ @T = hôm nay → lúc demo luôn có sách quá hạn.
   Phiếu mượn nạp THEO THỨ TỰ THỜI GIAN để kiểm tra R3 không chặn nhầm.
   ===================================================================== */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE QLThuVien;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

/* ---------- Danh mục ---------- */
INSERT dbo.TheLoai (MaTL, TenTL) VALUES
 ('CNTT', N'Công nghệ thông tin'),
 ('VH',   N'Văn học'),
 ('KN',   N'Kỹ năng sống'),
 ('KH',   N'Khoa học – Lịch sử'),
 ('KT',   N'Kinh tế'),
 ('NN',   N'Ngoại ngữ');

INSERT dbo.NhaXuatBan (MaNXB, TenNXB, DiaChi) VALUES
 ('PE',   N'Pearson',                   N'London, Anh'),
 ('MGH',  N'McGraw-Hill',               N'New York, Mỹ'),
 ('TRE',  N'NXB Trẻ',                   N'161B Lý Chính Thắng, Q.3, TP.HCM'),
 ('TH',   N'NXB Tổng hợp TP.HCM',       N'62 Nguyễn Thị Minh Khai, Q.1, TP.HCM'),
 ('TG',   N'NXB Thế Giới',              N'46 Trần Hưng Đạo, Hà Nội');

INSERT dbo.TacGia (MaTG, TenTG, QuocTich) VALUES
 ('TG01', N'Ramez Elmasri',        N'Mỹ'),
 ('TG02', N'Shamkant B. Navathe',  N'Mỹ'),
 ('TG03', N'Abraham Silberschatz', N'Mỹ'),
 ('TG04', N'Henry F. Korth',       N'Mỹ'),
 ('TG05', N'Robert C. Martin',     N'Mỹ'),
 ('TG06', N'Nguyễn Nhật Ánh',      N'Việt Nam'),
 ('TG07', N'Dale Carnegie',        N'Mỹ'),
 ('TG08', N'Paulo Coelho',         N'Brazil'),
 ('TG09', N'Yuval Noah Harari',    N'Israel');

/* ---------- Đầu sách ---------- */
INSERT dbo.DauSach (ISBN, TenSach, MaTL, MaNXB, NamXB, SoTrang, GiaBia) VALUES
 ('9786040000001', N'Fundamentals of Database Systems',  'CNTT', 'PE',  2016, 1280, 650000),
 ('9786040000002', N'Database System Concepts',          'CNTT', 'MGH', 2019, 1376, 720000),
 ('9786040000003', N'Clean Code',                        'CNTT', 'PE',  2008,  464, 320000),
 ('9786040000004', N'Clean Architecture',                'CNTT', 'PE',  2017,  432, 350000),
 ('9786040000005', N'Mắt biếc',                          'VH',   'TRE', 2019,  300,  110000),
 ('9786040000006', N'Cho tôi xin một vé đi tuổi thơ',    'VH',   'TRE', 2018,  220,   85000),
 ('9786040000007', N'Đắc nhân tâm',                      'KN',   'TH',  2016,  320,   88000),
 ('9786040000008', N'Nhà giả kim',                       'VH',   'TG',  2020,  228,   79000),
 ('9786040000009', N'Sapiens: Lược sử loài người',       'KH',   'TG',  2018,  560,  250000),
 ('9786040000010', N'Homo Deus: Lược sử tương lai',      'KH',   'TG',  2019,  520,  240000);

INSERT dbo.DauSach_TacGia (ISBN, MaTG) VALUES
 ('9786040000001', 'TG01'), ('9786040000001', 'TG02'),          -- sách nhiều tác giả
 ('9786040000002', 'TG03'), ('9786040000002', 'TG04'),
 ('9786040000003', 'TG05'), ('9786040000004', 'TG05'),          -- 2 sách cùng tác giả (phép chia)
 ('9786040000005', 'TG06'), ('9786040000006', 'TG06'),
 ('9786040000007', 'TG07'),
 ('9786040000008', 'TG08'),
 ('9786040000009', 'TG09'), ('9786040000010', 'TG09');

/* ---------- Bản sao: tạo qua sp_ThemBanSao (vòng lặp WHILE) – tổng 23 bản ---------- */
EXEC dbo.sp_ThemBanSao '9786040000001', 3, 'A1-01';
EXEC dbo.sp_ThemBanSao '9786040000002', 2, 'A1-02';
EXEC dbo.sp_ThemBanSao '9786040000003', 4, 'A1-03';
EXEC dbo.sp_ThemBanSao '9786040000004', 2, 'A1-04';
EXEC dbo.sp_ThemBanSao '9786040000005', 2, 'B2-01';
EXEC dbo.sp_ThemBanSao '9786040000006', 2, 'B2-02';
EXEC dbo.sp_ThemBanSao '9786040000007', 3, 'C3-01';
EXEC dbo.sp_ThemBanSao '9786040000008', 1, 'B2-03';   -- đầu sách chỉ có 1 bản
EXEC dbo.sp_ThemBanSao '9786040000009', 2, 'D4-01';
EXEC dbo.sp_ThemBanSao '9786040000010', 2, 'D4-02';

-- 1 bản tình trạng HONG (không được cho mượn – R6)
UPDATE dbo.BanSao SET TinhTrang = 'HONG' WHERE ISBN = '9786040000003' AND SoBanSao = 4;

/* ---------- Độc giả ---------- */
INSERT dbo.LoaiDocGia (MaLoai, TenLoai, SoSachToiDa, SoNgayMuon, PhatMoiNgay) VALUES
 ('SV', N'Sinh viên',  5, 14, 2000),
 ('GV', N'Giảng viên', 10, 30, 1000),
 ('CH', N'Cao học',    7, 21, 1500);

DECLARE @T date = CAST(GETDATE() AS date);

INSERT dbo.DocGia (MaDG, HoTen, MaLoai, Email, SoDienThoai, NgayHetHanThe) VALUES
 ('DG001', N'Nguyễn Văn An',    'SV', 'an.nv@student.example.edu',     '0901000001', DATEADD(YEAR, 1, @T)),
 ('DG002', N'Trần Thị Bình',    'SV', 'binh.tt@student.example.edu',   '0901000002', DATEADD(YEAR, 1, @T)),
 ('DG003', N'Lê Văn Cường',     'SV', 'cuong.lv@student.example.edu',  '0901000003', DATEADD(YEAR, 1, @T)),
 ('DG004', N'Phạm Minh Duy',    'SV', 'duy.pm@student.example.edu',    '0901000004', DATEADD(DAY, -10, @T)), -- thẻ hết hạn
 ('DG005', N'Hoàng Thị Em',     'SV', 'em.ht@student.example.edu',     '0901000005', DATEADD(YEAR, 1, @T)),
 ('DG006', N'Vũ Văn Gia',       'GV', 'gia.vv@example.edu',            '0901000006', DATEADD(YEAR, 2, @T)),
 ('DG007', N'Đỗ Ngọc Hân',      'GV', 'han.dn@example.edu',            '0901000007', DATEADD(YEAR, 2, @T)),
 ('DG008', N'Bùi Đăng Khoa',    'CH', 'khoa.bd@student.example.edu',   '0901000008', DATEADD(YEAR, 1, @T));

/* ---------- Mượn – trả: qua sp_MuonSach / sp_TraSach, theo thứ tự thời gian ---------- */
DECLARE @d date, @P int, @Phat decimal(10,0);
DECLARE @P_Han int, @P_Cuong int, @P_Em int, @P_Gia int, @P_An1 int, @P_An2 int, @P_Binh int;

-- T-60: GV Hân mượn Đắc nhân tâm (hạn T-30)
SET @d = DATEADD(DAY, -60, @T);
EXEC dbo.sp_MuonSach 'DG007', '9786040000007', @d, @P_Han OUTPUT;

-- T-50: SV Cường mượn Mắt biếc + Sapiens (hạn T-36)
SET @d = DATEADD(DAY, -50, @T);
EXEC dbo.sp_MuonSach 'DG003', '9786040000005,9786040000009', @d, @P_Cuong OUTPUT;

-- T-45: Hân trả ĐÚNG HẠN
SET @d = DATEADD(DAY, -45, @T);
EXEC dbo.sp_TraSach @P_Han, '9786040000007', @d, 'TOT', @Phat OUTPUT;

-- T-40: Cường trả Mắt biếc đúng hạn
SET @d = DATEADD(DAY, -40, @T);
EXEC dbo.sp_TraSach @P_Cuong, '9786040000005', @d, 'TOT', @Phat OUTPUT;

-- T-40: SV Em mượn Database System Concepts + Đắc nhân tâm (hạn T-26 → quá hạn 26 ngày > 20)
EXEC dbo.sp_MuonSach 'DG005', '9786040000002,9786040000007', @d, @P_Em OUTPUT;

-- T-33: Cường trả Sapiens TRỄ 3 ngày → phạt 3 × 2.000 = 6.000đ
SET @d = DATEADD(DAY, -33, @T);
EXEC dbo.sp_TraSach @P_Cuong, '9786040000009', @d, 'TOT', @Phat OUTPUT;

-- T-25: GV Gia mượn đủ 2 sách của Robert C. Martin + Fundamentals (hạn T+5, còn hạn)
SET @d = DATEADD(DAY, -25, @T);
EXEC dbo.sp_MuonSach 'DG006', '9786040000003,9786040000004,9786040000001', @d, @P_Gia OUTPUT;

-- T-20: SV An mượn Fundamentals + Clean Code (hạn T-6 → quá hạn ~6 ngày)
SET @d = DATEADD(DAY, -20, @T);
EXEC dbo.sp_MuonSach 'DG001', '9786040000001,9786040000003', @d, @P_An1 OUTPUT;

-- T-10: An mượn thêm Cho tôi xin một vé đi tuổi thơ (hạn T+4, còn hạn) – lúc này chưa nợ quá hạn
SET @d = DATEADD(DAY, -10, @T);
EXEC dbo.sp_MuonSach 'DG001', '9786040000006', @d, @P_An2 OUTPUT;

-- T-3: SV Bình mượn Nhà giả kim (đầu sách chỉ có 1 bản → hết bản)
SET @d = DATEADD(DAY, -3, @T);
EXEC dbo.sp_MuonSach 'DG002', '9786040000008', @d, @P_Binh OUTPUT;

-- Duy (thẻ hết hạn) và Khoa (cao học) chưa mượn lần nào.
GO

/* ---------- Đếm số dòng từng bảng ---------- */
SELECT N'TheLoai' AS [Bảng], COUNT(*) AS [Số dòng] FROM dbo.TheLoai
UNION ALL SELECT N'NhaXuatBan',     COUNT(*) FROM dbo.NhaXuatBan
UNION ALL SELECT N'TacGia',         COUNT(*) FROM dbo.TacGia
UNION ALL SELECT N'DauSach',        COUNT(*) FROM dbo.DauSach
UNION ALL SELECT N'DauSach_TacGia', COUNT(*) FROM dbo.DauSach_TacGia
UNION ALL SELECT N'BanSao',         COUNT(*) FROM dbo.BanSao
UNION ALL SELECT N'LoaiDocGia',     COUNT(*) FROM dbo.LoaiDocGia
UNION ALL SELECT N'DocGia',         COUNT(*) FROM dbo.DocGia
UNION ALL SELECT N'PhieuMuon',      COUNT(*) FROM dbo.PhieuMuon
UNION ALL SELECT N'ChiTietMuon',    COUNT(*) FROM dbo.ChiTietMuon;
GO
