# CatNap Shutdown Timer 🐾

<p align="center">
  <img src="assets/CatNapShutdownTimer-Cat.png" alt="CatNap Shutdown Timer cat icon" width="220">
</p>

> A tiny, dependency-free Windows PowerShell timer for shutting down a PC after a gaming or idle session.

CatNap Shutdown Timer gives Windows a pending shutdown schedule through the native `shutdown.exe` command. Once the schedule is accepted, you can close the small cat-themed window and Windows keeps the schedule running.

> **Important:** Windows forces applications to close when a shutdown timeout is used. Save anything important before confirming. This project is best suited to an idle gaming machine, such as a Steam game left running.

## Features

- Native Windows shutdown scheduling; no service, tray process, or background daemon.
- Standalone single-file `CatNapShutdownTimer.exe` download (~1.4 MB) with embedded cat icon, avatar, and UI — runs from any folder with no dependencies or source files required.
- Soft Sakura Pink Claymorphism WinForms UI with an instant Light / Dark mode toggle (preference persisted in `%LOCALAPPDATA%\CatNapShutdownTimer\theme.txt`).
- Two scheduling modes: **Duration** (minutes/hours with quick presets for 15 min, 30 min, 1 hour, 2 hours) and **Specific Clock Time** (hour:minute picker with automatic midnight/next-day rollover and quick bedtime presets like 22:00 / 23:00).
- Input validation with a seven-day maximum.
- Explicit confirmation before scheduling or cancelling a Windows shutdown.
- A new schedule automatically replaces any pending Windows shutdown schedule, even one created by another app — no need to cancel it first.
- UI-safe process polling so the window does not block while `shutdown.exe` responds.
- Zero external third-party modules; Windows PowerShell 5.1 + `.NET Framework 4.x` built into Windows 10/11.
- An optional cat-themed Desktop shortcut with a bundled multi-size Windows icon.

## Requirements

- Windows 10 or Windows 11.
- For the standalone executable: just double-click `CatNapShutdownTimer.exe` (uses built-in Windows PowerShell 5.1 & .NET Framework 4.x).
- For running from source: Windows PowerShell 5.1 (`powershell.exe`).
- A normal interactive Windows account with permission to shut down the local computer.

## Quick start

### Option A: Standalone `.exe` (Recommended)

1. Download `CatNapShutdownTimer.exe` from [GitHub Releases (latest)](https://github.com/NguyenBaoChau2203/CatNap-Shutdown-Timer/releases/latest).
2. Double-click `CatNapShutdownTimer.exe` from anywhere (Desktop, Downloads, USB — no extraction or project folder needed).
3. Choose **Sau khoảng thời gian** (Duration) or **Vào giờ cụ thể** (Clock time), optionally switch between Light/Dark mode, and click **BẮT ĐẦU HẸN GIỜ**.
4. Review the warning and select **Yes**. Any pending shutdown schedule on the machine is replaced by the new one.
5. Close the window if desired; Windows retains the pending shutdown.

### Option B: Run from source

1. Download the repository ZIP, extract it, and keep the complete folder together.
2. Double-click `Start-CatNapShutdownTimer.bat`.
3. Enter a duration or specific clock time, or choose a quick preset.
4. Review the warning and select **Yes**. Any pending shutdown schedule on the machine is replaced by the new one.
5. Close the window if desired; Windows retains the pending shutdown.

To create a **CatNap Shutdown Timer** shortcut on the Desktop with the bundled cat icon (when running from the extracted folder), run this once:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Create-DesktopShortcut.ps1
```

The shortcut uses the current extracted folder. If you move that folder later, run the shortcut creator again.

To cancel a pending shutdown, open the app again, select **HỦY LỊCH**, and confirm. The cancel command affects the pending Windows shutdown on that machine, even if another program created it.

## Scheduling over an existing schedule

When you confirm a new time, CatNap first asks Windows to cancel any pending shutdown with `shutdown.exe /a`, then creates the new schedule:

- Abort succeeds (exit code `0`): the new schedule is created immediately.
- No schedule was pending (exit code `1116`): treated as success, the new schedule is created.
- Any other abort error: the flow stops, the old schedule stays in effect, and the app shows the error instead of creating a new schedule.

The UI stays responsive and the input controls stay locked until the whole cancel-then-schedule sequence finishes. The success message is only shown after Windows actually accepts the new schedule.

## Run from PowerShell

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\CatNapShutdownTimer.ps1
```

The BAT launcher is recommended because it keeps the required files together and starts PowerShell in STA mode for WinForms.

## How it works

1. The UI validates a positive whole-number duration and converts it to seconds.
2. If any shutdown schedule is pending, the app runs `shutdown.exe /a` first and, if that succeeds (exit code `0`) or reports no pending schedule (exit code `1116`), the flow continues; any other abort error stops the flow.
3. The core module builds a fixed command containing only that validated number:

   ```text
   shutdown.exe /s /f /t <seconds> /d p:0:0 /c "Hen gio tat may"
   ```

4. A short WinForms timer observes the native process without blocking the interface.
5. Windows owns the actual countdown, so closing CatNap does not cancel a successful schedule.

The `/f` behavior is intentional for unattended game sessions. It can discard unsaved application data. See the [Microsoft shutdown command documentation](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/shutdown) for the platform behavior.

## Build standalone `.exe`

Compile `dist\CatNapShutdownTimer.exe` (with `dist\SHA256SUMS.txt`) using the built-in .NET Framework 4.x compiler (`csc.exe`, zero external dependencies):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Build-CatNapExe.ps1 -Version 1.0.0
```

## Tests

Run the contract tests:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-CatNapShutdownTimer.ps1
```

Run the idle UI smoke test:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\tests\Test-CatNap-UiSmoke.ps1
```

Run the Desktop shortcut integration test:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-CreateDesktopShortcut.ps1
```

Run the isolated standalone `.exe` integration test:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\tests\Test-CatNap-Exe.ps1
```

The tests never execute a real shutdown command. They cover duration and clock-time conversion, boundaries, command construction, the cancel-then-schedule replacement decision, parser compatibility, UI startup, visible controls, mode/theme switching, clean idle close, the standalone `.exe` in an empty isolated folder, and the real Windows shortcut properties.

## Project layout

```text
.
├── CatNapShutdownTimer.ps1          # WinForms Sakura Claymorphism UI and interaction flow
├── CatNapShutdownTimer.Core.psm1    # Validation, clock math, and native command boundary
├── Build-CatNapExe.ps1              # Builds standalone dist/CatNapShutdownTimer.exe via csc.exe
├── Start-CatNapShutdownTimer.bat    # Double-click launcher (source mode)
├── Create-DesktopShortcut.ps1       # Installs the cat-icon Desktop shortcut (source mode)
├── packaging/
│   ├── CatNapLauncher.cs            # .NET WinExe host for embedded PowerShell runspace
│   └── app.manifest                 # Win32 DPI-aware and Common-Controls manifest
├── assets/
│   ├── CatNapShutdownTimer-Cat.ico  # Multi-size Windows application & shortcut icon
│   └── CatNapShutdownTimer-Cat.png  # Icon preview and cat avatar image
├── tests/
│   ├── Test-CatNapShutdownTimer.ps1
│   ├── Test-CatNap-UiSmoke.ps1
│   ├── Test-CatNap-Exe.ps1
│   └── Test-CreateDesktopShortcut.ps1
├── AUDIT_REPORT.md                  # Vietnamese audit and verification report
└── README.md
```

## Troubleshooting

- **The app does not open:** confirm all three runtime files are in the same folder and try the BAT launcher again.
- **The Desktop shortcut stops working after moving the project:** run `Create-DesktopShortcut.ps1` again from the new folder.
- **Windows rejects the schedule:** read the displayed exit code. If aborting the old schedule failed, the old schedule stays in effect; if the new schedule itself failed after a successful abort, the machine is left without a pending schedule and you can try again.
- **The cancel button says there is no schedule:** Windows currently has no pending shutdown to cancel.
- **Do I need Administrator rights?** Usually no. The relevant requirement is the Windows “Shut down the system” user right.

## Audit

See [AUDIT_REPORT.md](AUDIT_REPORT.md) for the Vietnamese review of safety, validation, resource lifetime, UI responsiveness, Windows compatibility, and verification results.

## License

No license has been specified yet. Add a license before redistributing the project as open-source software.

---

# CatNap Shutdown Timer 🐾 — Tiếng Việt

> Ứng dụng PowerShell nhỏ gọn giúp hẹn Windows tắt máy sau khi treo game hoặc để máy nhàn rỗi.

CatNap Shutdown Timer giao lịch tắt máy cho `shutdown.exe` có sẵn trong Windows. Khi lịch đã được Windows chấp nhận, bạn có thể đóng cửa sổ nhỏ chủ đề mèo; Windows vẫn tiếp tục đếm thời gian.

> **Lưu ý quan trọng:** Khi tắt máy theo thời gian chờ, Windows sẽ ép đóng các ứng dụng đang chạy. Hãy lưu dữ liệu quan trọng trước khi xác nhận. Ứng dụng phù hợp với máy chủ yếu để treo game Steam hoặc tác vụ không cần lưu.

## Tính năng

- Dùng cơ chế tắt máy gốc của Windows, không chạy service hay daemon nền.
- Có bản đóng gói **1 file duy nhất `CatNapShutdownTimer.exe`** (~1.4 MB) nhúng sẵn icon mèo, avatar và giao diện — tải về là chạy ngay ở mọi thư mục, không cần giữ mã nguồn.
- Giao diện **Claymorphism màu Hồng Anh Đào (Sakura Pink)** bo góc mềm mại, hỗ trợ chuyển đổi tức thì giữa **Light Mode / Dark Mode** (tự động nhớ lựa chọn trong `%LOCALAPPDATA%\CatNapShutdownTimer\theme.txt`).
- Hỗ trợ 2 chế độ hẹn giờ: **Sau khoảng thời gian** (phút/giờ, nút nhanh 15 phút, 30 phút, 1 giờ, 2 giờ) và **Vào giờ cụ thể** (chọn giờ:phút chính xác, tự động tính qua ngày hôm sau nếu mốc giờ nhỏ hơn hiện tại, kèm nút nhanh 22:00, 23:00...).
- Kiểm tra đầu vào, giới hạn tối đa 7 ngày.
- Xác nhận rõ ràng trước khi hẹn hoặc hủy lịch.
- Lịch mới tự động thay thế lịch tắt máy Windows đang chờ, kể cả lịch do ứng dụng khác tạo — không cần tự hủy lịch cũ trước.
- Theo dõi tiến trình không chặn giao diện.
- Không cần cài thêm thư viện hay module bên thứ ba; chạy bằng PowerShell 5.1 và .NET Framework 4.x có sẵn trên Windows 10/11.
- Có tùy chọn tạo shortcut ngoài Desktop với icon mèo nhiều kích thước (khi dùng bản mã nguồn).

## Cách chạy nhanh

### Cách 1: Tải bản `.exe` độc lập (Khuyên dùng)

1. Tải file `CatNapShutdownTimer.exe` tại trang [GitHub Releases (latest)](https://github.com/NguyenBaoChau2203/CatNap-Shutdown-Timer/releases/latest).
2. Nhấp đúp `CatNapShutdownTimer.exe` để mở trực tiếp ở bất kỳ đâu (Desktop, Downloads, USB — không cần giải nén hay giữ thư mục code).
3. Chọn **Sau khoảng thời gian** hoặc **Vào giờ cụ thể**, có thể bật/tắt **🌙 Tối / ☀ Sáng**, rồi bấm **BẮT ĐẦU HẸN GIỜ**.
4. Đọc cảnh báo và chọn **Yes**. Lịch tắt máy đang chờ trên máy sẽ được thay bằng lịch mới.
5. Có thể đóng cửa sổ sau khi hẹn thành công; Windows vẫn giữ lịch tắt máy.

### Cách 2: Chạy từ mã nguồn

1. Tải file ZIP của repository, giải nén và giữ nguyên toàn bộ thư mục.
2. Nhấp đúp `Start-CatNapShutdownTimer.bat`.
3. Nhập khoảng thời gian hoặc chọn mốc giờ cụ thể.
4. Đọc cảnh báo và chọn **Yes**. Lịch tắt máy đang chờ trên máy sẽ được thay bằng lịch mới.
5. Có thể đóng cửa sổ sau khi hẹn thành công.

Để tự đóng gói file `.exe` từ mã nguồn:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Build-CatNapExe.ps1 -Version 1.0.0
```

Để tạo shortcut **CatNap Shutdown Timer** ngoài Desktop với icon mèo (khi dùng bản mã nguồn), chạy lệnh sau một lần trong thư mục đã giải nén:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Create-DesktopShortcut.ps1
```

Shortcut sử dụng vị trí thư mục hiện tại. Nếu di chuyển thư mục sau này, hãy chạy lại script tạo shortcut.

Muốn hủy lịch, mở lại ứng dụng, chọn **HỦY LỊCH** rồi xác nhận. Lệnh hủy tác động tới lịch tắt máy Windows đang chờ trên máy đó, kể cả khi chương trình khác tạo lịch.

## Đặt lịch mới thay lịch cũ

Khi bạn xác nhận thời gian mới, CatNap trước tiên yêu cầu Windows hủy lịch đang chờ bằng `shutdown.exe /a`, rồi mới tạo lịch mới:

- Hủy thành công (mã `0`): lịch mới được tạo ngay.
- Không có lịch nào đang chờ (mã `1116`): vẫn được coi là thành công và tiếp tục tạo lịch mới.
- Lỗi hủy khác: dừng quy trình, lịch cũ giữ nguyên hiệu lực và ứng dụng hiển thị lỗi thay vì tạo lịch mới.

Giao diện không bị đóng băng trong suốt chuỗi hủy → tạo mới, và các trường nhập bị khóa cho tới khi hoàn tất. Chỉ khi Windows thực sự chấp nhận lịch mới, ứng dụng mới thông báo thành công.

## Kiểm thử

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-CatNapShutdownTimer.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\tests\Test-CatNap-UiSmoke.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Test-CreateDesktopShortcut.ps1
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File .\tests\Test-CatNap-Exe.ps1
```

Kiểm thử không gọi lệnh shutdown thật; chỉ kiểm tra validation, biên thời gian, đối số lệnh, quyết định hủy rồi đặt lại lịch, parser, khởi động UI, đóng cửa sổ khi rảnh và các thuộc tính shortcut Windows thật trong thư mục tạm cô lập.

## Báo cáo

Xem [AUDIT_REPORT.md](AUDIT_REPORT.md) để đọc báo cáo tiếng Việt về lỗi đã tìm thấy, thay đổi an toàn, tương thích Windows và kết quả xác minh.

## Giấy phép

Dự án hiện chưa chỉ định giấy phép. Hãy thêm license phù hợp trước khi phát hành như phần mềm mã nguồn mở.
