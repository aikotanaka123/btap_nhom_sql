package thuvien;

import javax.swing.table.DefaultTableModel;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;

/**
 * Lớp truy cập CSDL duy nhất của GUI (10.3.2 – JDBC).
 * Không chứa logic nghiệp vụ: chỉ mở kết nối, chạy truy vấn có tham số (PreparedStatement),
 * gọi thủ tục (CallableStatement {call …}), đọc SQLWarning (các dòng PRINT) và
 * chuyển ResultSet → TableModel bằng ResultSetMetaData.
 * Không bao giờ ghép chuỗi SQL từ dữ liệu người dùng.
 */
public final class Db {

    /** Kết quả của một lần gọi: các bảng kết quả, các dòng PRINT, giá trị tham số OUT. */
    public static final class Result {
        public final List<DefaultTableModel> tables = new ArrayList<>();
        public final List<String> messages = new ArrayList<>();
        public Object out;

        public DefaultTableModel firstTable() {
            return tables.isEmpty() ? new DefaultTableModel() : tables.get(0);
        }

        public String messageText() {
            return String.join(System.lineSeparator(), messages);
        }
    }

    private static Connection conn;

    private Db() {
    }

    // 10.1.3: mở kết nối → tương tác → đóng kết nối
    /**
     * user == null → Windows Authentication (integratedSecurity, cần mssql-jdbc_auth DLL đi kèm exe).
     * port == null → không ghi cổng, để driver hỏi SQL Server Browser (cần cho instance có tên như
     * localhost\SQLEXPRESS dùng cổng động; nếu ghi cổng thì cổng sẽ đè lên tên instance).
     */
    public static void connect(String server, Integer port, String database, String user, String password)
            throws SQLException {
        close();
        String url = "jdbc:sqlserver://" + server + (port == null ? "" : ":" + port)
                + ";databaseName=" + database
                + ";encrypt=true;trustServerCertificate=true;loginTimeout=5";
        if (user == null) {
            conn = DriverManager.getConnection(url + ";integratedSecurity=true");
        } else {
            conn = DriverManager.getConnection(url, user, password);   // 10.3.2: DriverManager → Connection
        }
    }

    /**
     * Chạy một file script .sql cố định (đóng gói trong exe): tách theo dòng GO,
     * chạy từng lô như SSMS. Chỉ dùng cho các script 01–04 của nhóm, không có dữ liệu người dùng.
     */
    public static List<String> runScript(String scriptText) throws SQLException {
        List<String> messages = new ArrayList<>();
        String text = scriptText.replace("﻿", "");
        try (Statement st = c().createStatement()) {
            for (String b : text.split("(?mi)^\\s*GO\\s*$")) {
                if (b.isBlank()) {
                    continue;
                }
                Result r = drain(st, st.execute(b));
                messages.addAll(r.messages);
            }
        }
        return messages;
    }

    public static boolean isConnected() {
        try {
            return conn != null && !conn.isClosed();
        } catch (SQLException e) {
            return false;
        }
    }

    public static void close() {
        if (conn != null) {
            try {
                conn.close();
            } catch (SQLException ignored) {
            }
            conn = null;
        }
    }

    private static Connection c() throws SQLException {
        if (!isConnected()) {
            throw new SQLException("Chưa kết nối tới dữ liệu thư viện. Hãy kiểm tra tab \"Cài đặt kết nối\".");
        }
        return conn;
    }

    /** Truy vấn có tham số '?' (PreparedStatement). */
    public static Result query(String sql, Object... params) throws SQLException {
        try (PreparedStatement ps = c().prepareStatement(sql)) {
            bind(ps, params);
            return drain(ps, ps.execute());
        }
    }

    /** Chạy một lô lệnh cố định do lập trình viên viết (Q1–Q11), không có dữ liệu người dùng. */
    public static Result batch(String fixedSql) throws SQLException {
        try (Statement st = c().createStatement()) {
            return drain(st, st.execute(fixedSql));
        }
    }

    /**
     * Gọi thủ tục: {call proc(?, ?, …)}.
     *
     * @param outIndex  vị trí tham số OUT (1-based), 0 nếu không có
     * @param outType   kiểu java.sql.Types của tham số OUT
     */
    public static Result call(String proc, int outIndex, int outType, Object... params) throws SQLException {
        int n = params.length + (outIndex > 0 ? 1 : 0);
        StringBuilder sb = new StringBuilder("{call ").append(proc).append('(');
        for (int i = 0; i < n; i++) {
            sb.append(i == 0 ? "?" : ", ?");
        }
        sb.append(")}");

        try (CallableStatement cs = c().prepareCall(sb.toString())) {   // 10.3.2: CallableStatement
            int p = 0;
            for (int i = 1; i <= n; i++) {
                if (i == outIndex) {
                    cs.registerOutParameter(i, outType);                    // 10.4.1: tham số OUT
                } else {
                    setParam(cs, i, params[p++]);
                }
            }
            Result r = drain(cs, cs.execute());
            if (outIndex > 0) {
                r.out = cs.getObject(outIndex);
            }
            return r;
        }
    }

    private static void bind(PreparedStatement ps, Object... params) throws SQLException {
        for (int i = 0; i < params.length; i++) {
            setParam(ps, i + 1, params[i]);
        }
    }

    private static void setParam(PreparedStatement ps, int i, Object v) throws SQLException {
        if (v == null) {
            ps.setNull(i, Types.NVARCHAR);
        } else if (v instanceof String s) {
            ps.setNString(i, s);
        } else if (v instanceof java.time.LocalDate d) {
            ps.setDate(i, Date.valueOf(d));
        } else {
            ps.setObject(i, v);
        }
    }

    /** Đọc hết mọi kết quả (impedance mismatch: duyệt từng bộ của tập kết quả) + mọi SQLWarning. */
    private static Result drain(Statement st, boolean isResultSet) throws SQLException {
        Result r = new Result();
        while (true) {
            if (isResultSet) {
                try (ResultSet rs = st.getResultSet()) {
                    r.tables.add(toModel(rs));
                }
            } else if (st.getUpdateCount() == -1) {
                break;
            }
            collectWarnings(st, r);
            isResultSet = st.getMoreResults();
        }
        collectWarnings(st, r);
        return r;
    }

    private static void collectWarnings(Statement st, Result r) throws SQLException {
        // PRINT trong T-SQL đến client dưới dạng SQLWarning
        for (SQLWarning w = st.getWarnings(); w != null; w = w.getNextWarning()) {
            r.messages.add(w.getMessage());
        }
        st.clearWarnings();
    }

    /** ResultSet → TableModel, tên cột lấy từ ResultSetMetaData (không biết trước số cột – 10.2.3). */
    public static DefaultTableModel toModel(ResultSet rs) throws SQLException {
        ResultSetMetaData md = rs.getMetaData();
        int n = md.getColumnCount();
        String[] cols = new String[n];
        Class<?>[] types = new Class<?>[n];
        for (int i = 0; i < n; i++) {
            cols[i] = md.getColumnLabel(i + 1);
            try {
                types[i] = Class.forName(md.getColumnClassName(i + 1));
            } catch (ClassNotFoundException | SQLException e) {
                types[i] = Object.class;
            }
        }
        DefaultTableModel m = new DefaultTableModel(cols, 0) {
            @Override
            public boolean isCellEditable(int row, int column) {
                return false;
            }

            // Kiểu thật của cột: để bảng sắp xếp số theo giá trị (9 < 10) và ngày theo thời gian,
            // thay vì so sánh chuỗi như mặc định.
            @Override
            public Class<?> getColumnClass(int column) {
                return column < types.length ? types[column] : Object.class;
            }
        };
        while (rs.next()) {                                     // ~ FETCH từng bộ
            Object[] row = new Object[n];
            for (int i = 0; i < n; i++) {
                row[i] = rs.getObject(i + 1);
            }
            m.addRow(row);
        }
        return m;
    }
}
