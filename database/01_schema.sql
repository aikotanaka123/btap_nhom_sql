/* =====================================================================
   01_schema.sql – Tạo CSDL QLThuVien (Hệ thống quản lý thư viện)
   Bài tập nhóm CSDL – Chương 10. Chạy lại bao nhiêu lần cũng được.
   Thứ tự chạy: 01_schema → 02_chuong10 → 03_data → 04_queries → 05_demo
   ===================================================================== */
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;   -- bắt buộc cho chỉ mục có lọc UX_CTM_DangMuon
GO
USE master;
GO
IF DB_ID(N'QLThuVien') IS NOT NULL
BEGIN
    ALTER DATABASE QLThuVien SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QLThuVien;
END
GO
CREATE DATABASE QLThuVien COLLATE Vietnamese_CI_AS;
GO
USE QLThuVien;
GO

/* ---------- Danh mục ---------- */
CREATE TABLE dbo.TheLoai (
    MaTL   varchar(10)  NOT NULL,
    TenTL  nvarchar(50) NOT NULL,
    CONSTRAINT PK_TheLoai PRIMARY KEY (MaTL),
    CONSTRAINT UQ_TheLoai_TenTL UNIQUE (TenTL)
);

CREATE TABLE dbo.TacGia (
    MaTG     varchar(10)   NOT NULL,
    TenTG    nvarchar(100) NOT NULL,
    QuocTich nvarchar(50)  NULL,
    CONSTRAINT PK_TacGia PRIMARY KEY (MaTG)
);

CREATE TABLE dbo.NhaXuatBan (
    MaNXB  varchar(10)   NOT NULL,
    TenNXB nvarchar(100) NOT NULL,
    DiaChi nvarchar(200) NULL,
    CONSTRAINT PK_NhaXuatBan PRIMARY KEY (MaNXB),
    CONSTRAINT UQ_NhaXuatBan_TenNXB UNIQUE (TenNXB)
);

/* ---------- Sách ---------- */
CREATE TABLE dbo.DauSach (
    ISBN    varchar(13)   NOT NULL,
    TenSach nvarchar(200) NOT NULL,
    MaTL    varchar(10)   NOT NULL,
    MaNXB   varchar(10)   NOT NULL,
    NamXB   smallint      NOT NULL,
    SoTrang int           NOT NULL,
    GiaBia  decimal(10,0) NOT NULL,
    CONSTRAINT PK_DauSach PRIMARY KEY (ISBN),
    CONSTRAINT FK_DauSach_TheLoai    FOREIGN KEY (MaTL)  REFERENCES dbo.TheLoai(MaTL),
    CONSTRAINT FK_DauSach_NhaXuatBan FOREIGN KEY (MaNXB) REFERENCES dbo.NhaXuatBan(MaNXB),
    CONSTRAINT CK_DauSach_ISBN    CHECK (LEN(ISBN) = 13 AND ISBN NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_DauSach_NamXB   CHECK (NamXB BETWEEN 1900 AND 2100),
    CONSTRAINT CK_DauSach_SoTrang CHECK (SoTrang > 0),
    CONSTRAINT CK_DauSach_GiaBia  CHECK (GiaBia >= 0)
);

CREATE TABLE dbo.DauSach_TacGia (
    ISBN varchar(13) NOT NULL,
    MaTG varchar(10) NOT NULL,
    CONSTRAINT PK_DauSach_TacGia PRIMARY KEY (ISBN, MaTG),
    CONSTRAINT FK_DSTG_DauSach FOREIGN KEY (ISBN) REFERENCES dbo.DauSach(ISBN) ON DELETE CASCADE,
    CONSTRAINT FK_DSTG_TacGia  FOREIGN KEY (MaTG) REFERENCES dbo.TacGia(MaTG)
);

-- Thực thể yếu: PK = (ISBN của thực thể chủ, SoBanSao)
CREATE TABLE dbo.BanSao (
    ISBN      varchar(13) NOT NULL,
    SoBanSao  smallint    NOT NULL,
    TinhTrang varchar(10) NOT NULL CONSTRAINT DF_BanSao_TinhTrang DEFAULT ('TOT'),
    ViTriKe   varchar(10) NULL,
    NgayNhap  date        NOT NULL CONSTRAINT DF_BanSao_NgayNhap DEFAULT (CAST(GETDATE() AS date)),
    CONSTRAINT PK_BanSao PRIMARY KEY (ISBN, SoBanSao),
    CONSTRAINT FK_BanSao_DauSach FOREIGN KEY (ISBN) REFERENCES dbo.DauSach(ISBN),
    CONSTRAINT CK_BanSao_TinhTrang CHECK (TinhTrang IN ('TOT', 'HONG', 'MAT')),
    CONSTRAINT CK_BanSao_SoBanSao  CHECK (SoBanSao > 0)
);

/* ---------- Độc giả ---------- */
CREATE TABLE dbo.LoaiDocGia (
    MaLoai      varchar(10)   NOT NULL,
    TenLoai     nvarchar(30)  NOT NULL,
    SoSachToiDa tinyint       NOT NULL,
    SoNgayMuon  tinyint       NOT NULL,
    PhatMoiNgay decimal(10,0) NOT NULL,
    CONSTRAINT PK_LoaiDocGia PRIMARY KEY (MaLoai),
    CONSTRAINT UQ_LoaiDocGia_TenLoai UNIQUE (TenLoai),
    CONSTRAINT CK_LoaiDocGia_SoSachToiDa CHECK (SoSachToiDa > 0),
    CONSTRAINT CK_LoaiDocGia_SoNgayMuon  CHECK (SoNgayMuon > 0),
    CONSTRAINT CK_LoaiDocGia_PhatMoiNgay CHECK (PhatMoiNgay >= 0)
);

CREATE TABLE dbo.DocGia (
    MaDG          varchar(12)   NOT NULL,
    HoTen         nvarchar(100) NOT NULL,
    MaLoai        varchar(10)   NOT NULL,
    Email         varchar(100)  NULL,
    SoDienThoai   varchar(15)   NULL,
    NgayHetHanThe date          NOT NULL,
    TrangThaiThe  varchar(10)   NOT NULL CONSTRAINT DF_DocGia_TrangThaiThe DEFAULT ('HOAT_DONG'),
    CONSTRAINT PK_DocGia PRIMARY KEY (MaDG),
    CONSTRAINT FK_DocGia_LoaiDocGia FOREIGN KEY (MaLoai) REFERENCES dbo.LoaiDocGia(MaLoai),
    CONSTRAINT CK_DocGia_TrangThaiThe CHECK (TrangThaiThe IN ('HOAT_DONG', 'KHOA'))
);

/* ---------- Mượn trả ---------- */
CREATE TABLE dbo.PhieuMuon (
    MaPhieu  int IDENTITY(1,1) NOT NULL,
    MaDG     varchar(12) NOT NULL,
    NgayMuon date        NOT NULL CONSTRAINT DF_PhieuMuon_NgayMuon DEFAULT (CAST(GETDATE() AS date)),
    HanTra   date        NOT NULL,
    CONSTRAINT PK_PhieuMuon PRIMARY KEY (MaPhieu),
    CONSTRAINT FK_PhieuMuon_DocGia FOREIGN KEY (MaDG) REFERENCES dbo.DocGia(MaDG),
    CONSTRAINT CK_PhieuMuon_HanTra CHECK (HanTra > NgayMuon)
);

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
GO

/* ---------- Chỉ mục ---------- */
-- R5: một bản sao chỉ nằm trong tối đa 1 lượt mượn CHƯA TRẢ (khóa chính thường không làm được)
CREATE UNIQUE NONCLUSTERED INDEX UX_CTM_DangMuon
    ON dbo.ChiTietMuon (ISBN, SoBanSao)
    WHERE NgayTra IS NULL;

CREATE NONCLUSTERED INDEX IX_DauSach_MaTL    ON dbo.DauSach (MaTL);
CREATE NONCLUSTERED INDEX IX_DauSach_MaNXB   ON dbo.DauSach (MaNXB);
CREATE NONCLUSTERED INDEX IX_PhieuMuon_MaDG  ON dbo.PhieuMuon (MaDG);
CREATE NONCLUSTERED INDEX IX_DocGia_MaLoai   ON dbo.DocGia (MaLoai);
CREATE NONCLUSTERED INDEX IX_DSTG_MaTG       ON dbo.DauSach_TacGia (MaTG);
GO

PRINT N'01_schema.sql: đã tạo CSDL QLThuVien.';
GO
