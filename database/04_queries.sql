/* =====================================================================
   04_queries.sql – View vw_LichSuMuon + truy vấn Q1–Q11
   Chạy sau 03_data.sql.
   ===================================================================== */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
USE QLThuVien;
GO

-- View lịch sử mượn trả (dùng cho Q11 và GUI)
CREATE OR ALTER VIEW dbo.vw_LichSuMuon
AS
SELECT  pm.MaPhieu,
        dg.MaDG,
        dg.HoTen,
        ct.ISBN,
        ds.TenSach,
        ct.SoBanSao,
        pm.NgayMuon,
        pm.HanTra,
        ct.NgayTra,
        TrangThai = CASE
                        WHEN ct.NgayTra IS NOT NULL                  THEN N'Đã trả'
                        WHEN pm.HanTra < CAST(GETDATE() AS date)     THEN N'Quá hạn'
                        ELSE N'Đang mượn'
                    END,
        ct.TienPhat
FROM dbo.ChiTietMuon ct
JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
JOIN dbo.DocGia    dg ON dg.MaDG    = pm.MaDG
JOIN dbo.DauSach   ds ON ds.ISBN    = ct.ISBN;
GO

/* Q1 – Sách đang được mượn và hạn trả
   Kỹ thuật: JOIN nhiều bảng + hàm fn_SoNgayQuaHan */
SELECT  dg.HoTen                                   AS [Độc giả],
        ds.TenSach                                 AS [Tên sách],
        ct.SoBanSao                                AS [Bản số],
        pm.NgayMuon                                AS [Ngày mượn],
        pm.HanTra                                  AS [Hạn trả],
        dbo.fn_SoNgayQuaHan(pm.HanTra, NULL)       AS [Số ngày quá hạn]
FROM dbo.ChiTietMuon ct
JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu
JOIN dbo.DocGia    dg ON dg.MaDG    = pm.MaDG
JOIN dbo.DauSach   ds ON ds.ISBN    = ct.ISBN
WHERE ct.NgayTra IS NULL
ORDER BY pm.HanTra, dg.HoTen;
GO

/* Q2 – Số lượt mượn theo thể loại (kể cả thể loại 0 lượt)
   Kỹ thuật: LEFT JOIN, GROUP BY */
SELECT  tl.TenTL            AS [Thể loại],
        COUNT(DISTINCT ds.ISBN) AS [Số đầu sách],
        COUNT(ct.MaPhieu)   AS [Số lượt mượn]
FROM dbo.TheLoai tl
LEFT JOIN dbo.DauSach     ds ON ds.MaTL = tl.MaTL
LEFT JOIN dbo.ChiTietMuon ct ON ct.ISBN = ds.ISBN
GROUP BY tl.MaTL, tl.TenTL
ORDER BY [Số lượt mượn] DESC, tl.TenTL;
GO

/* Q3 – Đầu sách có ≥ 2 tác giả
   Kỹ thuật: GROUP BY … HAVING, STRING_AGG */
SELECT  ds.TenSach                                                   AS [Tên sách],
        COUNT(*)                                                     AS [Số tác giả],
        STRING_AGG(tg.TenTG, N', ') WITHIN GROUP (ORDER BY tg.TenTG) AS [Các tác giả]
FROM dbo.DauSach ds
JOIN dbo.DauSach_TacGia dt ON dt.ISBN = ds.ISBN
JOIN dbo.TacGia         tg ON tg.MaTG = dt.MaTG
GROUP BY ds.ISBN, ds.TenSach
HAVING COUNT(*) >= 2;
GO

/* Q4 – Độc giả chưa từng mượn
   Kỹ thuật: NOT EXISTS */
SELECT  dg.MaDG     AS [Mã ĐG],
        dg.HoTen    AS [Họ tên],
        ldg.TenLoai AS [Loại độc giả]
FROM dbo.DocGia dg
JOIN dbo.LoaiDocGia ldg ON ldg.MaLoai = dg.MaLoai
WHERE NOT EXISTS (SELECT 1 FROM dbo.PhieuMuon pm WHERE pm.MaDG = dg.MaDG);
GO

/* Q5 – Độc giả đang nợ quá hạn + phạt tạm tính
   Kỹ thuật: GROUP BY + hàm */
SELECT  dg.MaDG                                                    AS [Mã ĐG],
        dg.HoTen                                                   AS [Họ tên],
        COUNT(*)                                                   AS [Số cuốn quá hạn],
        MAX(dbo.fn_SoNgayQuaHan(pm.HanTra, NULL))                  AS [Trễ nhiều nhất (ngày)],
        SUM(dbo.fn_SoNgayQuaHan(pm.HanTra, NULL) * ldg.PhatMoiNgay) AS [Phạt tạm tính (đ)]
FROM dbo.ChiTietMuon ct
JOIN dbo.PhieuMuon  pm  ON pm.MaPhieu = ct.MaPhieu
JOIN dbo.DocGia     dg  ON dg.MaDG    = pm.MaDG
JOIN dbo.LoaiDocGia ldg ON ldg.MaLoai = dg.MaLoai
WHERE ct.NgayTra IS NULL AND pm.HanTra < CAST(GETDATE() AS date)
GROUP BY dg.MaDG, dg.HoTen
ORDER BY [Phạt tạm tính (đ)] DESC;
GO

/* Q6 – Độc giả đã mượn TẤT CẢ sách của một tác giả (Robert C. Martin – TG05)
   Kỹ thuật: PHÉP CHIA bằng NOT EXISTS lồng
   "Không tồn tại sách nào của tác giả mà độc giả chưa từng mượn" */
DECLARE @MaTG varchar(10) = 'TG05';
SELECT  dg.MaDG  AS [Mã ĐG],
        dg.HoTen AS [Họ tên],
        (SELECT TenTG FROM dbo.TacGia WHERE MaTG = @MaTG) AS [Đã mượn đủ sách của]
FROM dbo.DocGia dg
WHERE NOT EXISTS (
        SELECT 1 FROM dbo.DauSach_TacGia dt
        WHERE dt.MaTG = @MaTG
          AND NOT EXISTS (
                SELECT 1
                FROM dbo.PhieuMuon pm
                JOIN dbo.ChiTietMuon ct ON ct.MaPhieu = pm.MaPhieu
                WHERE pm.MaDG = dg.MaDG AND ct.ISBN = dt.ISBN));
GO

/* Q7 – Top 3 sách được mượn nhiều nhất
   Kỹ thuật: TOP … WITH TIES */
SELECT TOP (3) WITH TIES
        ds.TenSach  AS [Tên sách],
        COUNT(*)    AS [Số lượt mượn]
FROM dbo.ChiTietMuon ct
JOIN dbo.DauSach ds ON ds.ISBN = ct.ISBN
GROUP BY ds.ISBN, ds.TenSach
ORDER BY COUNT(*) DESC;
GO

/* Q8 – Tiền phạt đã thu theo loại độc giả
   Kỹ thuật: LEFT JOIN nhiều bảng (loại không có phạt vẫn hiện 0) */
SELECT  ldg.TenLoai                  AS [Loại độc giả],
        COUNT(ct.NgayTra)            AS [Số cuốn đã trả],
        ISNULL(SUM(ct.TienPhat), 0)  AS [Tiền phạt đã thu (đ)]
FROM dbo.LoaiDocGia ldg
LEFT JOIN dbo.DocGia      dg ON dg.MaLoai  = ldg.MaLoai
LEFT JOIN dbo.PhieuMuon   pm ON pm.MaDG    = dg.MaDG
LEFT JOIN dbo.ChiTietMuon ct ON ct.MaPhieu = pm.MaPhieu AND ct.NgayTra IS NOT NULL
GROUP BY ldg.MaLoai, ldg.TenLoai
ORDER BY [Tiền phạt đã thu (đ)] DESC;
GO

/* Q9 – Đầu sách không còn bản sẵn sàng
   Kỹ thuật: NOT EXISTS + hàm trả về bảng fn_TraCuuBanSao */
SELECT  ds.ISBN    AS [ISBN],
        ds.TenSach AS [Tên sách],
        (SELECT COUNT(*) FROM dbo.BanSao bs WHERE bs.ISBN = ds.ISBN) AS [Tổng số bản]
FROM dbo.DauSach ds
WHERE NOT EXISTS (SELECT 1 FROM dbo.fn_TraCuuBanSao(ds.ISBN) f
                  WHERE f.MaTrangThai = 'SAN_SANG');
GO

/* Q10 – Sách có số lượt mượn lớn hơn trung bình
   Kỹ thuật: CTE + truy vấn con */
WITH LuotMuon AS (
    SELECT ds.ISBN, ds.TenSach, COUNT(ct.MaPhieu) AS SoLuot
    FROM dbo.DauSach ds
    LEFT JOIN dbo.ChiTietMuon ct ON ct.ISBN = ds.ISBN
    GROUP BY ds.ISBN, ds.TenSach
)
SELECT  TenSach AS [Tên sách],
        SoLuot  AS [Số lượt mượn],
        CAST((SELECT AVG(CAST(SoLuot AS decimal(6,2))) FROM LuotMuon) AS decimal(6,2)) AS [Trung bình]
FROM LuotMuon
WHERE SoLuot > (SELECT AVG(CAST(SoLuot AS decimal(6,2))) FROM LuotMuon)
ORDER BY SoLuot DESC, TenSach;
GO

/* Q11 – Lịch sử mượn trả
   Kỹ thuật: VIEW */
SELECT  MaPhieu   AS [Mã phiếu],
        HoTen     AS [Độc giả],
        TenSach   AS [Tên sách],
        SoBanSao  AS [Bản số],
        NgayMuon  AS [Ngày mượn],
        HanTra    AS [Hạn trả],
        NgayTra   AS [Ngày trả],
        TrangThai AS [Trạng thái],
        TienPhat  AS [Tiền phạt]
FROM dbo.vw_LichSuMuon
ORDER BY MaPhieu, ISBN, SoBanSao;
GO
