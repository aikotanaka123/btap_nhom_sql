/* =====================================================================
   05_demo_chuong10.sql – Kịch bản demo Chương 10 trên SSMS
   - Chạy 01 → 04 trước để dữ liệu ở trạng thái ban đầu.
   - Bôi đen và chạy TỪNG KHỐI (giữa hai dòng GO), xem cả tab Messages (PRINT).
   - Lỗi được bắt bằng TRY…CATCH rồi SELECT ERROR_NUMBER(), ERROR_MESSAGE().
   - Chạy theo thứ tự 1 → 11 (một số khối làm thay đổi dữ liệu cho khối sau).
   ===================================================================== */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE QLThuVien;
GO

/* ---------- DEMO 1 – Xếp hạng độc giả (IF/ELSE IF – 10.4.2) + số sách đang mượn (10.4.1)
   Mong đợi: đủ 4 mức – Mọt sách (An, Gia), Chăm chỉ (Cường, Em),
             Thỉnh thoảng (Bình, Hân), Chưa mượn (Duy, Khoa) */
SELECT  MaDG                         AS [Mã ĐG],
        HoTen                        AS [Họ tên],
        TrangThaiThe                 AS [Trạng thái thẻ],
        dbo.fn_SoSachDangMuon(MaDG)  AS [Đang mượn],
        dbo.fn_XepHangDocGia(MaDG)   AS [Xếp hạng]
FROM dbo.DocGia
ORDER BY MaDG;
SELECT dbo.fn_XepHangDocGia('KHONG_CO') AS [Xếp hạng ĐG không tồn tại (NULL)];
GO

/* ---------- DEMO 2 – fn_TraCuuBanSao của sách nhiều bản (inline TVF – 10.4.1)
   Mong đợi: Fundamentals – bản 1 (Gia), 2 (An) Đang mượn, bản 3 Sẵn sàng;
             Clean Code – có thêm bản 4 Hỏng */
SELECT * FROM dbo.fn_TraCuuBanSao('9786040000001');
SELECT * FROM dbo.fn_TraCuuBanSao('9786040000003');
GO

/* ---------- DEMO 3 – Bình mượn 2 cuốn (sp_MuonSach, tham số OUTPUT – 10.4.1)
   Mong đợi: có mã phiếu mới; Messages: "Lập phiếu … hạn trả …" */
DECLARE @MaPhieu int;
BEGIN TRY
    EXEC dbo.sp_MuonSach @MaDG = 'DG002',
                         @DanhSachISBN = '9786040000009,9786040000010',
                         @MaPhieu = @MaPhieu OUTPUT;
    SELECT @MaPhieu AS [Mã phiếu mới];
    SELECT * FROM dbo.vw_LichSuMuon WHERE MaPhieu = @MaPhieu;
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;
GO

/* ---------- DEMO 4 – Các quy tắc chặn mượn (R3, R2, R6)
   Mong đợi: An → 50013 (nợ quá hạn); Duy → 50012 (thẻ hết hạn);
             Khoa mượn Nhà giả kim → 50017 (hết bản) */
DECLARE @MaPhieu int;
BEGIN TRY
    EXEC dbo.sp_MuonSach 'DG001', '9786040000005', NULL, @MaPhieu OUTPUT;
END TRY
BEGIN CATCH
    SELECT N'An mượn' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;

BEGIN TRY
    EXEC dbo.sp_MuonSach 'DG004', '9786040000005', NULL, @MaPhieu OUTPUT;
END TRY
BEGIN CATCH
    SELECT N'Duy mượn' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;

BEGIN TRY
    EXEC dbo.sp_MuonSach 'DG008', '9786040000008', NULL, @MaPhieu OUTPUT;
END TRY
BEGIN CATCH
    SELECT N'Khoa mượn sách hết bản' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;
GO

/* ---------- DEMO 4b (thêm) – các mã lỗi còn lại của sp_MuonSach
   Mong đợi: 50010, 50014, 50015, 50016 */
DECLARE @MaPhieu int;
BEGIN TRY EXEC dbo.sp_MuonSach 'DG999', '9786040000005', NULL, @MaPhieu OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_MuonSach 'DG008', ' , ', NULL, @MaPhieu OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_MuonSach 'DG008', '123', NULL, @MaPhieu OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY  -- Khoa (Cao học, tối đa 7) mượn 8 cuốn
    EXEC dbo.sp_MuonSach 'DG008',
         '9786040000001,9786040000003,9786040000004,9786040000005,9786040000006,9786040000007,9786040000007,9786040000002',
         NULL, @MaPhieu OUTPUT;
END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
GO

/* ---------- DEMO 5 – sp_BaoCaoQuaHan: CURSOR CHỈ ĐỌC (10.2.2, 10.1.2)
   Mong đợi (tab Messages): 4 thông báo nhắc trả (Em ×2, An ×2) + dòng tổng */
EXEC dbo.sp_BaoCaoQuaHan;
GO

/* ---------- DEMO 6 – sp_KhoaTheQuaHan: CURSOR CẬP NHẬT FOR UPDATE OF … WHERE CURRENT OF (10.2.2)
   Mong đợi: Em [KHÓA] (trễ 26 ngày > 20), An [NHẮC NHỞ] (trễ 6 ngày);
             sau đó Em mượn → lỗi 50011 */
EXEC dbo.sp_KhoaTheQuaHan @SoNgay = 20;
SELECT MaDG, HoTen, TrangThaiThe FROM dbo.DocGia WHERE MaDG IN ('DG001', 'DG005');

DECLARE @MaPhieu int;
BEGIN TRY
    EXEC dbo.sp_MuonSach 'DG005', '9786040000005', NULL, @MaPhieu OUTPUT;
END TRY
BEGIN CATCH
    SELECT N'Em mượn sau khi bị khóa' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;
GO

/* ---------- DEMO 7 – Trả sách, tính phạt theo R8
   Mong đợi: An trả Fundamentals trễ 6 ngày → 6 × 2.000 = 12.000 đ
             Em trả Database System Concepts tình trạng MAT
             → 26 × 2.000 + 720.000 (giá bìa) = 772.000 đ */
DECLARE @PhieuAn int, @PhieuEm int, @Phat decimal(10,0);

SELECT @PhieuAn = MaPhieu FROM dbo.vw_LichSuMuon
WHERE MaDG = 'DG001' AND ISBN = '9786040000001' AND NgayTra IS NULL;
SELECT @PhieuEm = MaPhieu FROM dbo.vw_LichSuMuon
WHERE MaDG = 'DG005' AND ISBN = '9786040000002' AND NgayTra IS NULL;

BEGIN TRY
    EXEC dbo.sp_TraSach @PhieuAn, '9786040000001', NULL, 'TOT', @Phat OUTPUT;
    SELECT N'An trả trễ' AS [Tình huống], @Phat AS [Tiền phạt (đ)];

    EXEC dbo.sp_TraSach @PhieuEm, '9786040000002', NULL, 'MAT', @Phat OUTPUT;
    SELECT N'Em làm mất sách' AS [Tình huống], @Phat AS [Tiền phạt (đ)];

    SELECT * FROM dbo.fn_TraCuuBanSao('9786040000002');   -- bản 1 giờ là "Đã mất"
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;

-- Các mã lỗi của sp_TraSach: 50020, 50021, 50022, 50023
BEGIN TRY EXEC dbo.sp_TraSach @PhieuAn, '9786040000003', NULL, 'RACH', @Phat OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_TraSach @PhieuAn, '9786040000009', NULL, 'TOT', @Phat OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_TraSach @PhieuAn, '9786040000001', NULL, 'TOT', @Phat OUTPUT; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY
    DECLARE @Truoc date = DATEADD(DAY, -365, CAST(GETDATE() AS date));
    EXEC dbo.sp_TraSach @PhieuAn, '9786040000003', @Truoc, 'TOT', @Phat OUTPUT;
END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
GO

/* ---------- DEMO 8 – Mở khóa thẻ cho Em khi còn nợ (R10)
   Mong đợi: lỗi 50042 (Em vẫn còn Đắc nhân tâm quá hạn); An → 50041 (thẻ đang hoạt động) */
BEGIN TRY EXEC dbo.sp_MoKhoaThe 'DG005'; END TRY
BEGIN CATCH SELECT N'Mở khóa Em' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_MoKhoaThe 'DG001'; END TRY
BEGIN CATCH SELECT N'Mở khóa An' AS [Tình huống], ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
GO

/* ---------- DEMO 9 – sp_TimSach: SQL ĐỘNG (10.2.3)
   Mong đợi: 3 câu SQL KHÁC NHAU được PRINT (tab Messages) và 3 bảng kết quả */
EXEC dbo.sp_TimSach @MaTL = 'CNTT', @SapXep = 'NamXB';
EXEC dbo.sp_TimSach @TuKhoa = N'Harari', @ChiConSan = 1;
EXEC dbo.sp_TimSach @NamTu = 2018, @NamDen = 2020, @SapXep = 'SoBanSan';
GO

/* ---------- DEMO 10 – Thử SQL injection
   Mong đợi: 0 dòng, bảng ChiTietMuon vẫn còn nguyên
   (chuỗi độc hại chỉ là GIÁ TRỊ của tham số @pMau, không trở thành câu lệnh) */
SELECT COUNT(*) AS [Số dòng ChiTietMuon – trước] FROM dbo.ChiTietMuon;
EXEC dbo.sp_TimSach @TuKhoa = N'''; DROP TABLE dbo.ChiTietMuon; --';
EXEC dbo.sp_TimSach @SapXep = 'TenSach; DROP TABLE dbo.ChiTietMuon';   -- ngoài danh sách trắng → sắp theo TenSach
SELECT OBJECT_ID('dbo.ChiTietMuon') AS [ObjectId (khác NULL = bảng còn)],
       (SELECT COUNT(*) FROM dbo.ChiTietMuon) AS [Số dòng ChiTietMuon – sau];
GO

/* ---------- DEMO 11 – sp_ThemBanSao (WHILE – 10.4.2) cho sách hết bản, rồi mượn lại
   Mong đợi: thêm bản số 2 của Nhà giả kim; Khoa mượn thành công.
   Thêm: mã lỗi 50001, 50002 */
DECLARE @MaPhieu int;
BEGIN TRY
    EXEC dbo.sp_ThemBanSao '9786040000008', 1, 'B2-03';
    EXEC dbo.sp_MuonSach 'DG008', '9786040000008', NULL, @MaPhieu OUTPUT;
    SELECT @MaPhieu AS [Mã phiếu của Khoa];
    SELECT * FROM dbo.fn_TraCuuBanSao('9786040000008');
END TRY
BEGIN CATCH
    SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;

BEGIN TRY EXEC dbo.sp_ThemBanSao '9999999999999', 1; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
BEGIN TRY EXEC dbo.sp_ThemBanSao '9786040000008', 0; END TRY
BEGIN CATCH SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo]; END CATCH;
GO

/* ---------- (Thêm) R5 – chỉ mục UNIQUE có lọc
   Mong đợi: lỗi 2601 khi chèn tay lượt mượn thứ 2 chưa trả cho cùng một bản sao */
BEGIN TRY
    BEGIN TRAN;
    DECLARE @p int;
    INSERT dbo.PhieuMuon (MaDG, NgayMuon, HanTra) VALUES ('DG007', CAST(GETDATE() AS date), DATEADD(DAY, 30, CAST(GETDATE() AS date)));
    SET @p = SCOPE_IDENTITY();
    INSERT dbo.ChiTietMuon (MaPhieu, ISBN, SoBanSao) VALUES (@p, '9786040000004', 1);  -- bản này Gia đang mượn
    COMMIT;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK;
    SELECT ERROR_NUMBER() AS [Mã lỗi], ERROR_MESSAGE() AS [Thông báo];
END CATCH;
GO
