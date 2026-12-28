# Ileri gecikme gruplari testi (v2.2): irqpinning, oyunileri, aggecikme.
# Hicbir gercek sistem ayarini degistirmez; tum dis/sistem cagrilari taklit edilir.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Gecikme.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }
function Grup($Id) { $Gruplar | Where-Object Id -eq $Id }
function Kategori-Idleri($Ad) { ($Kategoriler | Where-Object Ad -eq $Ad).Idler }

# --- 1. Tekil kartlarin varligi, varsayilanlar, kategoriler, rozetler, anahtarlar
$oyunKartlari = @('irqgpu', 'irqusb', 'irqag', 'cs2cfg', 'speedshiftepp', 'coreparking', 'powerthrottling', 'win11timer', 'win11flip')
$agKartlari   = @('agrss', 'agrsc', 'afdudp', 'nagle', 'cs2qos')
foreach ($id in ($oyunKartlari + $agKartlari)) {
    $g = Grup $id
    Dogrula ($null -ne $g) "tekil kart eksik: $id"
    Dogrula (-not $g.Varsayilan) "$id varsayılan seçili olmamalı"
    foreach ($o in $g.Ogeler) { Dogrula (-not [string]::IsNullOrEmpty((Oge-Etiketi $o))) "$id etiketsiz öğe" }
}
foreach ($id in $oyunKartlari) { Dogrula ((Kategori-Idleri 'Oyun ve gecikme') -contains $id) "$id kategorisi Oyun ve gecikme olmalı" }
foreach ($id in $agKartlari)   { Dogrula ((Kategori-Idleri 'Ağ') -contains $id) "$id kategorisi Ağ olmalı" }
foreach ($id in 'irqgpu','irqusb','irqag') { Dogrula ((Al-Rozet $id) -eq 'riskli') "$id rozeti riskli olmalı" }
foreach ($id in 'afdudp','nagle','cs2qos') { Dogrula ((Al-Rozet $id) -eq 'ölçülmemiş') "$id rozeti ölçülmemiş olmalı" }
foreach ($id in 'agrss','agrsc','cs2cfg','speedshiftepp','coreparking','powerthrottling','win11timer','win11flip') {
    Dogrula ((Al-Rozet $id) -eq 'tercih') "$id rozeti tercih olmalı"
}
Dogrula ((@((Grup 'irqgpu').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|IrqGpu') 'irqgpu anahtarı'
Dogrula ((@((Grup 'irqusb').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|IrqUsbXhci') 'irqusb anahtarı'
Dogrula ((@((Grup 'irqag').Ogeler  | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|IrqAgKarti') 'irqag anahtarı'
Dogrula ((@((Grup 'agrss').Ogeler  | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|AgRssCekirdek') 'agrss anahtarı'
Dogrula ((@((Grup 'agrsc').Ogeler  | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|AgRscKapali') 'agrsc anahtarı'
Dogrula ((@((Grup 'cs2cfg').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|Cs2CfgKapali') 'cs2cfg anahtarı'
Dogrula ((@((Grup 'speedshiftepp').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|SpeedShiftEpp') 'speedshiftepp anahtarı'
Dogrula ((@((Grup 'coreparking').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|CoreParkingKapali') 'coreparking anahtarı'
Dogrula ((@((Grup 'powerthrottling').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|GucKismasiKapali') 'powerthrottling anahtarı'
Dogrula ((@((Grup 'win11timer').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|Win11GlobalTimerRes') 'win11timer anahtarı'
Dogrula ((@((Grup 'win11flip').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|Win11FlipVrr') 'win11flip anahtarı'
Dogrula ((@((Grup 'nagle').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|NagleKapali') 'nagle anahtarı'
Dogrula ((@((Grup 'cs2qos').Ogeler | ForEach-Object { Oge-Anahtari $_ }) -join ',') -ceq 'Ozel|Cs2QosDscp') 'cs2qos anahtarı'
$afdA = @((Grup 'afdudp').Ogeler | ForEach-Object { Oge-Anahtari $_ })
foreach ($k in 'Reg|HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters|FastSendDatagramThreshold',
               'Reg|HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters|FastCopyReceiveThreshold',
               'Reg|HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters|DoNotHoldNicBuffers') {
    Dogrula ($afdA -ccontains $k) "afdudp içinde yok: $k"
}

# --- 2. Cekirdek maskesi ve dinamik IRQ plani
function MaskeHex([byte[]]$b) { ($b | ForEach-Object { $_.ToString('X2') }) -join ' ' }
Dogrula ((MaskeHex (Cekirdek-Maskesi 4))  -eq '10 00 00 00') 'CPU 4 maskesi'
Dogrula ((MaskeHex (Cekirdek-Maskesi 8))  -eq '00 01 00 00') 'CPU 8 maskesi'
Dogrula ((MaskeHex (Cekirdek-Maskesi 12)) -eq '00 10 00 00') 'CPU 12 maskesi'

Dogrula ($null -eq (Irq-Plan 4))  '4 izlekte IRQ planı $null olmalı'
Dogrula ($null -eq (Irq-Plan 6))  '6 izlekte IRQ planı $null olmalı'
$p8  = Irq-Plan 8;  Dogrula ($p8.Gpu -eq 2 -and $p8.Usb -eq 4 -and $p8.Ag -eq 6) '8 izlek planı'
$p12 = Irq-Plan 12; Dogrula ($p12.Gpu -eq 4 -and $p12.Usb -eq 8 -and $p12.Ag -eq 10) '12 izlek planı'
$p16 = Irq-Plan 16; Dogrula ($p16.Gpu -eq 4 -and $p16.Usb -eq 8 -and $p16.Ag -eq 12 -and $p16.RssTaban -eq 10 -and $p16.RssTavan -eq 14) '16 izlek planı'

# --- 3. IRQ Pinning kontrol / uygula / yedek (sahte kayit defteri deposuyla)
$script:SahteReg = @{}
function Oku-Reg($Yol, $Ad) {
    $k = "$Yol|$Ad"
    if ($script:SahteReg.ContainsKey($k)) { return $script:SahteReg[$k] }
    return @{ Vardi = $false }
}
function Yaz-Reg($Yol, $Ad, $Tip, $Deger) {
    $script:SahteReg["$Yol|$Ad"] = @{ Vardi = $true; Tip = $Tip; Deger = $Deger }
}
function Irq-Aygitlari([string]$Tur) {
    if ($Tur -eq 'Gpu') { return @([pscustomobject]@{ Ad = 'TestGPU'; InstanceId = 'PCI\TEST_GPU' }) }
    return @()
}
function Irq-Plan([int]$IslemciSayisi = 16) { @{ Gpu = 4; Usb = 8; Ag = 12; RssTaban = 10; RssTavan = 14; RssKuyruk = 2 } }

Dogrula ((Kontrol-Oge $OzelIrqGpu) -eq $false) 'ayarlı değilken IRQ GPU ○ olmalı'
Dogrula ($null -eq (Kontrol-Oge $OzelIrqUsb))  'aygıt yokken IRQ USB $null olmalı'
$y = New-Object System.Collections.ArrayList
Dogrula ((Uygula-Oge $OzelIrqGpu $y 6>$null) -eq $true) 'IRQ GPU uygulanmalı'
Dogrula ($y.Count -eq 3) "IRQ GPU 3 kayıt yedeklemeli, $($y.Count) var"
Dogrula ((Kontrol-Oge $OzelIrqGpu) -eq $true) 'uygulandıktan sonra IRQ GPU ✓ olmalı'
Dogrula ((Uygula-Oge $OzelIrqGpu $y 6>$null) -eq $false) 'zaten uygulanmışken tekrar değişmemeli'

# --- 4. Ag RSS kontrol / uygula / geri al
$script:RssCagrilari = @(); $script:AgYeniden = 0
function DNS-Kartlari { @([pscustomobject]@{ Name = 'Ethernet'; InterfaceGuid = '{TEST-GUID}' }) }
function Get-NetAdapterRss { param($Name, $ErrorAction) [pscustomobject]@{ Name = $Name; Enabled = $true; BaseProcessorNumber = 1; MaxProcessorNumber = 6; MaxProcessors = 3; NumberOfReceiveQueues = 2 } }
function Set-NetAdapterRss { param($Name, $BaseProcessorNumber, $MaxProcessorNumber, $MaxProcessors, $NumberOfReceiveQueues, [switch]$NoRestart, $ErrorAction)
    $script:RssCagrilari += "$Name|$BaseProcessorNumber-$MaxProcessorNumber|$MaxProcessors|$NumberOfReceiveQueues"
}
function Yeniden-BaslatAg { $script:AgYeniden++ }

Dogrula ((Kontrol-Oge $OzelAgRss) -eq $false) 'RSS 1-6 iken ○ olmalı'
$y.Clear()
Dogrula ((Uygula-Oge $OzelAgRss $y 6>$null) -eq $true) 'RSS uygulanmalı'
Dogrula (($script:RssCagrilari -join ';') -eq 'Ethernet|10-14|2|2') "RSS çağrısı: $($script:RssCagrilari -join ';')"
Dogrula ($script:AgYeniden -eq 1) 'RSS sonrası ağ kartı bir kez yeniden başlatılmalı'
Dogrula ($y.Count -eq 1 -and $y[0].Tur -eq 'AgRss' -and $y[0].Taban -eq 1 -and $y[0].Tavan -eq 6) 'RSS yedeği eski değerleri tutmalı'

# --- 5. CS2 CFG + QoS + GeriAl-Yedek testi
$script:CfgCagrilari = @(); $script:QosCagrilari = @(); $script:QosMevcut = $null
function Get-ProcessMitigation { param($Name, $ErrorAction) [pscustomobject]@{ Cfg = [pscustomobject]@{ Enable = 'NOTSET' } } }
function Set-ProcessMitigation { param($Name, $Disable, $Enable, [switch]$Reset, $ErrorAction)
    $script:CfgCagrilari += "$Name|D=$Disable|E=$Enable|R=$Reset"
}
function Get-NetQosPolicy { param($Name, $ErrorAction) $script:QosMevcut }
function New-NetQosPolicy { param($Name, $AppPathNameMatchCondition, $IPProtocolMatchCondition, $DSCPAction, $NetworkProfile, $ErrorAction)
    $script:QosCagrilari += "NEW|$Name|$AppPathNameMatchCondition|$IPProtocolMatchCondition|$DSCPAction"
    $script:QosMevcut = [pscustomobject]@{ Name = $Name; AppPathNameMatchCondition = $AppPathNameMatchCondition; IPProtocol = $IPProtocolMatchCondition; DSCPAction = $DSCPAction }
}
function Remove-NetQosPolicy { param($Name, [bool]$Confirm, $ErrorAction)
    $script:QosCagrilari += "DEL|$Name"
    $script:QosMevcut = $null
}

$y.Clear()
Dogrula ((Kontrol-Oge $OzelCs2Cfg) -eq $false) 'CFG NOTSET iken ○ olmalı'
Dogrula ((Uygula-Oge $OzelCs2Cfg $y) -eq $true) 'CFG uygulanmalı'
Dogrula (($script:CfgCagrilari -join ';') -eq 'cs2.exe|D=CFG|E=|R=False') "CFG çağrısı: $($script:CfgCagrilari -join ';')"
Dogrula ($y.Count -eq 1 -and $y[0].Tur -eq 'SurecCfg' -and $y[0].Once -eq 'NOTSET') 'CFG yedeği'

Dogrula ((Kontrol-Oge $OzelCs2Qos) -eq $false) 'QoS yokken ○ olmalı'
Dogrula ((Uygula-Oge $OzelCs2Qos $y) -eq $true) 'QoS uygulanmalı'
Dogrula ((Kontrol-Oge $OzelCs2Qos) -eq $true) 'QoS uygulandıktan sonra ✓ olmalı'
Dogrula ($y.Count -eq 2 -and $y[1].Tur -eq 'QosIlke' -and $y[1].Vardi -eq $false) 'QoS yedeği'

# GeriAl-Yedek: AgRss + SurecCfg + QosIlke
function Get-NetAdapter { param([switch]$Physical, $ErrorAction) @() }
$dosya = Join-Path $env:TEMP 'oa-test-gecikme-gerial.json'
@{ Tarih = 'x'; Kayitlar = @(
    @{ Tur = 'AgRss'; Kart = 'Ethernet'; Taban = 1; Tavan = 6; Maks = 3; Kuyruk = 2 },
    @{ Tur = 'SurecCfg'; Ad = 'cs2.exe'; Once = 'NOTSET' },
    @{ Tur = 'QosIlke'; Ad = 'CS2_DSCP_46'; Vardi = $false }
) } | ConvertTo-Json -Depth 4 | Set-Content $dosya -Encoding UTF8
$script:RssCagrilari = @(); $script:CfgCagrilari = @(); $script:QosCagrilari = @()
GeriAl-Yedek $dosya 6>$null
Remove-Item $dosya
Dogrula (($script:RssCagrilari -join ';') -eq 'Ethernet|1-6|3|2') "RSS geri alma: $($script:RssCagrilari -join ';')"
Dogrula (($script:CfgCagrilari -join ';') -eq 'cs2.exe|D=|E=|R=True') "CFG geri alma: $($script:CfgCagrilari -join ';')"
Dogrula (($script:QosCagrilari -join ';') -eq 'DEL|CS2_DSCP_46') "QoS geri alma: $($script:QosCagrilari -join ';')"

# --- 6. Nagle testi (sahte kayit defteri uzerinden)
function Nagle-Yollari { @([pscustomobject]@{ Kart = 'Ethernet'; Yol = 'HKLM:\TEST\NAGLE' }) }
$y.Clear()
Dogrula ((Kontrol-Oge $OzelNagle) -eq $false) 'Nagle yokken ○ olmalı'
Dogrula ((Uygula-Oge $OzelNagle $y 6>$null) -eq $true) 'Nagle uygulanmalı'
Dogrula ($y.Count -eq 3) 'Nagle 3 değer yedeklemeli'
Dogrula ((Kontrol-Oge $OzelNagle) -eq $true) 'Nagle uygulandıktan sonra ✓ olmalı'

'TAMAM'
