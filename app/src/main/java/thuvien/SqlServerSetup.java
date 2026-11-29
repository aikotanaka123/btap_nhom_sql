package thuvien;

import java.io.IOException;
import java.io.InputStream;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.Socket;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.Base64;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.Callable;
import java.util.concurrent.TimeUnit;
import java.util.function.Consumer;

/**
 * Tự sửa lỗi "không kết nối được" thường gặp nhất trên máy mới: SQL Server có cài nhưng chưa bật TCP/IP
 * (bản Express/Developer mặc định tắt), dùng cổng động, hoặc dịch vụ chưa chạy.
 * Kiểm tra không cần quyền admin (đọc registry); sửa thì chạy script PowerShell với quyền admin
 * (Windows hỏi UAC – người dùng bấm Yes). Script: resources/setup/sqlserver_tcp.ps1.
 */
final class SqlServerSetup {

    private SqlServerSetup() {
    }

    /** Một bản (instance) SQL Server cài trên máy. */
    record Instance(String name, String service, String status, String startType, boolean tcp, String port, String dynPort) {

        /** Đã sẵn sàng cho ứng dụng: dịch vụ đang chạy, bật TCP/IP, cổng tĩnh 1433. */
        boolean ready() {
            return "Running".equals(status) && tcp && "1433".equals(port.trim()) && dynPort.isBlank();
        }

        boolean fixable() {
            return !"Missing".equals(status) && !ready();
        }

        String label() {
            return "MSSQLSERVER".equals(name) ? "SQL Server (bản mặc định)" : "SQL Server (" + name + ")";
        }

        /** Các vấn đề, viết cho người dùng phổ thông. */
        List<String> problems() {
            List<String> p = new ArrayList<>();
            if (!"Running".equals(status)) {
                p.add("dịch vụ SQL Server đang tắt");
            }
            if (!tcp) {
                p.add("chưa bật kết nối TCP/IP");
            } else if (!"1433".equals(port.trim()) || !dynPort.isBlank()) {
                p.add("chưa dùng cổng 1433");
            }
            return p;
        }
    }

    static final int CANCELLED = 1223;   // ERROR_CANCELLED: người dùng bấm No ở hộp thoại UAC

    // Điểm thay thế được (dùng khi kiểm thử): mặc định gọi script thật.
    static Callable<List<Instance>> checker = SqlServerSetup::checkReal;
    static FixAction fixer = SqlServerSetup::fixReal;

    interface FixAction {
        int run(Consumer<String> progress) throws Exception;
    }

    static boolean supported() {
        return System.getProperty("os.name", "").toLowerCase(Locale.ROOT).startsWith("windows");
    }

    /** Máy chủ là chính máy này (chỉ khi đó mới tự sửa được). */
    static boolean isLocal(String server) {
        String host = server == null ? "" : server.trim().toLowerCase(Locale.ROOT);
        int cut = host.indexOf('\\');
        if (cut >= 0) {
            host = host.substring(0, cut);
        }
        cut = host.indexOf(',');
        if (cut >= 0) {
            host = host.substring(0, cut);
        }
        if (host.equals("localhost") || host.equals(".") || host.equals("127.0.0.1") || host.equals("(local)")) {
            return true;
        }
        try {
            return host.equalsIgnoreCase(InetAddress.getLocalHost().getHostName());
        } catch (IOException e) {
            return false;
        }
    }

    static List<Instance> check() throws Exception {
        return checker.call();
    }

    /** Bản sẽ được sửa: bản mặc định, rồi SQLEXPRESS, rồi bản khác (script đã sắp sẵn). null nếu chưa cài. */
    static Instance target(List<Instance> all) {
        return all == null || all.isEmpty() ? null : all.get(0);
    }

    /** Trả về mã thoát: 0 = xong, {@link #CANCELLED} = người dùng không cấp quyền, khác = lỗi. */
    static int fix(Consumer<String> progress) throws Exception {
        return fixer.run(progress);
    }

    /** Chờ cổng TCP mở (SQL Server cần vài giây sau khi khởi động lại). */
    static boolean waitForPort(String host, int port, long millis) throws InterruptedException {
        long end = System.currentTimeMillis() + millis;
        while (System.currentTimeMillis() < end) {
            try (Socket s = new Socket()) {
                s.connect(new InetSocketAddress(host, port), 1000);
                return true;
            } catch (IOException e) {
                Thread.sleep(1000);
            }
        }
        return false;
    }

    // ------------------------------------------------------------------ thực thi thật

    private static List<Instance> checkReal() throws IOException, InterruptedException {
        Path script = script();
        Process p = new ProcessBuilder(powershell(), "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass",
                "-File", script.toString(), "-Mode", "Check").redirectErrorStream(true).start();
        String out = new String(p.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        if (!p.waitFor(30, TimeUnit.SECONDS)) {
            p.destroyForcibly();
            throw new IOException("Kiểm tra SQL Server quá lâu.");
        }
        List<Instance> list = new ArrayList<>();
        for (String line : out.split("\\R")) {
            String[] f = line.trim().split("\\|", -1);
            if (f.length == 8 && f[0].equals("INSTANCE")) {
                list.add(new Instance(f[1], f[2], f[3], f[4], "1".equals(f[5]), f[6], f[7]));
            }
        }
        if (list.isEmpty() && !out.contains("NONE")) {
            throw new IOException("Không đọc được cấu hình SQL Server: " + out.trim());
        }
        return list;
    }

    private static int fixReal(Consumer<String> progress) throws IOException, InterruptedException {
        Path script = script();
        Path log = Path.of(System.getProperty("java.io.tmpdir"), "QLThuVien_sqlserver_tcp.log");
        Files.deleteIfExists(log);
        String args = "-NoProfile -ExecutionPolicy Bypass -File \"" + script + "\" -Mode Fix -LogFile \"" + log + "\"";
        // Start-Process -Verb RunAs → Windows hiện hộp thoại UAC. Lệnh đi qua -EncodedCommand để không vướng dấu nháy.
        String cmd = "$ErrorActionPreference = 'Stop'; try { "
                + "$p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru -WindowStyle Hidden "
                + "-ArgumentList '" + args.replace("'", "''") + "'; exit $p.ExitCode } catch { "
                + "$e = $_.Exception; while ($e) { if ($e -is [System.ComponentModel.Win32Exception] -and $e.NativeErrorCode -eq 1223) { exit 1223 }; "
                + "$e = $e.InnerException }; exit 1224 }";
        String encoded = Base64.getEncoder().encodeToString(cmd.getBytes(StandardCharsets.UTF_16LE));
        progress.accept("Đang chờ cấp quyền quản trị (hãy bấm Yes trên hộp thoại của Windows)…");
        Process p = new ProcessBuilder(powershell(), "-NoProfile", "-NonInteractive", "-EncodedCommand", encoded)
                .redirectErrorStream(true).start();
        p.getInputStream().readAllBytes();
        if (!p.waitFor(5, TimeUnit.MINUTES)) {
            p.destroyForcibly();
            return 1224;
        }
        if (Files.exists(log)) {
            for (String line : Files.readAllLines(log, StandardCharsets.UTF_8)) {
                String l = line.replace("\uFEFF", "").trim();
                if (l.startsWith("STEP|TCP")) {
                    progress.accept("Đã bật TCP/IP, cổng 1433.");
                } else if (l.startsWith("STEP|service")) {
                    progress.accept("Đã khởi động lại SQL Server.");
                } else if (l.startsWith("ERROR|")) {
                    progress.accept("Lỗi khi sửa: " + l.substring(6));
                }
            }
        }
        return p.exitValue();
    }

    private static String powershell() {
        Path ps = Path.of(System.getenv().getOrDefault("SystemRoot", "C:\\Windows"),
                "System32", "WindowsPowerShell", "v1.0", "powershell.exe");
        return Files.exists(ps) ? ps.toString() : "powershell.exe";
    }

    /** Chép script từ trong gói ứng dụng ra thư mục tạm để PowerShell chạy được. */
    private static Path script() throws IOException {
        Path out = Path.of(System.getProperty("java.io.tmpdir"), "QLThuVien_sqlserver_tcp.ps1");
        try (InputStream in = SqlServerSetup.class.getResourceAsStream("/setup/sqlserver_tcp.ps1")) {
            if (in == null) {
                throw new IOException("Thiếu tệp setup/sqlserver_tcp.ps1 trong gói ứng dụng.");
            }
            Files.write(out, in.readAllBytes());
        }
        return out;
    }
}
