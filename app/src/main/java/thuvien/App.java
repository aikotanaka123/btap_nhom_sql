package thuvien;

import com.formdev.flatlaf.FlatLightLaf;

import javax.swing.*;
import java.awt.*;

/**
 * Cửa sổ chính: mỗi tab là một Panel. GUI chỉ là lớp vỏ – mọi nghiệp vụ nằm trong SQL Server.
 * Mở ứng dụng là tự kết nối và vào thẳng tab Tra cứu sách; tab "Cài đặt kết nối" ở cuối
 * chỉ được mở ra khi tự kết nối thất bại.
 */
public final class App extends JFrame {

    private final JTabbedPane tabs = new JTabbedPane();
    private final TraCuuPanel traCuu = new TraCuuPanel();
    private final MuonTraPanel muonTra = new MuonTraPanel();
    private final CursorPanel cursor = new CursorPanel();
    private final ThongKePanel thongKe = new ThongKePanel();
    private final ConnectPanel connect = new ConnectPanel(this::onConnected, this::onDisconnected);
    private final JMenuItem resetItem = new JMenuItem("Tạo lại dữ liệu mẫu…");

    private App() {
        super("Quản lý thư viện");
        setDefaultCloseOperation(EXIT_ON_CLOSE);

        tabs.addTab("Tra cứu sách", traCuu);
        tabs.addTab("Mượn – trả sách", muonTra);
        tabs.addTab("Nhắc trả & khóa thẻ", cursor);   // minh họa cursor (10.2.2)
        tabs.addTab("Báo cáo thống kê", thongKe);
        tabs.addTab("Cài đặt kết nối", connect);
        setLibraryTabsEnabled(false);
        tabs.setSelectedComponent(connect);
        tabs.addChangeListener(e -> {
            Component c = tabs.getSelectedComponent();
            if (c instanceof Refreshable r && Db.isConnected()) {
                r.refresh();
            }
        });
        add(tabs, BorderLayout.CENTER);

        JMenuBar bar = new JMenuBar();
        // Menu "Dữ liệu": đưa dữ liệu về trạng thái ban đầu trước buổi demo
        JMenu data = new JMenu("Dữ liệu");
        resetItem.addActionListener(e -> {
            tabs.setSelectedComponent(connect);
            connect.setup();
        });
        JMenuItem settings = new JMenuItem("Cài đặt kết nối…");
        settings.addActionListener(e -> tabs.setSelectedComponent(connect));
        data.add(resetItem);
        data.add(settings);
        bar.add(data);
        // Menu "Hiển thị": bật chi tiết kỹ thuật khi demo Chương 10 (câu SQL động, tên thủ tục, mã lỗi…)
        JMenu view = new JMenu("Hiển thị");
        JCheckBoxMenuItem tech = new JCheckBoxMenuItem("Chi tiết kỹ thuật (câu lệnh SQL, tên thủ tục, mã lỗi)");
        tech.setAccelerator(KeyStroke.getKeyStroke("ctrl shift T"));
        tech.addActionListener(e -> Ui.setTech(tech.isSelected()));
        view.add(tech);
        bar.add(view);
        setJMenuBar(bar);

        // Vừa với màn hình (kể cả khi Windows đặt scale 150–200%), mở ở chế độ toàn màn hình
        Rectangle screen = GraphicsEnvironment.getLocalGraphicsEnvironment().getMaximumWindowBounds();
        setSize(Math.min(1280, screen.width), Math.min(800, screen.height));
        setLocationRelativeTo(null);
        setExtendedState(MAXIMIZED_BOTH);
    }

    private void setLibraryTabsEnabled(boolean on) {
        for (int i = 0; i < tabs.getTabCount(); i++) {
            if (tabs.getComponentAt(i) != connect) {
                tabs.setEnabledAt(i, on);
            }
        }
    }

    private void onConnected() {
        setLibraryTabsEnabled(true);
        if (tabs.getSelectedComponent() == traCuu) {
            traCuu.refresh();
        } else {
            tabs.setSelectedComponent(traCuu);   // vào thẳng thư viện
        }
    }

    /** Khóa các tab cần dữ liệu khi chưa kết nối (hoặc đang kết nối / đang tạo dữ liệu mẫu). */
    private void onDisconnected() {
        tabs.setSelectedComponent(connect);
        setLibraryTabsEnabled(false);
    }

    /** Tab nạp lại dữ liệu mỗi khi được chọn. */
    interface Refreshable {
        void refresh();
    }

    public static void main(String[] args) {
        try {
            FlatLightLaf.setup();
        } catch (Throwable ignored) {
            // FlatLaf là tùy chọn
        }
        SwingUtilities.invokeLater(() -> {
            App app = new App();
            app.setVisible(true);
            app.connect.autoConnect();   // tự kết nối ngay khi mở
        });
    }
}
