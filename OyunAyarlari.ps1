# =====================================================================
#  Oyun & Gizlilik Ayarlari (v3.3) - tek tikla uygula / kontrol et / geri al
#  Baslat.cmd ile acilir (yonetici olarak). Windows 10 / 11.
#  Her "Uygula" oncesi degisecek her degerin eski hali Yedekler\ klasorune
#  JSON olarak kaydedilir; "Geri Al" bu yedekten birebir geri yukler.
# =====================================================================
param(
    [switch]$SadeceKontrol,
    [switch]$Detay,
    [switch]$SadeceFonksiyonlar,
    [switch]$ArayuzTesti
)

$ErrorActionPreference = 'Continue'
$script:Surum = '3.3'
$Kok = Split-Path -Parent $MyInvocation.MyCommand.Path
$YedekKlasoru = Join-Path $Kok 'Yedekler'
$ScriptYolu = $MyInvocation.MyCommand.Path

# ---------------------------------------------------------------------
#  Win32 API (tek seferlik kayit)
# ---------------------------------------------------------------------
if (-not ('OyunAyarlari.Win32' -as [type])) {
    Add-Type -Namespace OyunAyarlari -Name Win32 -MemberDefinition @'
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
[DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr hWnd);
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr dpiContext);
[DllImport("user32.dll", SetLastError = true)] public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, int[] pvParam, uint fWinIni);
[DllImport("ntdll.dll", SetLastError = true)] public static extern int NtQueryTimerResolution(out uint MinimumResolution, out uint MaximumResolution, out uint CurrentResolution);
[DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
[DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)] public static extern bool OpenProcessToken(IntPtr h, int acc, ref IntPtr phtok);
[DllImport("advapi32.dll", SetLastError = true)] public static extern bool LookupPrivilegeValue(string host, string name, ref long pluid);
[DllImport("advapi32.dll", ExactSpelling = true, SetLastError = true)] public static extern bool AdjustTokenPrivileges(IntPtr htok, bool disall, ref TokPriv1Luid newst, int len, IntPtr prev, IntPtr relen);
[StructLayout(LayoutKind.Sequential, Pack = 1)] public struct TokPriv1Luid { public int Count; public long Luid; public int Attr; }
public static bool EnablePrivilege(string priv) {
    IntPtr htok = IntPtr.Zero;
    if (!OpenProcessToken(System.Diagnostics.Process.GetCurrentProcess().Handle, 0x28, ref htok)) return false;
    TokPriv1Luid tp = new TokPriv1Luid { Count = 1, Luid = 0, Attr = 2 };
    if (!LookupPrivilegeValue(null, priv, ref tp.Luid)) return false;
    return AdjustTokenPrivileges(htok, false, ref tp, 0, IntPtr.Zero, IntPtr.Zero);
}
'@
}

# Modulleri yukle (ayni kapsamda dot-source)
$SrcKlasoru = Join-Path $Kok 'src'
. (Join-Path $SrcKlasoru 'Motor.ps1')
. (Join-Path $SrcKlasoru 'Gruplar.ps1')
. (Join-Path $SrcKlasoru 'Araclar.ps1')

# Arka plan Runspace tarafindan -SadeceFonksiyonlar ile dot-source edildiginde
# CLI/GUI bolumu atlanir (dot-source icinde return kullanilmaz).
if (-not $SadeceFonksiyonlar) {
    if ($SadeceKontrol) {
        if (-not (Test-Yonetici)) {
            Write-Host 'Not: Yönetici izni olmadan çalıştırıldı; bazı donanım/güç kontrolleri eksik görünebilir.' -ForegroundColor Yellow
        }
        Kontrol-Hepsi -DetayGoster:$Detay
        return
    }
    . (Join-Path $SrcKlasoru 'Arayuz.ps1')
}
