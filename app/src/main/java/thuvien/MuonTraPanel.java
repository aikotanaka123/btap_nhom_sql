package thuvien;

import javax.swing.*;
import javax.swing.table.DefaultTableModel;
import java.awt.*;
import java.sql.SQLException;
import java.sql.Types;
import java.util.ArrayList;
import java.util.List;

/**
 * Tab Mượn – trả: chọn độc giả → thông tin thẻ + sách đã/đang mượn (vw_LichSuMuon);
 * chọn sách từ danh sách → nút Mượn gọi sp_MuonSach; chọn một cuốn chưa trả → nút Trả gọi sp_TraSach.
 * Mọi kiểm tra R1–R9 nằm trong thủ tục; lỗi 50xxx hiện bằng hộp thoại.
 */
final class MuonTraPanel extends JPanel implements App.Refreshable {

    private final JComboBox<Ui.Item> docGia = new JComboBox<>();
    private final JLabel info = new JLabel(" ");
    private final JTable lichSu = Ui.table();

    private final JComboBox<Ui.Item> sachCombo = new JComboBox<>();
    private final List<Ui.Item> daChon = new ArrayList<>();
    private final JLabel daChonLabel = new JLabel("(chưa chọn sách nào)");
    private final JButton btnMuon = new JButton("Mượn các sách đã chọn");

    private final JComboBox<Ui.Item> tinhTrang = new JComboBox<>(new Ui.Item[]{
            new Ui.Item("TOT", "Bình thường"),
            new Ui.Item("HONG", "Bị hỏng (đền 50% giá bìa)"),
            new Ui.Item("MAT", "Bị mất (đền 100% giá bìa)")});
    private final JButton btnTra = new JButton("Trả cuốn đang chọn");
    private final JTextArea log = Ui.logArea(5);
    private boolean loading;

    MuonTraPanel() {
        super(new BorderLayout(8, 8));
        setBorder(BorderFactory.createEmptyBorder(8, 8, 8, 8));

        // --- Trên: chọn độc giả + thông tin thẻ
        JPanel top = new JPanel(new BorderLayout(6, 6));
        JPanel pick = new JPanel(new FlowLayout(FlowLayout.LEFT));
        pick.add(new JLabel("Độc giả:"));
        docGia.setPrototypeDisplayValue(new Ui.Item("", "Nguyễn Văn Ví Dụ Dài  (DG0000)"));
        pick.add(docGia);
        top.add(pick, BorderLayout.NORTH);
        info.setBorder(BorderFactory.createCompoundBorder(
                BorderFactory.createTitledBorder("Thông tin thẻ thư viện"),
                BorderFactory.createEmptyBorder(4, 6, 4, 6)));
        top.add(info, BorderLayout.CENTER);
        add(top, BorderLayout.NORTH);

        // --- Giữa: sách đã/đang mượn
        add(Ui.scroll(lichSu, "Sách đã và đang mượn (bấm chọn một cuốn chưa trả để trả sách)"), BorderLayout.CENTER);

        // --- Dưới: mượn / trả / thông báo
        JPanel muon = new JPanel(new FlowLayout(FlowLayout.LEFT));
        muon.setBorder(BorderFactory.createTitledBorder("Mượn sách"));
        muon.add(new JLabel("Chọn sách:"));
        sachCombo.setPrototypeDisplayValue(new Ui.Item("", "Một tên sách khá dài để đặt độ rộng — còn 9 cuốn"));
        muon.add(sachCombo);
        JButton btnThem = new JButton("Thêm");
        JButton btnBo = new JButton("Bỏ chọn hết");
        muon.add(btnThem);
        muon.add(new JLabel("   Đã chọn:"));
        muon.add(daChonLabel);
        muon.add(btnBo);
        muon.add(btnMuon);

        JPanel tra = new JPanel(new FlowLayout(FlowLayout.LEFT));
        tra.setBorder(BorderFactory.createTitledBorder("Trả sách"));
        tra.add(new JLabel("Tình trạng sách khi trả:"));
        tra.add(tinhTrang);
        tra.add(btnTra);

        JPanel actions = new JPanel(new GridLayout(2, 1, 0, 4));
        actions.add(muon);
        actions.add(tra);

        JPanel bottom = new JPanel(new BorderLayout());
        bottom.add(actions, BorderLayout.NORTH);
        bottom.add(Ui.scroll(log, "Thông báo"), BorderLayout.CENTER);
        add(bottom, BorderLayout.SOUTH);

        docGia.addActionListener(e -> {
            if (!loading) {
                daChon.clear();
                updateChosen();
                Ui.run(this, this::loadReader);
            }
        });
        btnThem.addActionListener(e -> addBook());
        btnBo.addActionListener(e -> {
            daChon.clear();
            updateChosen();
        });
        btnMuon.addActionListener(e -> Ui.run(this, this::borrow));
        btnTra.addActionListener(e -> Ui.run(this, this::giveBack));
        lichSu.getSelectionModel().addListSelectionListener(e -> updateReturnButton());
        updateChosen();
        updateReturnButton();
    }

    @Override
    public void refresh() {
        Ui.run(this, () -> {
            Ui.Item keep = (Ui.Item) docGia.getSelectedItem();
            loading = true;
            try {
                docGia.removeAllItems();
                DefaultTableModel m = Db.query(
                        "SELECT MaDG, HoTen FROM dbo.DocGia ORDER BY MaDG").firstTable();
                for (int i = 0; i < m.getRowCount(); i++) {
                    Ui.Item it = new Ui.Item((String) m.getValueAt(i, 0), m.getValueAt(i, 1) + "  (" + m.getValueAt(i, 0) + ")");
                    docGia.addItem(it);
                    if (keep != null && keep.code().equals(it.code())) {
                        docGia.setSelectedItem(it);
                    }
                }
            } finally {
                loading = false;
            }
            loadBooks();
            loadReader();
        });
    }

    private String maDG() {
        Ui.Item it = (Ui.Item) docGia.getSelectedItem();
        return it == null ? null : it.code();
    }

    /** Danh sách sách để chọn mượn, kèm số cuốn còn cho mượn (đếm qua fn_TraCuuBanSao). */
    private void loadBooks() throws SQLException {
        Ui.Item keep = (Ui.Item) sachCombo.getSelectedItem();
        sachCombo.removeAllItems();
        DefaultTableModel m = Db.query(
                "SELECT ds.ISBN, ds.TenSach, "
                        + "(SELECT COUNT(*) FROM dbo.fn_TraCuuBanSao(ds.ISBN) f WHERE f.MaTrangThai = 'SAN_SANG') "
                        + "FROM dbo.DauSach ds ORDER BY ds.TenSach").firstTable();
        for (int i = 0; i < m.getRowCount(); i++) {
            int con = ((Number) m.getValueAt(i, 2)).intValue();
            Ui.Item it = new Ui.Item((String) m.getValueAt(i, 0),
                    m.getValueAt(i, 1) + (con > 0 ? "  — còn " + con + " cuốn" : "  — đã hết"));
            sachCombo.addItem(it);
            if (keep != null && keep.code().equals(it.code())) {
                sachCombo.setSelectedItem(it);
            }
        }
    }

    private void addBook() {
        Ui.Item it = (Ui.Item) sachCombo.getSelectedItem();
        if (it == null) {
            return;
        }
        daChon.add(it);
        updateChosen();
    }

    private void updateChosen() {
        if (daChon.isEmpty()) {
            daChonLabel.setText("(chưa chọn sách nào)");
        } else {
            List<String> names = new ArrayList<>();
            for (Ui.Item it : daChon) {
                String label = it.label();
                int cut = label.indexOf("  — ");
                names.add(cut > 0 ? label.substring(0, cut) : label);
            }
            daChonLabel.setText("<html><b>" + daChon.size() + " cuốn:</b> " + String.join("; ", names) + "</html>");
        }
        btnMuon.setEnabled(!daChon.isEmpty());
    }

    private void loadReader() throws SQLException {
        String ma = maDG();
        if (ma == null) {
            return;
        }
        DefaultTableModel m = Db.query(
                "SELECT dg.HoTen, l.TenLoai, dg.TrangThaiThe, dg.NgayHetHanThe, l.SoSachToiDa, l.SoNgayMuon, "
                        + "l.PhatMoiNgay, dbo.fn_SoSachDangMuon(dg.MaDG), dbo.fn_XepHangDocGia(dg.MaDG), dg.Email "
                        + "FROM dbo.DocGia dg JOIN dbo.LoaiDocGia l ON l.MaLoai = dg.MaLoai WHERE dg.MaDG = ?",
                ma).firstTable();
        if (m.getRowCount() == 1) {
            Object state = m.getValueAt(0, 2);
            String color = "KHOA".equals(state) ? "#c00000" : "#008000";
            Object email = m.getValueAt(0, 9);
            info.setText(String.format("<html><b style='font-size:110%%'>%s</b> &nbsp;·&nbsp; %s &nbsp;·&nbsp; %s<br>"
                            + "Thẻ: <b style='color:%s'>%s</b>, có hạn đến %s &nbsp;|&nbsp; "
                            + "Đang mượn <b>%s/%s</b> cuốn &nbsp;|&nbsp; Mỗi lần mượn tối đa %s ngày, "
                            + "trả trễ phạt %s/ngày &nbsp;|&nbsp; Mức độ mượn sách: <b>%s</b></html>",
                    m.getValueAt(0, 0), m.getValueAt(0, 1), email == null ? "chưa có email" : email,
                    color, Ui.cardState(state), Ui.date(m.getValueAt(0, 3)),
                    m.getValueAt(0, 7), m.getValueAt(0, 4), m.getValueAt(0, 5),
                    Ui.money(m.getValueAt(0, 6)), m.getValueAt(0, 8)));
        }
        Ui.show(lichSu, Db.query(
                "SELECT MaPhieu AS [Mã phiếu], ISBN, TenSach AS [Tên sách], SoBanSao AS [Cuốn số], "
                        + "NgayMuon AS [Ngày mượn], HanTra AS [Hạn trả], NgayTra AS [Ngày trả], "
                        + "TrangThai AS [Trạng thái], TienPhat AS [Tiền phạt (đ)] "
                        + "FROM dbo.vw_LichSuMuon WHERE MaDG = ? ORDER BY MaPhieu DESC, ISBN",
                ma).firstTable(), null, Ui.tech() ? new String[0] : new String[]{"ISBN"});
        updateReturnButton();
    }

    private void borrow() throws SQLException {
        String ma = maDG();
        if (ma == null) {
            return;
        }
        if (daChon.isEmpty()) {
            throw new IllegalArgumentException("Hãy chọn ít nhất một cuốn sách rồi bấm \"Thêm\".");
        }
        List<String> isbns = new ArrayList<>();
        daChon.forEach(it -> isbns.add(it.code()));
        Ui.techLog(log, "{call dbo.sp_MuonSach('" + ma + "', '" + String.join(",", isbns) + "', NULL, ? OUT)}");
        // {call sp_MuonSach(@MaDG, @DanhSachISBN, @NgayMuon, @MaPhieu OUTPUT)}
        Db.Result r = Db.call("dbo.sp_MuonSach", 4, Types.INTEGER, ma, String.join(",", isbns), null);
        String msg = r.messageText().isBlank() ? "Đã cho mượn sách. Mã phiếu: " + r.out : r.messageText();
        Ui.log(log, msg);
        JOptionPane.showMessageDialog(this, msg, "Mượn sách thành công", JOptionPane.INFORMATION_MESSAGE);
        daChon.clear();
        updateChosen();
        loadBooks();
        loadReader();
    }

    /** Cuốn đang chọn trong bảng; null nếu chưa chọn. Trả về {mã phiếu, ISBN, tên sách, ngày trả}. */
    private Object[] selectedLoan() {
        int row = lichSu.getSelectedRow();
        if (row < 0 || !(lichSu.getModel() instanceof DefaultTableModel m) || m.getColumnCount() == 0) {
            return null;
        }
        int mr = lichSu.convertRowIndexToModel(row);
        return new Object[]{
                m.getValueAt(mr, Ui.modelColumn(m, "Mã phiếu")),
                m.getValueAt(mr, Ui.modelColumn(m, "ISBN")),
                m.getValueAt(mr, Ui.modelColumn(m, "Tên sách")),
                m.getValueAt(mr, Ui.modelColumn(m, "Ngày trả"))};
    }

    private void updateReturnButton() {
        Object[] l = selectedLoan();
        btnTra.setEnabled(l != null && l[3] == null);
        btnTra.setToolTipText(l == null ? "Hãy chọn một cuốn chưa trả trong bảng"
                : l[3] != null ? "Cuốn này đã trả rồi" : null);
    }

    private void giveBack() throws SQLException {
        Object[] l = selectedLoan();
        if (l == null) {
            throw new IllegalArgumentException("Hãy chọn một cuốn sách chưa trả trong bảng.");
        }
        if (l[3] != null) {
            throw new IllegalArgumentException("Cuốn \"" + l[2] + "\" đã được trả ngày " + Ui.date(l[3]) + ".");
        }
        Ui.Item tt = (Ui.Item) tinhTrang.getSelectedItem();
        String code = tt == null ? "TOT" : tt.code();
        if (!"TOT".equals(code)) {
            int ok = JOptionPane.showConfirmDialog(this,
                    "Ghi nhận cuốn \"" + l[2] + "\" là " + tt.label().toLowerCase() + "?",
                    "Xác nhận", JOptionPane.OK_CANCEL_OPTION, JOptionPane.QUESTION_MESSAGE);
            if (ok != JOptionPane.OK_OPTION) {
                return;
            }
        }
        // {call sp_TraSach(@MaPhieu, @ISBN, @NgayTra, @TinhTrangSach, @TienPhat OUTPUT)}
        Db.Result r = Db.call("dbo.sp_TraSach", 5, Types.DECIMAL, l[0], String.valueOf(l[1]), null, code);
        Ui.techLog(log, r.messageText());
        boolean coPhat = r.out instanceof Number n && n.doubleValue() != 0;
        String msg = "Đã nhận lại cuốn \"" + l[2] + "\". "
                + (coPhat ? "Tiền phạt cần thu: " + Ui.money(r.out) + "." : "Không phải đóng phạt.");
        Ui.log(log, msg);
        JOptionPane.showMessageDialog(this, msg, "Trả sách thành công", JOptionPane.INFORMATION_MESSAGE);
        tinhTrang.setSelectedIndex(0);
        loadBooks();
        loadReader();
    }
}
