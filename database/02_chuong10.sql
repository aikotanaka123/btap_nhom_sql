/* =====================================================================
   02_chuong10.sql – Các đối tượng minh họa Chương 10
   (Introduction to SQL Programming Techniques – Elmasri & Navathe, 7th ed.)

   Bảng đối chiếu nhanh (chi tiết trong báo cáo):
     10.2.1 host variable / SELECT … INTO / SQLCODE  ~ biến @, SELECT @x = …, @@ROWCOUNT
     10.2.2 cursor DECLARE/OPEN/FETCH/CLOSE          ~ DECLARE CURSOR, @@FETCH_STATUS
            FOR UPDATE OF … WHERE CURRENT OF         ~ sp_KhoaTheQuaHan
     10.2.3 dynamic SQL PREPARE/EXECUTE              ~ sp_executesql có tham số (sp_TimSach)
     10.4.1 stored procedure/function, IN/OUT        ~ CREATE PROCEDURE/FUNCTION, OUTPUT
     10.4.2 SQL/PSM: IF/ELSEIF, WHILE                ~ fn_XepHangDocGia, sp_ThemBanSao
   Chạy sau 01_schema.sql. Dùng CREATE OR ALTER nên chạy lại được.
   ===================================================================== */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE QLThuVien;
GO

/* =====================================================================
   PHẦN A – HÀM (10.4.1)
   ===================================================================== */

-- 10.4.1: hàm vô hướng lưu tại server – số ngày trễ hạn
-- NgayTra NULL → tính đến hôm nay; không trễ → 0
CREATE OR ALTER FUNCTION dbo.fn_SoNgayQuaHan (@HanTra date, @NgayTra date)
RETURNS int
AS
BEGIN
    DECLARE @SoNgay int = DATEDIFF(DAY, @HanTra, ISNULL(@NgayTra, CAST(GETDATE() AS date)));
    RETURN CASE WHEN @SoNgay > 0 THEN @SoNgay ELSE 0 END;
END;
GO

-- 10.4.1: thuộc tính dẫn xuất SoSachDangMuon (không lưu, tính bằng hàm)
CREATE OR ALTER FUNCTION dbo.fn_SoSachDangMuon (@MaDG varchar(12))
RETURNS int
AS
BEGIN
    DECLARE @SoLuong int;
    SELECT @SoLuong = COUNT(*)
    FROM dbo.ChiTietMuon ct
    JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
    WHERE pm.MaDG = @MaDG AND ct.NgayTra IS NULL;
    RETURN @SoLuong;
END;
GO

/* 10.4.2: SQL/PSM – IF / ELSEIF, viết theo khuôn ví dụ Dept_size trong sách:
     CREATE FUNCTION Dept_size(IN deptno INTEGER) RETURNS VARCHAR[7]
     DECLARE No_of_emps INTEGER;
     SELECT COUNT(*) INTO No_of_emps FROM EMPLOYEE WHERE Dno = deptno;
     IF No_of_emps > 100 THEN RETURN "HUGE"
       ELSEIF No_of_emps > 25 THEN RETURN "LARGE"
       ELSEIF No_of_emps > 10 THEN RETURN "MEDIUM"
       ELSE RETURN "SMALL"
     END IF;
   T-SQL yêu cầu lệnh cuối của hàm là RETURN nên gán vào biến @XepHang rồi RETURN một lần. */
CREATE OR ALTER FUNCTION dbo.fn_XepHangDocGia (@MaDG varchar(12))
RETURNS nvarchar(20)
AS
BEGIN
    DECLARE @SoLuot int;                -- ~ DECLARE No_of_emps INTEGER;
    DECLARE @XepHang nvarchar(20);

    IF NOT EXISTS (SELECT 1 FROM dbo.DocGia WHERE MaDG = @MaDG)
        RETURN NULL;                    -- không có độc giả

    -- ~ SELECT COUNT(*) INTO No_of_emps …  (lượt mượn = số cuốn mượn trong 365 ngày qua)
    SELECT @SoLuot = COUNT(*)
    FROM dbo.PhieuMuon pm
    JOIN dbo.ChiTietMuon ct ON ct.MaPhieu = pm.MaPhieu
    WHERE pm.MaDG = @MaDG
      AND pm.NgayMuon >= DATEADD(DAY, -365, CAST(GETDATE() AS date));

    IF @SoLuot >= 3        SET @XepHang = N'Mọt sách';
    ELSE IF @SoLuot = 2    SET @XepHang = N'Chăm chỉ';
    ELSE IF @SoLuot = 1    SET @XepHang = N'Thỉnh thoảng';
    ELSE                   SET @XepHang = N'Chưa mượn';

    RETURN @XepHang;
END;
GO

-- 10.4.1: hàm trả về bảng (inline TVF) – tra cứu từng bản sao của 1 đầu sách
CREATE OR ALTER FUNCTION dbo.fn_TraCuuBanSao (@ISBN varchar(13))
RETURNS TABLE
AS
RETURN
    SELECT  bs.ISBN,
            bs.SoBanSao,
            bs.ViTriKe,
            bs.TinhTrang,
            MaTrangThai = CASE
                              WHEN m.MaPhieu IS NOT NULL  THEN 'DANG_MUON'
                              WHEN bs.TinhTrang = 'MAT'   THEN 'MAT'
                              WHEN bs.TinhTrang = 'HONG'  THEN 'HONG'
                              ELSE 'SAN_SANG'
                          END,
            TrangThai   = CASE
                              WHEN m.MaPhieu IS NOT NULL  THEN N'Đang mượn'
                              WHEN bs.TinhTrang = 'MAT'   THEN N'Đã mất'
                              WHEN bs.TinhTrang = 'HONG'  THEN N'Hỏng'
                              ELSE N'Sẵn sàng'
                          END,
            m.MaPhieu,
            m.MaDG,
            m.HoTen     AS NguoiMuon,
            m.HanTra
    FROM dbo.BanSao bs
    OUTER APPLY (
        SELECT TOP (1) ct.MaPhieu, pm.MaDG, dg.HoTen, pm.HanTra
        FROM dbo.ChiTietMuon ct
        JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
        JOIN dbo.DocGia    dg ON dg.MaDG    = pm.MaDG
        WHERE ct.ISBN = bs.ISBN AND ct.SoBanSao = bs.SoBanSao AND ct.NgayTra IS NULL
    ) m
    WHERE bs.ISBN = @ISBN;
GO

/* =====================================================================
   PHẦN B – THỦ TỤC LƯU TRỮ (10.4.1, 10.4.2)
   ===================================================================== */

-- 10.4.2: vòng lặp WHILE (SQL/PSM) – thêm N bản sao, đánh số nối tiếp
CREATE OR ALTER PROCEDURE dbo.sp_ThemBanSao
    @ISBN    varchar(13),
    @SoLuong int,
    @ViTriKe varchar(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.DauSach WHERE ISBN = @ISBN)
        THROW 50001, N'Đầu sách không tồn tại.', 1;
    IF @SoLuong IS NULL OR @SoLuong <= 0
        THROW 50002, N'Số lượng bản sao phải lớn hơn 0.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @SoMax smallint, @i int = 1;
        SELECT @SoMax = ISNULL(MAX(SoBanSao), 0)
        FROM dbo.BanSao WITH (UPDLOCK, HOLDLOCK)
        WHERE ISBN = @ISBN;

        -- 10.4.2: WHILE <điều kiện> DO … END WHILE
        WHILE @i <= @SoLuong
        BEGIN
            INSERT dbo.BanSao (ISBN, SoBanSao, ViTriKe)
            VALUES (@ISBN, @SoMax + @i, @ViTriKe);
            SET @i += 1;
        END;

        COMMIT TRANSACTION;

        DECLARE @Msg nvarchar(200) = CONCAT(N'Đã thêm ', @SoLuong, N' bản sao cho ', @ISBN,
                                            N' (bản số ', @SoMax + 1, N' → ', @SoMax + @SoLuong, N').');
        PRINT @Msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* 10.2.1 + 10.4.1: Mượn sách.
   @DanhSachISBN dạng 'isbn1,isbn2' (một ISBN lặp lại = mượn nhiều bản của cùng đầu sách).
   @NgayMuon chỉ dùng khi nạp dữ liệu mẫu (mặc định hôm nay).
   Kiểm tra R1–R4, R6, tính HanTra theo R7, R5 được bảo vệ thêm bởi UX_CTM_DangMuon. */
CREATE OR ALTER PROCEDURE dbo.sp_MuonSach
    @MaDG         varchar(12),
    @DanhSachISBN varchar(1000),
    @NgayMuon     date = NULL,
    @MaPhieu      int OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    -- 10.2.1: "host variables" – biến cục bộ nhận giá trị từ CSDL
    DECLARE @Ngay date = ISNULL(@NgayMuon, CAST(GETDATE() AS date));
    DECLARE @HoTen nvarchar(100), @TrangThai varchar(10), @HetHan date,
            @SoMax int, @SoNgay int, @DangMuon int, @SoMoi int,
            @HanTra date, @IsbnLoi varchar(50), @Msg nvarchar(400);
    DECLARE @DS   TABLE (ISBN varchar(13) NOT NULL);
    DECLARE @Chon TABLE (ISBN varchar(13) NOT NULL, SoBanSao smallint NOT NULL);

    SET @MaPhieu = NULL;

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 10.2.1: lấy 1 bộ vào biến (~ EXEC SQL SELECT … INTO :hoten, … )
        SELECT @HoTen     = dg.HoTen,
               @TrangThai = dg.TrangThaiThe,
               @HetHan    = dg.NgayHetHanThe,
               @SoMax     = ldg.SoSachToiDa,
               @SoNgay    = ldg.SoNgayMuon
        FROM dbo.DocGia dg WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.LoaiDocGia ldg ON ldg.MaLoai = dg.MaLoai
        WHERE dg.MaDG = @MaDG;

        -- 10.2.1: @@ROWCOUNT = 0 ~ SQLCODE = 100 (không tìm thấy bộ nào)
        IF @@ROWCOUNT = 0
        BEGIN
            SET @Msg = CONCAT(N'Không tồn tại độc giả ', @MaDG, N'.');
            THROW 50010, @Msg, 1;
        END;

        -- R1: thẻ bị khóa
        IF @TrangThai = 'KHOA'
        BEGIN
            SET @Msg = CONCAT(N'Thẻ của độc giả ', @HoTen, N' đang bị khóa.');
            THROW 50011, @Msg, 1;
        END;

        -- R2: thẻ hết hạn
        IF @HetHan < @Ngay
        BEGIN
            SET @Msg = CONCAT(N'Thẻ của độc giả ', @HoTen, N' đã hết hạn ngày ',
                              CONVERT(varchar(10), @HetHan, 103), N'.');
            THROW 50012, @Msg, 1;
        END;

        -- R3: đang nợ sách quá hạn
        IF EXISTS (SELECT 1
                   FROM dbo.ChiTietMuon ct
                   JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
                   WHERE pm.MaDG = @MaDG AND ct.NgayTra IS NULL AND pm.HanTra < @Ngay)
        BEGIN
            SET @Msg = CONCAT(N'Độc giả ', @HoTen, N' đang nợ sách quá hạn, phải trả trước khi mượn tiếp.');
            THROW 50013, @Msg, 1;
        END;

        -- Tách danh sách ISBN
        INSERT @DS (ISBN)
        SELECT LTRIM(RTRIM(value))
        FROM STRING_SPLIT(ISNULL(@DanhSachISBN, ''), ',')
        WHERE LTRIM(RTRIM(value)) <> '';

        SET @SoMoi = (SELECT COUNT(*) FROM @DS);
        IF @SoMoi = 0
            THROW 50014, N'Danh sách ISBN rỗng.', 1;

        SELECT TOP (1) @IsbnLoi = d.ISBN
        FROM @DS d
        WHERE NOT EXISTS (SELECT 1 FROM dbo.DauSach s WHERE s.ISBN = d.ISBN);
        IF @IsbnLoi IS NOT NULL
        BEGIN
            SET @Msg = CONCAT(N'ISBN không hợp lệ hoặc không tồn tại: ', @IsbnLoi, N'.');
            THROW 50015, @Msg, 1;
        END;

        -- R4: đang mượn + mượn mới ≤ tối đa
        SET @DangMuon = dbo.fn_SoSachDangMuon(@MaDG);
        IF @DangMuon + @SoMoi > @SoMax
        BEGIN
            SET @Msg = CONCAT(N'Vượt số sách tối đa: tối đa ', @SoMax, N' cuốn, đang mượn ',
                              @DangMuon, N' cuốn, muốn mượn thêm ', @SoMoi, N' cuốn.');
            THROW 50016, @Msg, 1;
        END;

        -- R6: chọn bản sao TOT, đang rảnh, số nhỏ nhất (khóa UPDLOCK, HOLDLOCK chống tranh chấp)
        ;WITH Can AS (
            SELECT ISBN, COUNT(*) AS SL FROM @DS GROUP BY ISBN
        ), Ranh AS (
            SELECT bs.ISBN, bs.SoBanSao,
                   ROW_NUMBER() OVER (PARTITION BY bs.ISBN ORDER BY bs.SoBanSao) AS rn
            FROM dbo.BanSao bs WITH (UPDLOCK, HOLDLOCK)
            JOIN Can c ON c.ISBN = bs.ISBN
            WHERE bs.TinhTrang = 'TOT'
              AND NOT EXISTS (SELECT 1 FROM dbo.ChiTietMuon ct WITH (UPDLOCK, HOLDLOCK)
                              WHERE ct.ISBN = bs.ISBN AND ct.SoBanSao = bs.SoBanSao
                                AND ct.NgayTra IS NULL)
        )
        INSERT @Chon (ISBN, SoBanSao)
        SELECT r.ISBN, r.SoBanSao
        FROM Ranh r JOIN Can c ON c.ISBN = r.ISBN
        WHERE r.rn <= c.SL;

        SET @IsbnLoi = NULL;
        SELECT TOP (1) @IsbnLoi = c.ISBN
        FROM (SELECT ISBN, COUNT(*) AS SL FROM @DS GROUP BY ISBN) c
        WHERE c.SL > (SELECT COUNT(*) FROM @Chon x WHERE x.ISBN = c.ISBN);
        IF @IsbnLoi IS NOT NULL
        BEGIN
            SET @Msg = CONCAT(N'Đầu sách "', (SELECT TenSach FROM dbo.DauSach WHERE ISBN = @IsbnLoi),
                              N'" (', @IsbnLoi, N') đã hết bản sẵn sàng.');
            THROW 50017, @Msg, 1;
        END;

        -- R7: hạn trả chốt tại lúc mượn
        SET @HanTra = DATEADD(DAY, @SoNgay, @Ngay);

        INSERT dbo.PhieuMuon (MaDG, NgayMuon, HanTra) VALUES (@MaDG, @Ngay, @HanTra);
        SET @MaPhieu = SCOPE_IDENTITY();     -- 10.4.1: tham số OUT

        INSERT dbo.ChiTietMuon (MaPhieu, ISBN, SoBanSao)
        SELECT @MaPhieu, ISBN, SoBanSao FROM @Chon;

        COMMIT TRANSACTION;

        SET @Msg = CONCAT(N'Lập phiếu ', @MaPhieu, N' cho ', @HoTen, N': ', @SoMoi,
                          N' cuốn, hạn trả ', CONVERT(varchar(10), @HanTra, 103), N'.');
        PRINT @Msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @MaPhieu = NULL;
        THROW;
    END CATCH
END;
GO

/* 10.4.1: Trả sách – tính tiền phạt theo R8, kiểm tra R9.
   Nếu phiếu có nhiều bản của cùng ISBN, trả bản chưa trả có số nhỏ nhất. */
CREATE OR ALTER PROCEDURE dbo.sp_TraSach
    @MaPhieu       int,
    @ISBN          varchar(13),
    @NgayTra       date = NULL,
    @TinhTrangSach varchar(10) = 'TOT',
    @TienPhat      decimal(10,0) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @Ngay date = ISNULL(@NgayTra, CAST(GETDATE() AS date));
    DECLARE @SoBanSao smallint, @NgayMuon date, @HanTra date, @PhatNgay decimal(10,0),
            @GiaBia decimal(10,0), @SoNgayTre int, @Msg nvarchar(400);

    SET @TienPhat = NULL;
    SET @TinhTrangSach = UPPER(LTRIM(RTRIM(@TinhTrangSach)));

    IF @TinhTrangSach IS NULL OR @TinhTrangSach NOT IN ('TOT', 'HONG', 'MAT')
        THROW 50020, N'Tình trạng sách phải là TOT, HONG hoặc MAT.', 1;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF NOT EXISTS (SELECT 1 FROM dbo.ChiTietMuon WITH (UPDLOCK, HOLDLOCK)
                       WHERE MaPhieu = @MaPhieu AND ISBN = @ISBN)
        BEGIN
            SET @Msg = CONCAT(N'Phiếu ', @MaPhieu, N' không có sách ', @ISBN, N'.');
            THROW 50021, @Msg, 1;
        END;

        -- 10.2.1: lấy 1 bộ vào biến
        SELECT TOP (1)
               @SoBanSao = ct.SoBanSao,
               @NgayMuon = pm.NgayMuon,
               @HanTra   = pm.HanTra,
               @PhatNgay = ldg.PhatMoiNgay,
               @GiaBia   = ds.GiaBia
        FROM dbo.ChiTietMuon ct WITH (UPDLOCK, HOLDLOCK)
        JOIN dbo.PhieuMuon  pm  ON pm.MaPhieu = ct.MaPhieu
        JOIN dbo.DocGia     dg  ON dg.MaDG    = pm.MaDG
        JOIN dbo.LoaiDocGia ldg ON ldg.MaLoai = dg.MaLoai
        JOIN dbo.DauSach    ds  ON ds.ISBN    = ct.ISBN
        WHERE ct.MaPhieu = @MaPhieu AND ct.ISBN = @ISBN AND ct.NgayTra IS NULL
        ORDER BY ct.SoBanSao;

        IF @@ROWCOUNT = 0      -- ~ SQLCODE = 100
        BEGIN
            SET @Msg = CONCAT(N'Sách ', @ISBN, N' của phiếu ', @MaPhieu, N' đã được trả rồi.');
            THROW 50022, @Msg, 1;
        END;

        -- R9: ngày trả không trước ngày mượn
        IF @Ngay < @NgayMuon
        BEGIN
            SET @Msg = CONCAT(N'Ngày trả ', CONVERT(varchar(10), @Ngay, 103),
                              N' trước ngày mượn ', CONVERT(varchar(10), @NgayMuon, 103), N'.');
            THROW 50023, @Msg, 1;
        END;

        -- R8: phạt trễ + đền sách (mất 100%, hỏng 50% giá bìa)
        SET @SoNgayTre = dbo.fn_SoNgayQuaHan(@HanTra, @Ngay);
        SET @TienPhat  = @SoNgayTre * @PhatNgay
                       + CASE @TinhTrangSach WHEN 'MAT'  THEN @GiaBia
                                             WHEN 'HONG' THEN ROUND(@GiaBia * 0.5, 0)
                                             ELSE 0 END;

        UPDATE dbo.ChiTietMuon
        SET NgayTra = @Ngay, TienPhat = @TienPhat
        WHERE MaPhieu = @MaPhieu AND ISBN = @ISBN AND SoBanSao = @SoBanSao;

        IF @TinhTrangSach <> 'TOT'
            UPDATE dbo.BanSao SET TinhTrang = @TinhTrangSach
            WHERE ISBN = @ISBN AND SoBanSao = @SoBanSao;

        COMMIT TRANSACTION;

        SET @Msg = CONCAT(N'Phiếu ', @MaPhieu, N' – trả ', @ISBN, N' bản ', @SoBanSao,
                          N' (', @TinhTrangSach, N'), trễ ', @SoNgayTre, N' ngày, tiền phạt ',
                          FORMAT(@TienPhat, 'N0', 'vi-VN'), N' đ.');
        PRINT @Msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        SET @TienPhat = NULL;
        THROW;
    END CATCH
END;
GO

-- 10.4.1: Mở khóa thẻ (R10 – chỉ mở khi hết nợ quá hạn)
CREATE OR ALTER PROCEDURE dbo.sp_MoKhoaThe
    @MaDG varchar(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @HoTen nvarchar(100), @TrangThai varchar(10), @Msg nvarchar(400);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @HoTen = HoTen, @TrangThai = TrangThaiThe
        FROM dbo.DocGia WITH (UPDLOCK, HOLDLOCK)
        WHERE MaDG = @MaDG;

        IF @@ROWCOUNT = 0
        BEGIN
            SET @Msg = CONCAT(N'Không tồn tại độc giả ', @MaDG, N'.');
            THROW 50040, @Msg, 1;
        END;

        IF @TrangThai = 'HOAT_DONG'
        BEGIN
            SET @Msg = CONCAT(N'Thẻ của ', @HoTen, N' đang hoạt động, không cần mở khóa.');
            THROW 50041, @Msg, 1;
        END;

        IF EXISTS (SELECT 1 FROM dbo.ChiTietMuon ct
                   JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
                   WHERE pm.MaDG = @MaDG AND ct.NgayTra IS NULL
                     AND pm.HanTra < CAST(GETDATE() AS date))
        BEGIN
            SET @Msg = CONCAT(N'Không thể mở khóa: ', @HoTen, N' vẫn còn nợ sách quá hạn.');
            THROW 50042, @Msg, 1;
        END;

        UPDATE dbo.DocGia SET TrangThaiThe = 'HOAT_DONG' WHERE MaDG = @MaDG;

        COMMIT TRANSACTION;
        SET @Msg = CONCAT(N'Đã mở khóa thẻ cho ', @HoTen, N' (', @MaDG, N').');
        PRINT @Msg;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* =====================================================================
   PHẦN C – CURSOR (10.2.2, 10.1.2)
   ===================================================================== */

/* 10.2.2: CURSOR CẬP NHẬT – theo khuôn ví dụ E2 trong sách:
     EXEC SQL DECLARE EMP CURSOR FOR SELECT … FROM EMPLOYEE WHERE … FOR UPDATE OF Salary;
     EXEC SQL OPEN EMP;
     EXEC SQL FETCH FROM EMP INTO :ssn, :fname, …;
     while (SQLCODE == 0) {
         … EXEC SQL UPDATE EMPLOYEE SET Salary = … WHERE CURRENT OF EMP;
         EXEC SQL FETCH FROM EMP INTO …;
     }
     EXEC SQL CLOSE EMP;
   R10: quá hạn > @SoNgay ngày thì khóa thẻ. */
CREATE OR ALTER PROCEDURE dbo.sp_KhoaTheQuaHan
    @SoNgay int = 20
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @MaDG varchar(12), @HoTen nvarchar(100), @MaxTre int,
            @SoKhoa int = 0, @SoNhac int = 0, @Msg nvarchar(400);

    BEGIN TRY
        BEGIN TRANSACTION;

        -- 10.2.2: DECLARE … CURSOR FOR … FOR UPDATE OF
        DECLARE cur_DocGia CURSOR LOCAL FORWARD_ONLY FOR
            SELECT MaDG, HoTen
            FROM dbo.DocGia
            WHERE TrangThaiThe = 'HOAT_DONG'
            FOR UPDATE OF TrangThaiThe;

        OPEN cur_DocGia;                                   -- 10.2.2: OPEN
        FETCH NEXT FROM cur_DocGia INTO @MaDG, @HoTen;     -- 10.2.2: FETCH … INTO

        -- @@FETCH_STATUS = 0 ~ SQLCODE = 0 (còn bộ)
        WHILE @@FETCH_STATUS = 0
        BEGIN
            SELECT @MaxTre = ISNULL(MAX(dbo.fn_SoNgayQuaHan(pm.HanTra, NULL)), 0)
            FROM dbo.ChiTietMuon ct
            JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
            WHERE pm.MaDG = @MaDG AND ct.NgayTra IS NULL;

            IF @MaxTre > @SoNgay
            BEGIN
                -- 10.2.2: UPDATE … WHERE CURRENT OF <cursor>
                UPDATE dbo.DocGia SET TrangThaiThe = 'KHOA' WHERE CURRENT OF cur_DocGia;
                SET @SoKhoa += 1;
                SET @Msg = CONCAT(N'[KHÓA]     ', @MaDG, N' - ', @HoTen, N': quá hạn ', @MaxTre, N' ngày.');
                PRINT @Msg;
            END
            ELSE IF @MaxTre > 0
            BEGIN
                SET @SoNhac += 1;
                SET @Msg = CONCAT(N'[NHẮC NHỞ] ', @MaDG, N' - ', @HoTen, N': quá hạn ', @MaxTre, N' ngày.');
                PRINT @Msg;
            END;

            FETCH NEXT FROM cur_DocGia INTO @MaDG, @HoTen;
        END;

        CLOSE cur_DocGia;                                  -- 10.2.2: CLOSE
        DEALLOCATE cur_DocGia;

        COMMIT TRANSACTION;

        SET @Msg = CONCAT(N'Tổng cộng: khóa ', @SoKhoa, N' thẻ, nhắc nhở ', @SoNhac,
                          N' độc giả (ngưỡng ', @SoNgay, N' ngày).');
        PRINT @Msg;
    END TRY
    BEGIN CATCH
        IF CURSOR_STATUS('local', 'cur_DocGia') >= 0 CLOSE cur_DocGia;
        IF CURSOR_STATUS('local', 'cur_DocGia') >= -1 DEALLOCATE cur_DocGia;
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* 10.2.2 + 10.1.2: CURSOR CHỈ ĐỌC (FAST_FORWARD).
   Truy vấn trả về một TẬP bộ, còn "ngôn ngữ chủ" xử lý TỪNG biến → cursor là cầu nối
   (impedance mismatch). Mỗi lần FETCH đưa 1 bộ vào các biến @… để soạn thông báo. */
CREATE OR ALTER PROCEDURE dbo.sp_BaoCaoQuaHan
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @MaDG varchar(12), @HoTen nvarchar(100), @Email varchar(100),
            @TenSach nvarchar(200), @SoBanSao smallint, @HanTra date,
            @SoNgayTre int, @Phat decimal(10,0),
            @Dem int = 0, @TongPhat decimal(12,0) = 0, @Msg nvarchar(800);

    DECLARE cur_QuaHan CURSOR LOCAL FAST_FORWARD FOR
        SELECT dg.MaDG, dg.HoTen, dg.Email, ds.TenSach, ct.SoBanSao, pm.HanTra,
               dbo.fn_SoNgayQuaHan(pm.HanTra, NULL),
               dbo.fn_SoNgayQuaHan(pm.HanTra, NULL) * ldg.PhatMoiNgay
        FROM dbo.ChiTietMuon ct
        JOIN dbo.PhieuMuon  pm  ON pm.MaPhieu = ct.MaPhieu
        JOIN dbo.DocGia     dg  ON dg.MaDG    = pm.MaDG
        JOIN dbo.LoaiDocGia ldg ON ldg.MaLoai = dg.MaLoai
        JOIN dbo.DauSach    ds  ON ds.ISBN    = ct.ISBN
        WHERE ct.NgayTra IS NULL AND pm.HanTra < CAST(GETDATE() AS date)
        ORDER BY pm.HanTra, dg.MaDG, ds.TenSach;

    OPEN cur_QuaHan;
    FETCH NEXT FROM cur_QuaHan INTO @MaDG, @HoTen, @Email, @TenSach, @SoBanSao, @HanTra, @SoNgayTre, @Phat;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @Dem += 1;
        SET @TongPhat += @Phat;
        SET @Msg = CONCAT(@Dem, N'. Gửi ', @HoTen, N' <', ISNULL(@Email, N'chưa có email'), N'>: sách "',
                          @TenSach, N'" (bản ', @SoBanSao, N') hạn trả ', CONVERT(varchar(10), @HanTra, 103),
                          N', trễ ', @SoNgayTre, N' ngày, phạt tạm tính ',
                          FORMAT(@Phat, 'N0', 'vi-VN'), N' đ. Vui lòng trả sách sớm!');
        PRINT @Msg;
        FETCH NEXT FROM cur_QuaHan INTO @MaDG, @HoTen, @Email, @TenSach, @SoBanSao, @HanTra, @SoNgayTre, @Phat;
    END;

    CLOSE cur_QuaHan;
    DEALLOCATE cur_QuaHan;

    SET @Msg = CONCAT(N'=> Tổng: ', @Dem, N' lượt mượn quá hạn, phạt tạm tính ',
                      FORMAT(@TongPhat, 'N0', 'vi-VN'), N' đ.');
    PRINT @Msg;
END;
GO

/* =====================================================================
   PHẦN D – SQL ĐỘNG (10.2.3)
   ===================================================================== */

/* 10.2.3: Dynamic SQL – câu truy vấn được ghép lúc chạy tùy theo tham số khác NULL.
   Chạy bằng sp_executesql CÓ THAM SỐ (~ PREPARE … EXECUTE USING) → chống SQL injection.
   Cột sắp xếp chỉ nhận danh sách trắng (TenSach / NamXB / SoBanSan). */
CREATE OR ALTER PROCEDURE dbo.sp_TimSach
    @TuKhoa    nvarchar(100) = NULL,
    @MaTL      varchar(10)   = NULL,
    @NamTu     smallint      = NULL,
    @NamDen    smallint      = NULL,
    @ChiConSan bit           = 0,
    @SapXep    varchar(20)   = 'TenSach'
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @sql nvarchar(max), @OrderBy nvarchar(100), @Mau nvarchar(102);

    SET @TuKhoa = NULLIF(LTRIM(RTRIM(@TuKhoa)), N'');
    SET @MaTL   = NULLIF(LTRIM(RTRIM(@MaTL)), '');
    SET @Mau    = N'%' + @TuKhoa + N'%';

    SET @sql = N'SELECT ds.ISBN AS [ISBN],
       ds.TenSach AS [Tên sách],
       (SELECT STRING_AGG(tg.TenTG, N'', '') WITHIN GROUP (ORDER BY tg.TenTG)
          FROM dbo.DauSach_TacGia dt JOIN dbo.TacGia tg ON tg.MaTG = dt.MaTG
         WHERE dt.ISBN = ds.ISBN) AS [Tác giả],
       tl.TenTL AS [Thể loại],
       nxb.TenNXB AS [NXB],
       ds.NamXB AS [Năm XB],
       sb.SoBanSan AS [Số bản sẵn sàng]
FROM dbo.DauSach ds
JOIN dbo.TheLoai tl ON tl.MaTL = ds.MaTL
JOIN dbo.NhaXuatBan nxb ON nxb.MaNXB = ds.MaNXB
CROSS APPLY (SELECT COUNT(*) AS SoBanSan FROM dbo.BanSao bs
              WHERE bs.ISBN = ds.ISBN AND bs.TinhTrang = ''TOT''
                AND NOT EXISTS (SELECT 1 FROM dbo.ChiTietMuon ct
                                 WHERE ct.ISBN = bs.ISBN AND ct.SoBanSao = bs.SoBanSao
                                   AND ct.NgayTra IS NULL)) sb
WHERE 1 = 1';

    -- Chỉ thêm điều kiện cho tham số khác NULL; giá trị luôn đi qua tham số @p…, không ghép chuỗi
    IF @TuKhoa IS NOT NULL
        SET @sql += N'
  AND (ds.TenSach LIKE @pMau
       OR EXISTS (SELECT 1 FROM dbo.DauSach_TacGia dt2 JOIN dbo.TacGia tg2 ON tg2.MaTG = dt2.MaTG
                   WHERE dt2.ISBN = ds.ISBN AND tg2.TenTG LIKE @pMau))';
    IF @MaTL IS NOT NULL
        SET @sql += N'
  AND ds.MaTL = @pMaTL';
    IF @NamTu IS NOT NULL
        SET @sql += N'
  AND ds.NamXB >= @pNamTu';
    IF @NamDen IS NOT NULL
        SET @sql += N'
  AND ds.NamXB <= @pNamDen';
    IF @ChiConSan = 1
        SET @sql += N'
  AND sb.SoBanSan > 0';

    -- Danh sách trắng cho ORDER BY (tên cột không truyền được qua tham số)
    SET @OrderBy = CASE @SapXep
                       WHEN 'NamXB'    THEN N'ds.NamXB DESC, ds.TenSach'
                       WHEN 'SoBanSan' THEN N'sb.SoBanSan DESC, ds.TenSach'
                       ELSE                 N'ds.TenSach'
                   END;
    SET @sql += N'
ORDER BY ' + @OrderBy + N';';

    PRINT N'-- Câu SQL động được sinh ra (10.2.3):';
    PRINT @sql;

    -- 10.2.3: ~ PREPARE stmt FROM :sql; EXECUTE stmt USING :p1, :p2 …
    EXEC sys.sp_executesql
         @sql,
         N'@pMau nvarchar(102), @pMaTL varchar(10), @pNamTu smallint, @pNamDen smallint',
         @pMau = @Mau, @pMaTL = @MaTL, @pNamTu = @NamTu, @pNamDen = @NamDen;
END;
GO

PRINT N'02_chuong10.sql: đã tạo 4 hàm và 7 thủ tục.';
GO
