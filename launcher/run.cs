// run.exe – launcher một file: bên trong chứa sẵn app QLThuVien (bản jpackage kèm Java runtime, dạng zip nhúng).
// Lần đầu chạy: giải nén vào %LOCALAPPDATA%\QLThuVien\<mã bản build> (vài giây), các lần sau mở ngay.
// Thư mục làm việc của app = thư mục chứa run.exe, để app tìm thấy database\*.sql bên cạnh (SqlFiles.java).
// Nếu cạnh run.exe có dist\QLThuVien\QLThuVien.exe (máy build) thì mở thẳng bản đó.
// Biên dịch: build_exe.ps1 (csc + /resource:QLThuVien.zip,app.zip + /resource:stamp.txt,stamp.txt).
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Threading;
using System.Windows.Forms;

static class Run {
    [STAThread]
    static void Main(string[] args) {
        string root = AppDomain.CurrentDomain.BaseDirectory;
        try {
            string exe = Path.Combine(root, @"dist\QLThuVien\QLThuVien.exe");
            if (!File.Exists(exe)) {
                exe = Extract();
            }
            var psi = new ProcessStartInfo(exe, string.Join(" ", args));
            psi.WorkingDirectory = root.TrimEnd('\\');
            psi.UseShellExecute = false;
            Process.Start(psi);
        } catch (Exception e) {
            MessageBox.Show("Không mở được ứng dụng:\n" + e.Message, "Quản lý thư viện",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
        }
    }

    static string ReadStamp(Assembly asm) {
        using (Stream s = asm.GetManifestResourceStream("stamp.txt")) {
            if (s == null) throw new InvalidOperationException("run.exe không chứa ứng dụng – hãy chạy build_exe.ps1.");
            using (var r = new StreamReader(s)) return r.ReadToEnd().Trim();
        }
    }

    /** Giải nén app nhúng (nếu chưa có) và trả về đường dẫn QLThuVien.exe. */
    static string Extract() {
        Assembly asm = Assembly.GetExecutingAssembly();
        string stamp = ReadStamp(asm);
        string baseDir = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "QLThuVien");
        string dir = Path.Combine(baseDir, stamp);
        string exe = Path.Combine(dir, "QLThuVien.exe");

        // Bấm đúp 2 lần liền: chỉ một tiến trình được giải nén, tiến trình kia chờ.
        using (var mutex = new Mutex(false, @"Local\QLThuVien_run_extract")) {
            mutex.WaitOne();
            try {
                if (File.Exists(Path.Combine(dir, ".ok"))) return exe;
                Form splash = ShowSplash();
                try {
                    string tmp = dir + ".tmp";
                    if (Directory.Exists(tmp)) Directory.Delete(tmp, true);
                    if (Directory.Exists(dir)) Directory.Delete(dir, true);
                    Directory.CreateDirectory(tmp);
                    string zip = Path.Combine(baseDir, stamp + ".zip");
                    using (Stream s = asm.GetManifestResourceStream("app.zip"))
                    using (FileStream f = File.Create(zip)) {
                        s.CopyTo(f);
                    }
                    ZipFile.ExtractToDirectory(zip, tmp);
                    File.Delete(zip);
                    Directory.Move(tmp, dir);
                    File.WriteAllText(Path.Combine(dir, ".ok"), stamp);
                    // Dọn các bản cũ của những lần build trước
                    foreach (string old in Directory.GetDirectories(baseDir)) {
                        if (!string.Equals(old, dir, StringComparison.OrdinalIgnoreCase)) {
                            try { Directory.Delete(old, true); } catch { }
                        }
                    }
                } finally {
                    splash.Close();
                }
                return exe;
            } finally {
                mutex.ReleaseMutex();
            }
        }
    }

    static Form ShowSplash() {
        var f = new Form {
            Text = "Quản lý thư viện",
            FormBorderStyle = FormBorderStyle.FixedDialog,
            StartPosition = FormStartPosition.CenterScreen,
            ClientSize = new Size(420, 90),
            ControlBox = false,
            TopMost = true
        };
        f.Controls.Add(new Label {
            Text = "Đang chuẩn bị ứng dụng cho lần chạy đầu tiên…\nViệc này chỉ mất vài giây.",
            Dock = DockStyle.Fill,
            TextAlign = ContentAlignment.MiddleCenter,
            Font = new Font("Segoe UI", 10f)
        });
        f.Show();
        Application.DoEvents();
        return f;
    }
}
