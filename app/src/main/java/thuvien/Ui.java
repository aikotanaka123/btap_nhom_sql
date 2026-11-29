package thuvien;

import javax.swing.*;
import javax.swing.table.DefaultTableCellRenderer;
import javax.swing.table.DefaultTableModel;
import javax.swing.table.TableColumn;
import java.awt.*;
import java.math.BigDecimal;
import java.sql.SQLException;
import java.text.DecimalFormat;
import java.text.DecimalFormatSymbols;
import java.text.SimpleDateFormat;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/** Tiện ích giao diện dùng chung. */
final class Ui {
    private Ui() {
    }

    interface SqlAction {
        void run() throws SQLException;
    }

    // ------------------------------------------------------------------
    // Chế độ "chi tiết kỹ thuật": ẩn câu SQL, tên thủ tục, mã lỗi với người dùng thường;
    // bật lên khi demo Chương 10 (menu Hiển thị).
    // ------------------------------------------------------------------
    private static boolean tech;
    private static final List<Component> TECH_ONLY = new ArrayList<>();
    private static final List<Runnable> TECH_LISTENERS = new ArrayList<>();

    static boolean tech() {
        return tech;
    }

    /** Đăng ký một thành phần chỉ hiện khi bật chi tiết kỹ thuật. */
    static <T extends Component> T techOnly(T c) {
        TECH_ONLY.add(c);
        c.setVisible(tech);
        return c;
    }

    static void onTechChange(Runnable r) {
        TECH_LISTENERS.add(r);
    }

    static void setTech(boolean on) {
        tech = on;
        for (Component c : TECH_ONLY) {
            c.setVisible(on);
            if (c.getParent() != null) {
                c.getParent().revalidate();
                c.getParent().repaint();
            }
        }
        TECH_LISTENERS.forEach(Runnable::run);
    }

    // ------------------------------------------------------------------
    // Chạy thao tác CSDL + báo lỗi dễ hiểu
    // ------------------------------------------------------------------

    /** Chạy một thao tác CSDL; lỗi được đổi sang câu dễ hiểu rồi hiện bằng hộp thoại. */
    static void run(Component parent, SqlAction action) {
        parent.setCursor(Cursor.getPredefinedCursor(Cursor.WAIT_CURSOR));
        try {
            action.run();
        } catch (SQLException e) {
            showError(parent, e);
        } catch (IllegalArgumentException e) {
            JOptionPane.showMessageDialog(parent, e.getMessage(), "Kiểm tra lại thông tin",
                    JOptionPane.WARNING_MESSAGE);
        } finally {
            parent.setCursor(Cursor.getDefaultCursor());
        }
    }

    static void showError(Component parent, SQLException e) {
        boolean rule = e.getErrorCode() >= 50000;   // lỗi THROW 50xxx: vi phạm quy tắc thư viện
        String msg = friendly(e);
        if (tech) {
            msg += "\n\n[Chi tiết kỹ thuật] Mã lỗi " + e.getErrorCode() + ": " + e.getMessage();
        }
        JOptionPane.showMessageDialog(parent, msg,
                rule ? "Không thể thực hiện" : "Có lỗi xảy ra",
                rule ? JOptionPane.WARNING_MESSAGE : JOptionPane.ERROR_MESSAGE);
    }

    /** Đổi thông báo lỗi của SQL Server / JDBC thành câu người dùng phổ thông hiểu được. */
    static String friendly(SQLException e) {
        int code = e.getErrorCode();
        String raw = e.getMessage() == null ? "" : e.getMessage();
        String lower = raw.toLowerCase(Locale.ROOT);

        switch (code) {
            case 50014:
                return "Bạn chưa chọn cuốn sách nào để mượn.";
            case 50020:
                return "Tình trạng sách khi trả không hợp lệ.";
            case 50022:
                return "Cuốn sách này đã được trả rồi.";
            case 18456:
                return "Sai tên đăng nhập hoặc mật khẩu.";
            case 4060:
                return "Máy chủ chưa có dữ liệu thư viện.\nHãy chọn menu Dữ liệu → Tạo lại dữ liệu mẫu.";
            case 916:
                return "Tài khoản này không có quyền mở dữ liệu thư viện trên máy chủ (dữ liệu vẫn còn nguyên).\n"
                        + "Hãy đăng nhập bằng tài khoản khác hoặc nhờ người quản trị SQL Server cấp quyền.";
            case 208:
                return "Dữ liệu thư viện chưa đầy đủ.\nHãy chọn menu Dữ liệu → Tạo lại dữ liệu mẫu.";
            default:
                break;
        }
        if (code >= 50000) {
            return raw;                                // câu do thủ tục soạn, đã là tiếng Việt dễ hiểu
        }
        if (lower.contains("integrated authentication") || lower.contains("mssql-jdbc_auth")) {
            return "Máy này chưa đăng nhập được bằng tài khoản Windows.\n"
                    + "Hãy bỏ chọn ô \"Đăng nhập bằng tài khoản Windows\" rồi nhập tên đăng nhập và mật khẩu.";
        }
        if ("08S01".equals(e.getSQLState()) || lower.contains("tcp/ip connection")) {
            return "Không kết nối được tới máy chủ dữ liệu.\n"
                    + "Hãy kiểm tra SQL Server đã chạy, tên máy chủ đúng và đã bật kết nối TCP/IP (README mục 2).";
        }
        if (raw.startsWith("Chưa kết nối")) {
            return raw;
        }
        return "Có lỗi khi làm việc với dữ liệu.\nChi tiết: " + raw;
    }

    // ------------------------------------------------------------------
    // Bảng
    // ------------------------------------------------------------------

    private static final Locale VI = Locale.forLanguageTag("vi-VN");

    static JTable table() {
        JTable t = new JTable(new DefaultTableModel());
        t.setAutoCreateRowSorter(true);
        t.setFillsViewportHeight(true);
        t.setRowHeight(26);
        t.getTableHeader().setReorderingAllowed(false);   // giữ đúng thứ tự cột để đọc theo vị trí
        t.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);

        DefaultTableCellRenderer dateR = new DefaultTableCellRenderer() {
            @Override
            protected void setValue(Object v) {
                setText(date(v));
            }
        };
        DefaultTableCellRenderer moneyR = new DefaultTableCellRenderer() {
            @Override
            protected void setValue(Object v) {
                setText(v == null ? "" : number(v));
            }
        };
        moneyR.setHorizontalAlignment(SwingConstants.RIGHT);
        t.setDefaultRenderer(java.util.Date.class, dateR);
        t.setDefaultRenderer(BigDecimal.class, moneyR);
        return t;
    }

    /** Đặt dữ liệu cho bảng, đổi tên cột theo {@code rename} và ẩn (không xóa) các cột trong {@code hide}. */
    static void show(JTable t, DefaultTableModel m, Map<String, String> rename, String... hide) {
        t.setModel(m);
        for (String h : hide) {
            for (int i = t.getColumnCount() - 1; i >= 0; i--) {
                TableColumn c = t.getColumnModel().getColumn(i);
                if (h.equals(String.valueOf(c.getHeaderValue()))) {
                    t.removeColumn(c);
                }
            }
        }
        if (rename != null) {
            for (int i = 0; i < t.getColumnCount(); i++) {
                TableColumn c = t.getColumnModel().getColumn(i);
                String to = rename.get(String.valueOf(c.getHeaderValue()));
                if (to != null) {
                    c.setHeaderValue(to);
                }
            }
            t.getTableHeader().repaint();
        }
    }

    static int modelColumn(DefaultTableModel m, String name) {
        for (int i = 0; i < m.getColumnCount(); i++) {
            if (name.equals(m.getColumnName(i))) {
                return i;
            }
        }
        return -1;
    }

    // ------------------------------------------------------------------
    // Định dạng
    // ------------------------------------------------------------------

    static String date(Object v) {
        if (v == null) {
            return "";
        }
        if (v instanceof java.util.Date d) {
            return new SimpleDateFormat("dd/MM/yyyy").format(d);
        }
        return String.valueOf(v);
    }

    static String number(Object v) {
        DecimalFormat f = new DecimalFormat("#,##0.##", DecimalFormatSymbols.getInstance(VI));
        return v instanceof Number n ? f.format(n) : String.valueOf(v);
    }

    static String money(Object v) {
        return v == null ? "0 đ" : number(v) + " đ";
    }

    static String cardState(Object code) {
        return "KHOA".equals(code) ? "Bị khóa" : "HOAT_DONG".equals(code) ? "Đang hoạt động" : String.valueOf(code);
    }

    // ------------------------------------------------------------------
    // Linh tinh
    // ------------------------------------------------------------------

    static JTextArea logArea(int rows) {
        JTextArea a = new JTextArea(rows, 60);
        a.setEditable(false);
        a.setLineWrap(true);
        a.setWrapStyleWord(true);
        a.setFont(a.getFont().deriveFont(14f));
        return a;
    }

    /** Vùng hiển thị câu SQL (chỉ dùng ở chế độ kỹ thuật). */
    static JTextArea codeArea(int rows) {
        JTextArea a = new JTextArea(rows, 60);
        a.setEditable(false);
        a.setFont(new Font(Font.MONOSPACED, Font.PLAIN, 13));
        return a;
    }

    static void log(JTextArea area, String text) {
        if (text == null || text.isBlank()) {
            return;
        }
        String time = LocalTime.now().format(DateTimeFormatter.ofPattern("HH:mm:ss"));
        area.append("[" + time + "] " + text.replace("\n", "\n           ") + "\n");
        area.setCaretPosition(area.getDocument().getLength());
    }

    /** Ghi dòng kỹ thuật (tên thủ tục, PRINT gốc) – chỉ khi bật chi tiết kỹ thuật. */
    static void techLog(JTextArea area, String text) {
        if (tech) {
            log(area, text);
        }
    }

    static JScrollPane scroll(Component c, String title) {
        JScrollPane sp = new JScrollPane(c);
        if (title != null) {
            sp.setBorder(BorderFactory.createTitledBorder(title));
        }
        return sp;
    }

    static String text(JTextField f) {
        String s = f.getText().trim();
        return s.isEmpty() ? null : s;
    }

    static Short year(JTextField f, String fieldName) {
        String s = text(f);
        if (s == null) {
            return null;
        }
        try {
            short y = Short.parseShort(s);
            if (y < 1900 || y > 2100) {
                throw new NumberFormatException();
            }
            return y;
        } catch (NumberFormatException e) {
            throw new IllegalArgumentException(fieldName + ": \"" + s + "\" không phải là năm hợp lệ (ví dụ 2020).");
        }
    }

    /** Mục cho JComboBox: mã gửi xuống CSDL + nhãn hiển thị. */
    record Item(String code, String label) {
        @Override
        public String toString() {
            return label;
        }
    }
}
