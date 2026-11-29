# build_exe.ps1 – Đóng gói GUI thành dist\QLThuVien\QLThuVien.exe (kèm sẵn Java runtime)
# Yêu cầu khi BUILD: JDK 17+ có jpackage, Maven. Máy CHẠY exe thì không cần cài Java.
# Cách dùng:  powershell -ExecutionPolicy Bypass -File build_exe.ps1
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$app  = Join-Path $root 'app'
$dist = Join-Path $root 'dist'

# Tìm jpackage: ưu tiên JAVA_HOME, sau đó JDK trong Program Files
$jpackage = $null
if ($env:JAVA_HOME -and (Test-Path "$env:JAVA_HOME\bin\jpackage.exe")) { $jpackage = "$env:JAVA_HOME\bin\jpackage.exe" }
if (-not $jpackage) {
    $jpackage = Get-ChildItem 'C:\Program Files\Java', 'C:\Program Files\Eclipse Adoptium', 'C:\Program Files\Microsoft' `
        -Recurse -Filter jpackage.exe -Depth 3 -ErrorAction SilentlyContinue |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $jpackage) { throw 'Không tìm thấy jpackage.exe – cần cài JDK 17 trở lên.' }
Write-Host "jpackage: $jpackage"

# 1. Build jar + DLL Windows Authentication
Push-Location $app
try { mvn -q -B clean package; if ($LASTEXITCODE -ne 0) { throw 'mvn clean package lỗi' } } finally { Pop-Location }

# 2. Chuẩn bị thư mục input cho jpackage
$pkgInput = Join-Path $app 'target\jpackage-input'
Remove-Item $pkgInput -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $pkgInput | Out-Null
Copy-Item (Join-Path $app 'target\thuvien-gui-1.0-jar-with-dependencies.jar') $pkgInput

# 3. jpackage → app-image (thư mục chứa QLThuVien.exe + runtime)
Remove-Item (Join-Path $dist 'QLThuVien') -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $dist | Out-Null
& $jpackage --type app-image `
    --name QLThuVien `
    --app-version 1.0 `
    --vendor 'Nhom BTN CSDL' `
    --input $pkgInput `
    --main-jar thuvien-gui-1.0-jar-with-dependencies.jar `
    --main-class thuvien.App `
    --add-modules 'java.base,java.desktop,java.sql,java.naming,java.logging,java.management,java.security.jgss,java.security.sasl,java.xml,jdk.unsupported,jdk.charsets' `
    --java-options '-Djava.library.path=$APPDIR' `
    --java-options '--enable-native-access=ALL-UNNAMED' `
    --java-options '-Dfile.encoding=UTF-8' `
    --dest $dist
if ($LASTEXITCODE -ne 0) { throw 'jpackage lỗi' }

# 4. DLL cho Windows Authentication đặt cạnh jar (thư mục $APPDIR = dist\QLThuVien\app)
Copy-Item (Join-Path $app 'target\native\*.dll') (Join-Path $dist 'QLThuVien\app')

# 5. Nén zip để gửi cho người khác
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = Join-Path $dist 'QLThuVien.zip'
Remove-Item $zip -ErrorAction SilentlyContinue
[IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $dist 'QLThuVien'), $zip, 'Optimal', $true)

# 6. run.exe ở thư mục gốc: MỘT file chứa sẵn cả app (zip nhúng làm resource).
#    Lần đầu chạy tự giải nén vào %LOCALAPPDATA%\QLThuVien\<stamp>; trên máy build thì mở thẳng dist\QLThuVien.
$embed = Join-Path $app 'target\run-embed'
Remove-Item $embed -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory -Force $embed | Out-Null
[IO.Compression.ZipFile]::CreateFromDirectory((Join-Path $dist 'QLThuVien'), (Join-Path $embed 'app.zip'), 'Optimal', $false)
Set-Content -Path (Join-Path $embed 'stamp.txt') -Value (Get-Date -Format 'yyyyMMdd-HHmmss') -Encoding ascii
$fw = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$csc = Join-Path $fw 'csc.exe'
if (Test-Path $csc) {
    & $csc -nologo -target:winexe -codepage:65001 -out:(Join-Path $root 'run.exe') `
        -r:System.Windows.Forms.dll -r:System.Drawing.dll `
        "-r:$fw\System.IO.Compression.dll" "-r:$fw\System.IO.Compression.FileSystem.dll" `
        "-resource:$embed\app.zip,app.zip" "-resource:$embed\stamp.txt,stamp.txt" `
        (Join-Path $root 'launcher\run.cs')
    if ($LASTEXITCODE -ne 0) { throw 'Biên dịch run.exe lỗi' }
} else { Write-Warning 'Không tìm thấy csc.exe – bỏ qua tạo run.exe' }

Write-Host ''
Write-Host "Xong: $root\run.exe  (một file, chứa sẵn app + Java runtime)"
Write-Host "Bản nén để gửi: $zip"
