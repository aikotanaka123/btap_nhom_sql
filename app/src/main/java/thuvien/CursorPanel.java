package thuvien;

import javax.swing.*;
import java.awt.*;
import java.sql.SQLException;
import java.util.Map;

/**
 * Tab "Nhắc trả & khóa thẻ" – minh họa cursor (10.2.2):
 * "Lập danh sách nhắc trả" → sp_BaoCaoQuaHan (cursor chỉ đọc),
 * "Khóa thẻ" → sp_KhoaTheQuaHan (cursor cập nhật), "Mở khóa" → sp_MoKhoaThe.
 * Khung thông báo hiện các dòng PRINT.
 */
final class CursorPanel extends JPanel implements App.Refreshable {

    private final JTextArea log = Ui.logArea(16);
    private final JTable docGia = Ui.table();
    private final JSpinner soNgay = new JSpinner(new SpinnerNumberModel(20, 0, 365, 1));

    CursorPanel() {
        super(new BorderLayout(8, 8));
        setBorder(BorderFactory.createEmptyBorder(8, 8, 8, 8));

        JPanel bar = new JPanel(new FlowLayout(FlowLayout.LEFT));
        JButton nhac = new JButton("Lập danh sách nhắc trả sách");
        JButton khoa = new JButton("Khóa thẻ");
        JButton mo = new JButton("Mở khóa thẻ cho độc giả đang chọn");
        JButton xoa = new JButton("Xóa thông báo");
        bar.add(nhac);
        bar.add(Box.createHorizontalStrut(16));
        bar.add(new JLabel("Khóa thẻ người trả trễ quá"));
        bar.add(soNgay);
        bar.add(new JLabel("ngày:"));
        bar.add(khoa);
        bar.add(Box.createHorizontalStrut(16));
        bar.add(mo);
        bar.add(xoa);
        add(bar, BorderLayout.NORTH);

        JSplitPane split = new JSplitPane(JSplitPane.VERTICAL_SPLIT,
                Ui.scroll(log, "Thông báo"),
                Ui.scroll(docGia, "Tình trạng thẻ của độc giả"));
        split.setResizeWeight(0.55);
        add(split, BorderLayout.CENTER);

        nhac.addActionListener(e -> Ui.run(this, () -> run("dbo.sp_BaoCaoQuaHan")));
        khoa.addActionListener(e -> {
            int ok = JOptionPane.showConfirmDialog(this,
                    "Khóa thẻ tất cả độc giả đang giữ sách trễ hạn quá " + soNgay.getValue() + " ngày?",
                    "Khóa thẻ", JOptionPane.OK_CANCEL_OPTION, JOptionPane.QUESTION_MESSAGE);
            if (ok == JOptionPane.OK_OPTION) {
                Ui.run(this, () -> run("dbo.sp_KhoaTheQuaHan", soNgay.getValue()));
            }
        });
        mo.addActionListener(e -> Ui.run(this, this::unlock));
        xoa.addActionListener(e -> log.setText(""));
    }

    private void run(String proc, Object... params) throws SQLException {
        Ui.techLog(log, "EXEC " + proc + (params.length > 0 ? " " + params[0] : ""));
        Db.Result r = Db.call(proc, 0, 0, params);
        Ui.log(log, r.messageText());
        reloadReaders();
    }

    private void unlock() throws SQLException {
        int row = docGia.getSelectedRow();
        if (row < 0) {
            throw new IllegalArgumentException("Hãy chọn một độc giả trong bảng bên dưới.");
        }
        String ma = String.valueOf(docGia.getModel().getValueAt(docGia.convertRowIndexToModel(row), 0));
        try {
            run("dbo.sp_MoKhoaThe", ma);
        } catch (SQLException e) {
            Ui.log(log, Ui.friendly(e));
            throw e;
        }
    }

    private void reloadReaders() throws SQLException {
        Ui.show(docGia, Db.query(
                "SELECT MaDG AS [Mã độc giả], HoTen AS [Họ tên], "
                        + "CASE TrangThaiThe WHEN 'KHOA' THEN N'Bị khóa' ELSE N'Đang hoạt động' END AS [Thẻ], "
                        + "dbo.fn_SoSachDangMuon(MaDG) AS [Đang mượn (cuốn)], "
                        + "(SELECT MAX(dbo.fn_SoNgayQuaHan(pm.HanTra, NULL)) FROM dbo.ChiTietMuon ct "
                        + " JOIN dbo.PhieuMuon pm ON pm.MaPhieu = ct.MaPhieu "
                        + " WHERE pm.MaDG = d.MaDG AND ct.NgayTra IS NULL) AS [Trễ hạn lâu nhất (ngày)] "
                        + "FROM dbo.DocGia d ORDER BY MaDG").firstTable(), Map.of());
    }

    @Override
    public void refresh() {
        Ui.run(this, this::reloadReaders);
    }
}
