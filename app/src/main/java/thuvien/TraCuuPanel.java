package thuvien;

import javax.swing.*;
import javax.swing.table.DefaultTableModel;
import java.awt.*;
import java.sql.SQLException;
import java.util.Map;

/**
 * Tab Tra cứu: gọi sp_TimSach (SQL động – 10.2.3); chọn một sách → các cuốn của sách đó từ fn_TraCuuBanSao.
 * Câu SQL được sinh ra (lấy từ PRINT) chỉ hiện khi bật "Chi tiết kỹ thuật".
 */
final class TraCuuPanel extends JPanel implements App.Refreshable {

    private static final Map<String, String> BOOK_HEADERS = Map.of(
            "ISBN", "Mã ISBN",
            "NXB", "Nhà xuất bản",
            "Năm XB", "Năm xuất bản",
            "Số bản sẵn sàng", "Còn cho mượn");

    private final JTextField tuKhoa = new JTextField(18);
    private final JComboBox<Ui.Item> theLoai = new JComboBox<>();
    private final JTextField namTu = new JTextField(5);
    private final JTextField namDen = new JTextField(5);
    private final JCheckBox chiConSan = new JCheckBox("Chỉ hiện sách còn cho mượn");
    private final JComboBox<Ui.Item> sapXep = new JComboBox<>(new Ui.Item[]{
            new Ui.Item("TenSach", "Tên sách (A → Z)"),
            new Ui.Item("NamXB", "Sách mới xuất bản trước"),
            new Ui.Item("SoBanSan", "Còn nhiều cuốn nhất")});
    private final JTable sach = Ui.table();
    private final JTable banSao = Ui.table();
    private final JTextArea sqlArea = Ui.codeArea(10);
    /** true khi đang nạp lại combobox Thể loại hoặc đang xóa bộ lọc – tránh gọi tìm kiếm nhiều lần. */
    private boolean dangCapNhat = false;

    TraCuuPanel() {
        super(new BorderLayout(8, 8));
        setBorder(BorderFactory.createEmptyBorder(8, 8, 8, 8));

        JPanel row1 = new JPanel(new FlowLayout(FlowLayout.LEFT));
        row1.add(new JLabel("Tên sách hoặc tác giả:"));
        row1.add(tuKhoa);
        row1.add(new JLabel("Thể loại:"));
        theLoai.setPrototypeDisplayValue(new Ui.Item("", "Công nghệ thông tin xx"));
        row1.add(theLoai);
        row1.add(new JLabel("Năm xuất bản từ:"));
        row1.add(namTu);
        row1.add(new JLabel("đến:"));
        row1.add(namDen);
        JPanel row2 = new JPanel(new FlowLayout(FlowLayout.LEFT));
        row2.add(chiConSan);
        row2.add(new JLabel("   Sắp xếp:"));
        row2.add(sapXep);
        JButton tim = new JButton("Tìm");
        JButton xoa = new JButton("Xóa bộ lọc");
        row2.add(tim);
        row2.add(xoa);
        JPanel filter = new JPanel(new GridLayout(2, 1));
        filter.add(row1);
        filter.add(row2);
        add(filter, BorderLayout.NORTH);

        JPanel right = new JPanel(new BorderLayout(6, 6));
        JScrollPane sqlScroll = Ui.scroll(sqlArea, "Câu SQL động do sp_TimSach sinh ra (PRINT → SQLWarning)");
        sqlScroll.setPreferredSize(new Dimension(400, 260));
        right.add(Ui.techOnly(sqlScroll), BorderLayout.NORTH);
        right.add(Ui.scroll(banSao, "Các cuốn của sách đang chọn"), BorderLayout.CENTER);
        JSplitPane main = new JSplitPane(JSplitPane.HORIZONTAL_SPLIT,
                Ui.scroll(sach, "Kết quả tìm kiếm (bấm vào một sách để xem từng cuốn)"), right);
        main.setResizeWeight(0.6);
        add(main, BorderLayout.CENTER);

        tim.addActionListener(e -> Ui.run(this, this::search));
        tuKhoa.addActionListener(e -> tim.doClick());
        xoa.addActionListener(e -> {
            dangCapNhat = true;
            try {
                tuKhoa.setText("");
                namTu.setText("");
                namDen.setText("");
                chiConSan.setSelected(false);
                theLoai.setSelectedIndex(theLoai.getItemCount() > 0 ? 0 : -1);
                sapXep.setSelectedIndex(0);
            } finally {
                dangCapNhat = false;
            }
            tim.doClick();
        });
        // Đổi checkbox / thể loại / cách sắp xếp → tìm lại ngay, không cần bấm "Tìm"
        chiConSan.addActionListener(e -> timLaiNeuCan());
        theLoai.addActionListener(e -> timLaiNeuCan());
        sapXep.addActionListener(e -> timLaiNeuCan());
        sach.getSelectionModel().addListSelectionListener(e -> {
            if (!e.getValueIsAdjusting()) {
                Ui.run(this, this::loadCopies);
            }
        });
    }

    private void timLaiNeuCan() {
        if (!dangCapNhat) {
            Ui.run(this, this::search);
        }
    }

    @Override
    public void refresh() {
        Ui.run(this, () -> {
            dangCapNhat = true;
            try {
                Object keep = theLoai.getSelectedItem();
                theLoai.removeAllItems();
                theLoai.addItem(new Ui.Item(null, "(Tất cả)"));
                var m = Db.query("SELECT MaTL, TenTL FROM dbo.TheLoai ORDER BY TenTL").firstTable();
                for (int i = 0; i < m.getRowCount(); i++) {
                    theLoai.addItem(new Ui.Item((String) m.getValueAt(i, 0), (String) m.getValueAt(i, 1)));
                }
                if (keep != null) {
                    theLoai.setSelectedItem(keep);
                }
            } finally {
                dangCapNhat = false;
            }
            // Luôn tìm lại khi quay về tab: số "Còn cho mượn" có thể đã đổi sau khi mượn/trả ở tab khác
            search();
        });
    }

    private void search() throws SQLException {
        Ui.Item tl = (Ui.Item) theLoai.getSelectedItem();
        Ui.Item sx = (Ui.Item) sapXep.getSelectedItem();
        Short tu = Ui.year(namTu, "Năm xuất bản từ");
        Short den = Ui.year(namDen, "Năm xuất bản đến");
        if (tu != null && den != null && tu > den) {
            throw new IllegalArgumentException("\"Năm xuất bản từ\" phải nhỏ hơn hoặc bằng \"đến\".");
        }
        // Mọi giá trị đi qua tham số – không ghép chuỗi (chống SQL injection)
        Db.Result r = Db.call("dbo.sp_TimSach", 0, 0,
                Ui.text(tuKhoa),
                tl == null ? null : tl.code(),
                tu,
                den,
                chiConSan.isSelected(),
                sx == null ? "TenSach" : sx.code());
        Ui.show(sach, r.firstTable(), BOOK_HEADERS);
        sqlArea.setText(r.messageText());
        sqlArea.setCaretPosition(0);
        banSao.setModel(new DefaultTableModel());
        if (sach.getRowCount() == 0) {
            banSao.setModel(new DefaultTableModel(new Object[][]{{"Không tìm thấy sách phù hợp."}},
                    new Object[]{"Thông báo"}));
        }
    }

    private void loadCopies() throws SQLException {
        int row = sach.getSelectedRow();
        if (row < 0) {
            return;
        }
        // Đọc ISBN theo chỉ số trong model (cột 0), không phụ thuộc thứ tự sắp xếp trên màn hình
        String isbn = String.valueOf(sach.getModel().getValueAt(sach.convertRowIndexToModel(row), 0));
        Ui.show(banSao, Db.query(
                "SELECT SoBanSao AS [Cuốn số], ViTriKe AS [Vị trí kệ], TrangThai AS [Trạng thái], "
                        + "NguoiMuon AS [Người đang mượn], HanTra AS [Hạn trả] "
                        + "FROM dbo.fn_TraCuuBanSao(?) ORDER BY SoBanSao",
                isbn).firstTable(), null);
    }
}
