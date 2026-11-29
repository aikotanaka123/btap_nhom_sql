package thuvien;

import java.io.IOException;
import java.io.InputStream;
import java.net.URISyntaxException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;

/**
 * Đọc các script SQL (01–05). Ưu tiên tệp trong thư mục database/ của bài tập
 * (tìm ngược lên từ vị trí exe/jar và thư mục làm việc), nên sửa tệp .sql là exe thấy ngay,
 * không cần build lại. Không tìm thấy thì dùng bản chép đóng gói sẵn trong jar (/sql/).
 */
final class SqlFiles {

    private SqlFiles() {
    }

    /** Thư mục database/ bên ngoài đang dùng, hoặc null nếu chỉ có bản đóng gói. */
    static Path externalDir(String name) {
        for (Path start : starts()) {
            Path p = start;
            for (int i = 0; i < 6 && p != null; i++, p = p.getParent()) {
                Path dir = p.resolve("database");
                if (Files.isRegularFile(dir.resolve(name))) {
                    return dir;
                }
            }
        }
        return null;
    }

    /** Nơi lấy tệp: đường dẫn ngoài, hoặc "gói ứng dụng". */
    static String source(String name) {
        Path dir = externalDir(name);
        return dir != null ? dir.resolve(name).toString() : "gói ứng dụng";
    }

    static String read(String name) throws IOException {
        Path dir = externalDir(name);
        if (dir != null) {
            return Files.readString(dir.resolve(name), StandardCharsets.UTF_8);
        }
        try (InputStream in = SqlFiles.class.getResourceAsStream("/sql/" + name)) {
            if (in == null) {
                throw new IOException("Không tìm thấy tệp " + name + " trong gói ứng dụng.");
            }
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    private static List<Path> starts() {
        List<Path> out = new ArrayList<>();
        try {
            Path jar = Path.of(SqlFiles.class.getProtectionDomain().getCodeSource().getLocation().toURI());
            out.add(jar.toAbsolutePath());
        } catch (URISyntaxException | RuntimeException ignored) {
        }
        out.add(Path.of(System.getProperty("user.dir")).toAbsolutePath());
        return out;
    }
}
