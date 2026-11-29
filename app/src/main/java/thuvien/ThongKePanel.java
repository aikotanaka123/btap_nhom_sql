package thuvien;

import javax.swing.*;
import java.awt.*;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Tab Báo cáo thống kê: danh sách Q1–Q11 đọc từ database/04_queries.sql (ưu tiên tệp bên ngoài,
 * đọc lại mỗi lần mở tab; không có thì dùng bản đóng gói trong jar).
 * Bấm vào một báo cáo là chạy ngay; kết quả hiện trong bảng dựng bằng ResultSetMetaData.
 * Câu lệnh SQL và mã Qn chỉ hiện khi bật "Chi tiết kỹ thuật".
 */
final class ThongKePanel extends JPanel implements App.Refreshable {

    private record Query(String code, String title, String sql) {
        @Override
        public String toString() {
            return Ui.tech() ? code + " – " + title : title;
        }
    }

    private static final Pattern TITLE = Pattern.compile("/\\*\\s*(Q\\d+)\\s*[–-]\\s*([^\\r\\n]*)");

    private final JList<Query> list;
    private final DefaultListModel<Query> model = new DefaultListModel<>();
    private final JLabel empty = new JLabel("<html><i>Không tìm thấy danh sách báo cáo (04_queries.sql).</i></html>");
    private final JTable result = Ui.table();
    private final JTextArea sqlView = Ui.codeArea(8);

    ThongKePanel() {
        super(new BorderLayout(8, 8));
        setBorder(BorderFactory.createEmptyBorder(8, 8, 8, 8));

        list = new JList<>(model);
        list.setSelectionMode(ListSelectionModel.SINGLE_SELECTION);
        list.setFixedCellHeight(30);

        JPanel left = new JPanel(new BorderLayout(4, 4));
        left.add(Ui.scroll(list, "Chọn báo cáo"), BorderLayout.CENTER);
        left.add(empty, BorderLayout.SOUTH);
        reload();
        left.setPreferredSize(new Dimension(380, 0));

        JPanel right = new JPanel(new BorderLayout(6, 6));
        JScrollPane sqlScroll = Ui.scroll(sqlView, "Câu lệnh SQL");
        sqlScroll.setPreferredSize(new Dimension(400, 220));
        right.add(Ui.techOnly(sqlScroll), BorderLayout.NORTH);
        right.add(Ui.scroll(result, "Kết quả"), BorderLayout.CENTER);

        add(left, BorderLayout.WEST);
        add(right, BorderLayout.CENTER);

        list.addListSelectionListener(e -> {
            if (e.getValueIsAdjusting()) {
                return;
            }
            Query q = list.getSelectedValue();
            if (q == null) {
                return;
            }
            sqlView.setText(q.sql());
            sqlView.setCaretPosition(0);
            Ui.run(this, () -> Ui.show(result, Db.batch(q.sql()).firstTable(), null));
        });
        Ui.onTechChange(list::repaint);   // đổi nhãn có/không có mã Qn
    }

    /** Mở tab: đọc lại 04_queries.sql để thấy ngay thay đổi trong tệp, giữ báo cáo đang chọn. */
    @Override
    public void refresh() {
        reload();
    }

    private void reload() {
        Query sel = list.getSelectedValue();
        List<Query> queries = loadQueries();
        model.clear();
        queries.forEach(model::addElement);
        empty.setVisible(queries.isEmpty());
        if (sel != null) {
            for (int i = 0; i < model.size(); i++) {
                if (model.get(i).code().equals(sel.code())) {
                    list.setSelectedIndex(i);   // chạy lại báo cáo với câu SQL mới
                    break;
                }
            }
        }
    }

    /** Tách 04_queries.sql theo dòng GO, giữ các khối bắt đầu bằng chú thích "/* Qn – …". */
    private static List<Query> loadQueries() {
        List<Query> out = new ArrayList<>();
        try {
            String text = SqlFiles.read("04_queries.sql").replace("﻿", "");
            for (String block : text.split("(?mi)^\\s*GO\\s*$")) {
                Matcher m = TITLE.matcher(block);
                if (m.find()) {
                    out.add(new Query(m.group(1), m.group(2).trim(), block.strip()));
                }
            }
        } catch (IOException ignored) {
        }
        return out;
    }
}
