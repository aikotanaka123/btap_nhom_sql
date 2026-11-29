# Bài tập nhóm CSDL – Chương 10: Hệ thống quản lý thư viện

Môn Cơ sở dữ liệu – D24CQCN01 (INT1313 03) · Nhóm: Bùi Minh Khuê (N24DCAT042), Bùi Duy Khánh (N24DCAT038)

- **Phần 1:** ERD → mô hình quan hệ → SQL Server → dữ liệu → truy vấn → chuẩn hóa.
- **Phần 2:** Chương 10 *Introduction to SQL Programming Techniques* (Elmasri & Navathe, 7th ed.), minh họa bằng T-SQL (hàm, thủ tục, cursor, SQL động) và JDBC.

Mọi nghiệp vụ nằm trong SQL Server. GUI Java chỉ là lớp vỏ để demo.

## ▶ Cách mở nhanh (không cần cài Java)

1. Máy cần có **SQL Server** (2017 trở lên, bản Express miễn phí cũng được).
2. Giải nén file nộp, giữ nguyên cấu trúc thư mục.
3. Bấm đúp **`run.exe`** ở thư mục gốc.
4. **Chỉ lần đầu, nếu SQL Server chưa bật TCP/IP** (bản Express/Developer mặc định tắt): app hiện hộp thoại *"Chưa kết nối được SQL Server"* → bấm **Tự sửa** → Windows hỏi quyền quản trị → bấm **Yes**. App tự bật TCP/IP, đặt cổng 1433, khởi động lại SQL Server rồi kết nối lại. Những lần sau mở là vào thẳng.

Ứng dụng tự kết nối tới `localhost:1433` bằng tài khoản Windows đang đăng nhập; không thấy thì tự thử `localhost\SQLEXPRESS`. Nếu máy chưa có CSDL `QLThuVien`, app **tự tạo CSDL và dữ liệu mẫu** (mất vài giây) rồi vào thẳng tab **Tra cứu sách**. `run.exe` là **một file duy nhất** chứa sẵn cả app lẫn Java, nên máy **không cần cài Java**. Lần đầu bấm, nó tự giải nén vào `%LOCALAPPDATA%\QLThuVien\` (vài giây), các lần sau mở ngay. Muốn gỡ thì xóa thư mục đó.

Nếu máy chưa cài SQL Server, app báo rõ *"Máy này chưa cài SQL Server"*. Các lỗi kết nối khác (sai máy chủ, sai cổng, sai mật khẩu…) thì tab **Cài đặt kết nối** sẽ mở ra: sửa thông số rồi bấm **Kết nối lại**. Nếu không muốn để app tự sửa, có thể tự bật TCP/IP theo mục 2 bước 1. Tài khoản Windows cần có quyền tạo CSDL; người cài SQL Server thường đã có sẵn quyền này.

Ảnh chụp nằm trong thư mục `demo/`: 01–10 là màn hình app, 11–17 là kết quả chạy `05_demo_chuong10.sql` trên SSMS, 18–22 là số dòng các bảng và Q1–Q11 trên SSMS.

## Cấu trúc

```
database/
  01_schema.sql         tạo CSDL QLThuVien (tự xóa CSDL cũ), bảng, ràng buộc, chỉ mục UNIQUE có lọc (R5)
  02_chuong10.sql       4 hàm + 7 thủ tục minh họa chương 10
  03_data.sql           dữ liệu mẫu (tạo qua thủ tục, ngày tính lùi từ hôm nay)
  04_queries.sql        view vw_LichSuMuon + truy vấn Q1–Q11
  05_demo_chuong10.sql  kịch bản demo 1–11 trên SSMS
diagrams/
  ERD_ThuVien.drawio/.png, MoHinhQuanHe_ThuVien.drawio/.png
app/                    mã nguồn GUI Java Swing + JDBC (Maven)
build_exe.ps1           build lại exe (chỉ cần khi sửa code Java)
run.exe                 BẤM ĐỂ MỞ APP – một file, chứa sẵn app + Java runtime; mã nguồn ở launcher/run.cs
demo/                   10 ảnh app + 12 ảnh SSMS (demo, số dòng, Q1–Q11)
docs/
  BaoCao.md             nội dung báo cáo, để chép vào mẫu của cô
```

## 0. Build lại exe (chỉ cần khi sửa code Java)

1. Build exe (cần JDK 17+ có `jpackage` và Maven):
   ```powershell
   powershell -ExecutionPolicy Bypass -File build_exe.ps1
   ```
   Kết quả là `run.exe` mới ở thư mục gốc (một file, chứa sẵn app + Java runtime) và thư mục `dist\QLThuVien\` (bản chưa nén, chỉ dùng trên máy build). Máy chạy exe **không cần cài Java**.
2. Mở `run.exe`. Trên máy build, nếu cạnh nó có `dist\QLThuVien\` thì `run.exe` mở thẳng bản đó, không giải nén. Ứng dụng **tự kết nối** (localhost:1433, tài khoản Windows; không thấy thì tự thử `localhost\SQLEXPRESS`), **tự tạo dữ liệu mẫu** nếu máy chủ chưa có CSDL `QLThuVien`, rồi vào thẳng tab **Tra cứu sách**. Chỉ khi không kết nối được, tab **Cài đặt kết nối** mới mở ra để chỉnh tay; thông số dùng được sẽ được nhớ cho lần sau.
3. Trước mỗi buổi demo chọn menu **Dữ liệu → Tạo lại dữ liệu mẫu** để dữ liệu về trạng thái ban đầu.

### Sửa file SQL mà không cần build lại exe

Exe **ưu tiên đọc thẳng các file trong `database/`**: nó tìm thư mục `database\` nằm cạnh `run.exe` (xem `SqlFiles.java`). Nếu không tìm thấy, ví dụ khi chỉ copy riêng `run.exe` sang máy khác, exe dùng bản SQL chép sẵn bên trong lúc build.

| Sửa file | Để exe hiện thay đổi |
|---|---|
| `04_queries.sql`, phần Q1–Q11 | Chuyển sang tab khác rồi quay lại tab **Báo cáo thống kê** (tab này đọc lại file mỗi lần mở) |
| `03_data.sql` (sách mượn, tên người mượn, thêm hay xóa độc giả…) | **Dữ liệu → Tạo lại dữ liệu mẫu**, rồi mở tab **Mượn – trả sách** |
| `01_schema.sql`, `02_chuong10.sql`, view trong `04_queries.sql` | **Dữ liệu → Tạo lại dữ liệu mẫu** |

Sửa dữ liệu trực tiếp trên SSMS (`INSERT`/`UPDATE`/`DELETE`) thì không cần làm gì: các tab đọc lại dữ liệu từ SQL Server mỗi lần mở. Lưu ý **Tạo lại dữ liệu mẫu** xóa toàn bộ dữ liệu hiện có rồi nạp lại từ các file 01 → 04. Bật **Hiển thị → Chi tiết kỹ thuật** thì nhật ký sẽ ghi đường dẫn file SQL đang dùng.

Nếu đổi tên cột của `vw_LichSuMuon`, tab Mượn – trả sẽ lỗi, vì câu SELECT trong `MuonTraPanel.java` gọi đúng tên các cột này.

Yêu cầu duy nhất: SQL Server phải bật TCP/IP cổng 1433 (app tự đề nghị bật nếu chưa có, hoặc làm tay theo mục 2, bước 1). Tài khoản Windows đang đăng nhập cần có quyền tạo CSDL; người cài SQL Server thường đã có sẵn quyền này.

## 1. Chạy phần CSDL bằng SSMS (SQL Server 2017 trở lên)

Chạy **lần lượt** trên SSMS (mở file → Execute):

1. `01_schema.sql`
2. `02_chuong10.sql`
3. `03_data.sql`
4. `04_queries.sql`
5. `05_demo_chuong10.sql`: bôi đen và chạy **từng khối** theo thứ tự 1 → 11, xem cả tab **Messages** (các dòng PRINT).

Muốn đưa dữ liệu về trạng thái ban đầu thì chạy lại 01 → 04.

Hoặc dùng `sqlcmd` (tham số `-C` để tin chứng chỉ, `-f 65001` để đọc UTF-8):

```bash
cd database
sqlcmd -S localhost -E -C -f 65001 -i 01_schema.sql -i 02_chuong10.sql -i 03_data.sql -i 04_queries.sql
sqlcmd -S localhost -E -C -f 65001 -i 05_demo_chuong10.sql -o demo_output.txt
```

> Lưu ý: `sqlcmd` bản 17+ khi in ra console có thể làm lỗi tiếng Việt và ẩn chữ trong ngoặc vuông (`[KHÓA]`). Ghi ra file bằng `-o` hoặc dùng SSMS sẽ thấy đúng.

## 2. Chuẩn bị cho GUI: TCP/IP 1433 và SQL Server Authentication

1. **Bật TCP/IP** (exe làm được việc này tự động, xem phần Cách mở nhanh; dưới đây là cách làm tay): *SQL Server Configuration Manager → SQL Server Network Configuration → Protocols for MSSQLSERVER → TCP/IP → Enabled*. Ở tab *IP Addresses*, mục *IPAll*: đặt `TCP Port = 1433`. Sau đó restart dịch vụ SQL Server.
2. **Bật Mixed Mode:** SSMS → chuột phải server → *Properties → Security → SQL Server and Windows Authentication mode* → restart dịch vụ.
3. **Tài khoản đăng nhập:** dùng `sa` (*Security → Logins → sa → Status: Enabled*, đặt mật khẩu), hoặc tạo login riêng:
   ```sql
   CREATE LOGIN tv_app WITH PASSWORD = 'MatKhauManh@123', CHECK_POLICY = OFF;
   USE QLThuVien; CREATE USER tv_app FOR LOGIN tv_app; ALTER ROLE db_owner ADD MEMBER tv_app;
   ```
   (Chạy lại `01_schema.sql` sẽ xóa user này, nên cần tạo lại user sau mỗi lần chạy.)

## 3. Chạy GUI Java

Yêu cầu: JDK 17 trở lên, Maven 3.8 trở lên.

```bash
cd app
mvn package
java -jar target/thuvien-gui-1.0-jar-with-dependencies.jar
```

Tab **Cài đặt kết nối** (chỉ cần khi tự kết nối thất bại): máy chủ `localhost`, cổng `1433`, tên dữ liệu `QLThuVien`. Giữ tick **Đăng nhập bằng tài khoản Windows**, hoặc bỏ tick để nhập tên đăng nhập/mật khẩu. Nếu cài SQL Server Express (instance có tên), điền máy chủ `localhost\SQLEXPRESS` và **để trống ô Cổng**. Khi chạy bằng `java -jar` mà muốn dùng Windows Authentication thì thêm `-Djava.library.path=target/native`. Có thể điền sẵn bằng biến môi trường `TV_SERVER`, `TV_PORT`, `TV_DB`, `TV_USER`, `TV_PASSWORD`.

Giao diện dùng từ ngữ thông thường cho người dùng phổ thông. Khi demo Chương 10, bật menu **Hiển thị → Chi tiết kỹ thuật** (Ctrl+Shift+T) để hiện câu SQL động, tên thủ tục, mã Q1–Q11 và mã lỗi 50xxx.

| Tab | Chức năng | Đối tượng SQL gọi tới |
|---|---|---|
| Tra cứu sách | lọc → bảng kết quả; chọn sách → từng cuốn của sách đó; (chế độ kỹ thuật) khung hiện **câu SQL động** | `sp_TimSach`, `fn_TraCuuBanSao` |
| Mượn – trả sách | chọn độc giả → thông tin thẻ + sách đã/đang mượn; chọn sách từ danh sách → **Mượn**; chọn cuốn chưa trả → **Trả** (chọn tình trạng) | `sp_MuonSach`, `sp_TraSach`, `vw_LichSuMuon`, `fn_SoSachDangMuon`, `fn_XepHangDocGia`, `fn_TraCuuBanSao` |
| Nhắc trả & khóa thẻ (cursor) | Lập danh sách nhắc trả, Khóa thẻ người trễ quá N ngày, Mở khóa; khung thông báo hiện các dòng PRINT | `sp_BaoCaoQuaHan`, `sp_KhoaTheQuaHan`, `sp_MoKhoaThe` |
| Báo cáo thống kê | Q1–Q11 (đọc lại từ `database/04_queries.sql` mỗi lần mở tab), bấm là chạy → JTable dựng bằng `ResultSetMetaData` | `04_queries.sql` |

Nguyên tắc: GUI chỉ dùng `PreparedStatement` (tham số `?`) và `CallableStatement` (`{call …}` + tham số OUT). Các dòng PRINT đọc qua `SQLWarning`. Lỗi `THROW 50xxx` được hiện bằng hộp thoại (`SQLException.getErrorCode()`); các lỗi kết nối thường gặp (sai mật khẩu, chưa có CSDL, chưa bật TCP/IP) được đổi sang câu dễ hiểu. GUI không bao giờ ghép chuỗi SQL từ dữ liệu người dùng.

## 4. Sơ đồ draw.io

Đã có sẵn `ERD_ThuVien.png` và `MoHinhQuanHe_ThuVien.png` (scale 2×, có nhúng sơ đồ nên mở lại được bằng draw.io). Nếu sửa sơ đồ, xuất lại bằng draw.io desktop:

```powershell
& "<thư mục draw.io>\draw.io.exe" --export --format png --scale 2 --border 20 --embed-diagram --output diagrams\ERD_ThuVien.png diagrams\ERD_ThuVien.drawio
```

## 5. Bảng mã lỗi

| Mã | Thủ tục | Ý nghĩa |
|---|---|---|
| 50001 / 50002 | `sp_ThemBanSao` | đầu sách không tồn tại / số lượng ≤ 0 |
| 50010 | `sp_MuonSach` | không có độc giả |
| 50011 / 50012 / 50013 | `sp_MuonSach` | thẻ bị khóa (R1) / thẻ hết hạn (R2) / đang nợ quá hạn (R3) |
| 50014 / 50015 | `sp_MuonSach` | danh sách ISBN rỗng / ISBN sai |
| 50016 / 50017 | `sp_MuonSach` | vượt số sách tối đa (R4) / hết bản sẵn sàng (R6) |
| 50020 / 50021 / 50022 / 50023 | `sp_TraSach` | tình trạng sai / phiếu không có sách này / đã trả rồi / ngày trả trước ngày mượn (R9) |
| 50040 / 50041 / 50042 | `sp_MoKhoaThe` | không có độc giả / thẻ đang hoạt động / còn nợ quá hạn (R10) |
| 2601 | chỉ mục `UX_CTM_DangMuon` | một bản sao có 2 lượt mượn chưa trả (R5) |
