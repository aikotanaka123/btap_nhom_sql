package thuvien;

import javax.swing.*;
import java.awt.*;
import java.io.IOException;
import java.sql.SQLException;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutionException;
import java.util.function.Consumer;
import java.util.prefs.Preferences;

/**
 * Tab "Cài đặt kết nối". Bình thường người dùng không cần mở tab này:
 * khi khởi động, {@link #autoConnect()} tự kết nối bằng thiết lập đã lưu (mặc định localhost:1433,
 * tài khoản Windows), tự thử localhost\SQLEXPRESS nếu không thấy máy chủ, và tự tạo dữ liệu mẫu
 * (01_schema → 04_queries) nếu máy chủ chưa có CSDL QLThuVien. Chỉ khi tất cả đều thất bại
 * thì tab này mới được mở ra để người dùng chỉnh tay.
 * Mọi việc chạy trên luồng nền (SwingWorker) để cửa sổ không bị treo.
 */
final class ConnectPanel extends JPanel {

    private static final String[] SCRIPTS = {
            "01_schema.sql", "02_chuong10.sql", "03_data.sql", "04_queries.sql"};
    private static final String[] STEPS = {
            "Tạo cấu trúc dữ liệu", "Tạo các chức năng mượn – trả", "Nạp dữ liệu mẫu", "Tạo các báo cáo thống kê"};

    /** Thông số kết nối, chụp lại từ form trên luồng giao diện rồi mới dùng ở luồng nền. */
    private record Cfg(String server, Integer port, String db, boolean win, String user, String pass) {
        Cfg withServer(String s, Integer p) {
            return new Cfg(s, p, db, win, user, pass);
        }
    }

    private static final Preferences PREFS = Preferences.userNodeForPackage(ConnectPanel.class);

    private final JTextField server = new JTextField(setting("TV_SERVER", "server", "localhost"), 20);
    private final JTextField port = new JTextField(setting("TV_PORT", "port", "1433"), 6);
    private final JTextField db = new JTextField(setting("TV_DB", "db", "QLThuVien"), 20);
    private final JCheckBox winAuth = new JCheckBox("Đăng nhập bằng tài khoản Windows (không cần mật khẩu)",
            System.getenv("TV_USER") == null && PREFS.getBoolean("win", true));
    private final JTextField user = new JTextField(setting("TV_USER", "user", "sa"), 20);
    private final JPasswordField pass = new JPasswordField(env("TV_PASSWORD", ""), 20);
    private final JLabel status = new JLabel(" ");
    private final JTextArea log = Ui.logArea(10);
    private final JButton btnConnect = new JButton("Kết nối lại");
    private final JButton btnSetup = new JButton("Tạo lại dữ liệu mẫu");
    private final Runnable onConnected;
    private final Runnable onDisconnected;

    ConnectPanel(Runnable onConnected, Runnable onDisconnected) {
        super(new BorderLayout(8, 8));
        this.onConnected = onConnected;
        this.onDisconnected = onDisconnected;
        setBorder(BorderFactory.createEmptyBorder(12, 12, 12, 12));

        JPanel form = new JPanel(new GridBagLayout());
        GridBagConstraints g = new GridBagConstraints();
        g.insets = new Insets(5, 6, 5, 6);
        g.anchor = GridBagConstraints.WEST;

        JLabel title = new JLabel("Cài đặt kết nối dữ liệu");
        title.setFont(title.getFont().deriveFont(Font.BOLD, 20f));
        g.gridx = 0;
        g.gridy = 0;
        g.gridwidth = 2;
        form.add(title, g);
        g.gridy++;
        form.add(new JLabel("<html>Ứng dụng tự kết nối khi khởi động. Chỉ cần sửa các ô dưới đây "
                + "nếu không kết nối được, rồi bấm <b>Kết nối lại</b>.</html>"), g);
        g.gridwidth = 1;

        String[] labels = {"Máy chủ", "Cổng", "Tên dữ liệu", "", "Tên đăng nhập", "Mật khẩu"};
        JComponent[] fields = {server, port, db, winAuth, user, pass};
        for (int i = 0; i < labels.length; i++) {
            g.gridx = 0;
            g.gridy++;
            form.add(new JLabel(labels[i]), g);
            g.gridx = 1;
            form.add(fields[i], g);
        }
        server.setToolTipText("Thường là localhost. Nếu cài SQL Server Express, thử localhost\\SQLEXPRESS và để trống ô Cổng.");
        port.setToolTipText("Mặc định 1433. Để trống nếu máy chủ có dạng tên\\instance.");

        JPanel buttons = new JPanel(new FlowLayout(FlowLayout.LEFT, 0, 0));
        buttons.add(btnConnect);
        buttons.add(Box.createHorizontalStrut(10));
        buttons.add(btnSetup);
        g.gridx = 1;
        g.gridy++;
        form.add(buttons, g);
        g.gridy++;
        g.gridx = 0;
        g.gridwidth = 2;
        status.setFont(status.getFont().deriveFont(Font.BOLD, 14f));
        form.add(status, g);
        g.gridy++;
        form.add(new JLabel("<html><i>Trước mỗi buổi demo nên chọn menu <b>Dữ liệu → Tạo lại dữ liệu mẫu</b> "
                + "để dữ liệu về trạng thái ban đầu.</i></html>"), g);
        g.gridy++;
        form.add(Ui.techOnly(new JLabel("<html><i>JDBC URL: jdbc:sqlserver://máy-chủ:cổng;databaseName=…;"
                + "encrypt=true;trustServerCertificate=true – Tạo lại dữ liệu mẫu chạy 01_schema → 04_queries.</i></html>")), g);

        add(form, BorderLayout.NORTH);
        add(Ui.scroll(log, "Tiến trình"), BorderLayout.CENTER);

        winAuth.addActionListener(e -> syncAuth());
        syncAuth();
        btnConnect.addActionListener(e -> autoConnect());
        pass.addActionListener(e -> btnConnect.doClick());   // Enter ở ô mật khẩu = Kết nối lại
        btnSetup.addActionListener(e -> setup());
    }

    // ------------------------------------------------------------------
    // Tự động kết nối
    // ------------------------------------------------------------------

    /** Kết nối ở nền; tự thử SQLEXPRESS và tự tạo dữ liệu mẫu khi cần. Gọi lúc khởi động và khi bấm Kết nối lại. */
    void autoConnect() {
        Cfg cfg;
        try {
            cfg = readForm();
        } catch (IllegalArgumentException e) {
            setStatus(false, "✖ " + e.getMessage());
            onDisconnected.run();
            return;
        }
        onDisconnected.run();
        log.setText("");
        busy(true, "⏳ Đang kết nối tới dữ liệu thư viện…");

        new SwingWorker<Cfg, String>() {
            /** Cấu hình SQL Server trên máy, chỉ đọc khi không kết nối được tới máy chủ cục bộ. */
            private volatile List<SqlServerSetup.Instance> diag;

            @Override
            protected Cfg doInBackground() throws Exception {
                try {
                    return attempt(cfg, line -> publish(line));
                } catch (SQLException e) {
                    if (isUnreachable(e) && SqlServerSetup.supported() && SqlServerSetup.isLocal(cfg.server())) {
                        publish("Đang kiểm tra SQL Server trên máy này…");
                        try {
                            diag = SqlServerSetup.check();
                        } catch (Exception ignored) {
                            diag = null;        // không kiểm tra được thì báo lỗi kết nối như thường
                        }
                    }
                    throw e;
                }
            }

            @Override
            protected void process(List<String> lines) {
                lines.forEach(l -> Ui.log(log, l));
            }

            @Override
            protected void done() {
                busy(false, null);
                try {
                    succeed(get());
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                } catch (ExecutionException e) {
                    fail(e.getCause(), "✖ Chưa kết nối được – hãy kiểm tra các ô bên dưới rồi bấm Kết nối lại.");
                    if (diag != null) {
                        offerFix(diag);
                    }
                }
            }
        }.execute();
    }

    // ------------------------------------------------------------------
    // Tự bật TCP/IP cho SQL Server trên máy này
    // ------------------------------------------------------------------

    /** Không kết nối được tới máy này: nếu SQL Server chưa cài / chưa bật TCP/IP thì báo rõ và đề nghị tự sửa. */
    private void offerFix(List<SqlServerSetup.Instance> all) {
        SqlServerSetup.Instance t = SqlServerSetup.target(all);
        if (t == null) {
            Ui.log(log, "✖ Máy này chưa cài SQL Server.");
            setStatus(false, "✖ Máy này chưa cài SQL Server. Hãy cài SQL Server (bản Express miễn phí) rồi mở lại ứng dụng.");
            return;
        }
        if (!t.fixable()) {
            return;                                 // SQL Server đã sẵn sàng: lỗi do thông số nhập sai
        }
        String why = String.join(" và ", t.problems());
        Ui.log(log, "Tìm thấy " + t.label() + " nhưng " + why + ".");
        Object[] options = {"Tự sửa", "Để sau"};
        int ok = JOptionPane.showOptionDialog(this,
                "Máy này có " + t.label() + " nhưng " + why + ",\nnên ứng dụng chưa kết nối được.\n\n"
                        + "Ứng dụng có thể tự sửa: bật kết nối TCP/IP, đặt cổng 1433 và khởi động lại SQL Server.\n"
                        + "Windows sẽ hỏi quyền quản trị – hãy bấm Yes.\n\nTự sửa ngay?",
                "Chưa kết nối được SQL Server", JOptionPane.YES_NO_OPTION, JOptionPane.QUESTION_MESSAGE,
                null, options, options[0]);
        if (ok == 0) {
            runFix();
        } else {
            Ui.log(log, "Chưa sửa. Có thể bấm Kết nối lại để được hỏi lại, hoặc tự bật TCP/IP theo README mục 2.");
        }
    }

    private void runFix() {
        onDisconnected.run();
        busy(true, "⏳ Đang bật TCP/IP và khởi động lại SQL Server… (bấm Yes nếu Windows hỏi quyền)");
        new SwingWorker<Integer, String>() {
            @Override
            protected Integer doInBackground() throws Exception {
                int code = SqlServerSetup.fix(line -> publish(line));
                if (code == 0) {
                    publish("Đang chờ SQL Server khởi động xong…");
                    if (!SqlServerSetup.waitForPort("localhost", 1433, 60_000)) {
                        publish("SQL Server khởi động chậm, vẫn thử kết nối…");
                    }
                }
                return code;
            }

            @Override
            protected void process(List<String> lines) {
                lines.forEach(l -> Ui.log(log, l));
            }

            @Override
            protected void done() {
                busy(false, null);
                int code;
                try {
                    code = get();
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    return;
                } catch (ExecutionException e) {
                    Ui.log(log, "✖ Không tự sửa được: " + e.getCause().getMessage());
                    setStatus(false, "✖ Không tự sửa được – hãy bật TCP/IP theo README mục 2.");
                    return;
                }
                if (code == 0) {
                    Ui.log(log, "✔ Đã bật TCP/IP cổng 1433 cho SQL Server. Đang kết nối lại…");
                    server.setText("localhost");    // script đã đặt cổng tĩnh 1433 cho bản SQL Server này
                    port.setText("1433");
                    autoConnect();
                } else if (code == SqlServerSetup.CANCELLED) {
                    Ui.log(log, "✖ Chưa được cấp quyền quản trị nên chưa sửa được.");
                    setStatus(false, "✖ Chưa được cấp quyền quản trị. Bấm Kết nối lại để thử lần nữa.");
                } else {
                    setStatus(false, "✖ Không tự sửa được (mã " + code + ") – hãy bật TCP/IP theo README mục 2.");
                }
            }
        }.execute();
    }

    /** Chạy ở luồng nền. Trả về thông số đã kết nối thành công (có thể khác thông số ban đầu). */
    private Cfg attempt(Cfg cfg, Consumer<String> progress) throws SQLException {
        try {
            return openOrCreate(cfg, progress);
        } catch (SQLException e) {
            // Không thấy máy chủ ở localhost:1433 → thử bản SQL Server Express (instance có tên, cổng động)
            if (isUnreachable(e) && "localhost".equalsIgnoreCase(cfg.server())) {
                progress.accept("Không thấy máy chủ ở localhost:" + (cfg.port() == null ? "" : cfg.port())
                        + ", thử SQL Server Express…");
                try {
                    return openOrCreate(cfg.withServer("localhost\\SQLEXPRESS", null), progress);
                } catch (SQLException ignored) {
                    // báo lỗi gốc, dễ hiểu hơn
                }
            }
            throw e;
        }
    }

    private Cfg openOrCreate(Cfg cfg, Consumer<String> progress) throws SQLException {
        try {
            open(cfg, cfg.db());
            return cfg;
        } catch (SQLException e) {
            if (e.getErrorCode() != 4060) {        // 4060: không mở được CSDL
                throw e;
            }
            // Chỉ tự tạo khi CSDL thật sự CHƯA tồn tại (không xóa nhầm CSDL mà mình chỉ thiếu quyền truy cập)
            open(cfg, "master");
            Object id = Db.query("SELECT DB_ID(?)", cfg.db()).firstTable().getValueAt(0, 0);
            if (id != null) {
                // CSDL CÓ tồn tại nhưng tài khoản này không mở được → lỗi quyền truy cập (916),
                // không phải "chưa có dữ liệu" (để người dùng không bấm Tạo lại dữ liệu mẫu làm mất dữ liệu)
                Db.close();
                throw new SQLException("Tài khoản không có quyền truy cập CSDL " + cfg.db() + ": " + e.getMessage(),
                        "28000", 916, e);
            }
            progress.accept("Máy chủ chưa có dữ liệu thư viện – đang tạo dữ liệu mẫu lần đầu…");
            runScripts(progress);
            open(cfg, cfg.db());
            return cfg;
        }
    }

    private static boolean isUnreachable(SQLException e) {
        String m = e.getMessage() == null ? "" : e.getMessage().toLowerCase(Locale.ROOT);
        return "08S01".equals(e.getSQLState()) || m.contains("tcp/ip connection");
    }

    private static void open(Cfg c, String database) throws SQLException {
        if (c.win()) {
            Db.connect(c.server(), c.port(), database, null, null);
        } else {
            Db.connect(c.server(), c.port(), database, c.user(), c.pass());
        }
    }

    private void succeed(Cfg used) {
        // Ghi lại thông số dùng được (VD đã tự chuyển sang SQLEXPRESS) để lần sau kết nối ngay
        server.setText(used.server());
        port.setText(used.port() == null ? "" : String.valueOf(used.port()));
        PREFS.put("server", used.server());
        PREFS.put("port", port.getText());
        PREFS.put("db", used.db());
        PREFS.putBoolean("win", used.win());
        PREFS.put("user", used.user());           // không lưu mật khẩu
        Ui.log(log, "✔ Đã kết nối.");
        setStatus(true, "✔ Đã kết nối tới dữ liệu thư viện.");
        onConnected.run();
    }

    private void fail(Throwable cause, String statusText) {
        Db.close();
        onDisconnected.run();
        setStatus(false, statusText);
        String why = cause instanceof SQLException se ? Ui.friendly(se) : String.valueOf(cause.getMessage());
        Ui.log(log, "✖ " + why.replace("\n", " "));
        if (Ui.tech() && cause instanceof SQLException se) {
            Ui.log(log, "[Chi tiết kỹ thuật] Mã lỗi " + se.getErrorCode() + ": " + se.getMessage());
        }
    }

    // ------------------------------------------------------------------
    // Tạo lại dữ liệu mẫu (xóa dữ liệu hiện có)
    // ------------------------------------------------------------------

    void setup() {
        int ok = JOptionPane.showConfirmDialog(this,
                "Toàn bộ dữ liệu thư viện hiện có sẽ bị XÓA và thay bằng dữ liệu mẫu ban đầu.\nBạn có chắc muốn tiếp tục?",
                "Tạo lại dữ liệu mẫu", JOptionPane.OK_CANCEL_OPTION, JOptionPane.WARNING_MESSAGE);
        if (ok != JOptionPane.OK_OPTION) {
            return;
        }
        Cfg cfg;
        try {
            cfg = readForm();
        } catch (IllegalArgumentException e) {
            JOptionPane.showMessageDialog(this, e.getMessage(), "Kiểm tra lại thông tin", JOptionPane.WARNING_MESSAGE);
            return;
        }
        onDisconnected.run();
        log.setText("");
        busy(true, "⏳ Đang tạo lại dữ liệu mẫu, vui lòng chờ…");

        new SwingWorker<Cfg, String>() {
            @Override
            protected Cfg doInBackground() throws Exception {
                open(cfg, "master");
                runScripts(line -> publish(line));
                open(cfg, cfg.db());
                return cfg;
            }

            @Override
            protected void process(List<String> lines) {
                lines.forEach(l -> Ui.log(log, l));
            }

            @Override
            protected void done() {
                busy(false, null);
                try {
                    Cfg used = get();
                    Ui.log(log, "✔ Dữ liệu thư viện đã về trạng thái ban đầu.");
                    succeed(used);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                } catch (ExecutionException e) {
                    fail(e.getCause(), "✖ Tạo dữ liệu mẫu thất bại.");
                }
            }
        }.execute();
    }

    /** Chạy 01 → 04 trên kết nối hiện tại (đang ở master). Luồng nền. */
    private static void runScripts(Consumer<String> progress) throws SQLException {
        boolean techLog = Ui.tech();
        for (int i = 0; i < SCRIPTS.length; i++) {
            progress.accept("Bước " + (i + 1) + "/" + SCRIPTS.length + ": " + STEPS[i] + "…"
                    + (techLog ? "  (" + SqlFiles.source(SCRIPTS[i]) + ")" : ""));
            List<String> msgs = Db.runScript(readResource(SCRIPTS[i]));
            if (techLog) {
                for (String m : msgs) {
                    if (!m.startsWith("Changed database context")) {
                        progress.accept("   " + m);
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------
    // Tiện ích
    // ------------------------------------------------------------------

    private Cfg readForm() {
        String s = server.getText().trim();
        String d = db.getText().trim();
        if (s.isEmpty()) {
            throw new IllegalArgumentException("Hãy nhập tên máy chủ (thường là localhost).");
        }
        if (d.isEmpty()) {
            throw new IllegalArgumentException("Hãy nhập tên dữ liệu (mặc định QLThuVien).");
        }
        Integer p = null;
        String ps = port.getText().trim();
        if (!ps.isEmpty()) {
            try {
                p = Integer.valueOf(ps);
            } catch (NumberFormatException ex) {
                throw new IllegalArgumentException("Cổng phải là số (thường là 1433) hoặc để trống.");
            }
        }
        return new Cfg(s, p, d, winAuth.isSelected(), user.getText().trim(), new String(pass.getPassword()));
    }

    private void busy(boolean on, String text) {
        btnConnect.setEnabled(!on);
        btnSetup.setEnabled(!on);
        setCursor(on ? Cursor.getPredefinedCursor(Cursor.WAIT_CURSOR) : Cursor.getDefaultCursor());
        if (text != null) {
            setStatus(true, text);
        }
    }

    private void syncAuth() {
        boolean sqlAuth = !winAuth.isSelected();
        user.setEnabled(sqlAuth);
        pass.setEnabled(sqlAuth);
    }

    private void setStatus(boolean ok, String text) {
        status.setText(text);
        status.setForeground(ok ? new Color(0, 128, 0) : new Color(180, 0, 0));
    }

    private static String readResource(String name) {
        try {
            return SqlFiles.read(name);   // ưu tiên database/*.sql bên ngoài, sau đó bản đóng gói
        } catch (IOException e) {
            throw new IllegalArgumentException("Không đọc được " + name + ": " + e.getMessage());
        }
    }

    /** Biến môi trường → giá trị đã lưu lần trước → mặc định. */
    private static String setting(String envKey, String prefKey, String def) {
        String v = System.getenv(envKey);
        return v != null ? v : PREFS.get(prefKey, def);
    }

    private static String env(String key, String def) {
        String v = System.getenv(key);
        return v == null ? def : v;
    }
}
