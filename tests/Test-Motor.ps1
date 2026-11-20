# Motor testi: kategori, rozet ve Al-Durum. Hicbir ayari degistirmez.
# Calistir: powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Motor.ps1
$ErrorActionPreference = 'Stop'
$betik = Join-Path (Split-Path -Parent $PSScriptRoot) 'OyunAyarlari.ps1'
. $betik -SadeceFonksiyonlar

function Dogrula([bool]$Kosul, [string]$Mesaj) { if (-not $Kosul) { throw "BAŞARISIZ: $Mesaj" } }

# Kategoriler
Dogrula ($Kategoriler.Count -eq 5) "5 kategori olmalı, $($Kategoriler.Count) var"
$adlar = @($Kategoriler | ForEach-Object { $_.Ad })
Dogrula (($adlar -join '|') -eq 'Gizlilik|Oyun ve gecikme|Ağ|Sistem|İleri ve tercihler') "kategori adları/sırası: $($adlar -join '|')"
$hepsi = @($Kategoriler | ForEach-Object { $_.Idler })
Dogrula ($hepsi.Count -eq (@($hepsi | Select-Object -Unique)).Count) 'kategorilerde tekrar eden Id var'
$fark = Compare-Object @($hepsi) @($Gruplar | ForEach-Object { $_.Id })
Dogrula (-not $fark) "kategori Id'leri gruplarla eşleşmiyor: $($fark | ForEach-Object { $_.InputObject })"

# Rozetler
Dogrula ((Al-Rozet 'gpumsi') -eq 'riskli') 'gpumsi rozeti'
Dogrula ((Al-Rozet 'ileri') -eq 'ölçülmemiş') 'ileri rozeti'
Dogrula ((Al-Rozet 'dns') -eq 'tercih') 'dns rozeti'
Dogrula ((Al-Rozet 'gorunum') -eq 'tercih') 'gorunum rozeti'
Dogrula ((Al-Rozet 'oyun') -eq '') 'oyun rozetsiz olmalı'

# Al-Durum
$d = @(Al-Durum)
Dogrula ($d.Count -eq $Gruplar.Count) "Al-Durum $($d.Count) grup döndürdü, $($Gruplar.Count) bekleniyordu"
foreach ($x in $d) {
    Dogrula ($x.Tamam -le $x.Toplam) "$($x.Id): Tamam > Toplam"
    Dogrula (@($x.Ogeler).Count -eq $x.Toplam) "$($x.Id): Ogeler sayısı Toplam'a eşit değil"
    Dogrula (@($x.Ogeler | Where-Object { $_.Durum }).Count -eq $x.Tamam) "$($x.Id): ✓ sayısı Tamam'a eşit değil"
    Dogrula (-not [string]::IsNullOrEmpty($x.Ad)) "$($x.Id): Ad boş"
}

# Toplam 0 olan grup
$bos = @{ Id = 'bos'; Ad = 'Boş'; Ogeler = @(@{ Tur = 'Ozel'; Etiket = 'x'; Kontrol = { $null }; Uygula = {} }) }
Dogrula ((Kontrol-Grup $bos).Toplam -eq 0) 'boş grup Toplam 0 olmalı'

# Kontrol tek gecis olmali: Kontrol-HepsiDurum her ogeyi bir kez kontrol eder ve durumu dondurur
$orjinal = ${function:Kontrol-Oge}
$script:Sayac = 0
function Kontrol-Oge($Oge) { $script:Sayac++; & $orjinal $Oge }
$script:LogYazici = { param($m, $r) }
$sonuc = @(Kontrol-HepsiDurum)
$ogeSayisi = ($Gruplar | ForEach-Object { @($_.Ogeler).Count } | Measure-Object -Sum).Sum
Dogrula ($script:Sayac -eq $ogeSayisi) "Kontrol-HepsiDurum $($script:Sayac) kontrol yaptı, $ogeSayisi bekleniyordu"
Dogrula ($sonuc.Count -eq $Gruplar.Count) "Kontrol-HepsiDurum $($sonuc.Count) grup döndürdü"
$script:LogYazici = $null
Set-Item function:Kontrol-Oge $orjinal

# Sistem tepkisi grubu (ReviOS'un yaptiklari) ve Chrome/Brave arka plan modu
$st = $Gruplar | Where-Object Id -eq 'sistemtepki'
Dogrula ($null -ne $st) 'sistemtepki grubu yok'
Dogrula (-not $st.Varsayilan) 'sistemtepki varsayılan olarak seçili olmamalı'
Dogrula ((Al-Rozet 'sistemtepki') -eq 'tercih') 'sistemtepki rozeti tercih olmalı'
Dogrula ((($Kategoriler | Where-Object Ad -eq 'Sistem').Idler) -contains 'sistemtepki') 'sistemtepki Sistem kategorisinde olmalı'
$stAnahtar = @($st.Ogeler | ForEach-Object { Oge-Anahtari $_ })
foreach ($beklenen in 'Reg|HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl|Win32PrioritySeparation',
                      'Reg|HKCU:\Software\Microsoft\Multimedia\Audio|UserDuckingPreference',
                      'Reg|HKCU:\Software\Microsoft\GameBar|UseNexusForGameBarEnabled',
                      'Reg|HKCU:\Software\Microsoft\GameBar|ShowStartupPanel',
                      'Ozel|MinIslemciDurumu', 'Ozel|DiskUykusu',
                      'Servis|WerSvc', 'Servis|RemoteRegistry', 'Servis|XblAuthManager', 'Servis|XblGameSave', 'Servis|XboxNetApiSvc') {
    Dogrula ($stAnahtar -contains $beklenen) "sistemtepki içinde yok: $beklenen"
}
$w = $st.Ogeler | Where-Object { $_.Ad -eq 'Win32PrioritySeparation' }
Dogrula ($w.Deger -eq 38) 'Win32PrioritySeparation 38 olmalı'
$tr = @(($Gruplar | Where-Object Id -eq 'tarayici').Ogeler | ForEach-Object { Oge-Anahtari $_ })
Dogrula ($tr -contains 'Reg|HKLM:\SOFTWARE\Policies\Google\Chrome|BackgroundModeEnabled') 'Chrome arka plan modu yok'
Dogrula ($tr -contains 'Reg|HKLM:\SOFTWARE\Policies\BraveSoftware\Brave|BackgroundModeEnabled') 'Brave arka plan modu yok'
# Guc ayari okuyucu: bu bilgisayarda min islemci AC degeri okunabilmeli (sayi)
Dogrula ((Oku-GucAyari '54533251-82be-4824-96c1-47b60b740d00' '893dee8e-2bef-41e0-89c6-b55d0929964c') -is [int]) 'min işlemci durumu okunamadı'

# Telemetri gruplari (Gemini + arastirma)
function Grup-Anahtarlari($Id) { @(($Gruplar | Where-Object Id -eq $Id).Ogeler | ForEach-Object { Oge-Anahtari $_ }) }
$beklenenGruplar = @{ derintelemetri = $true; tanilama = $false; donanimtelemetri = $true; uygulamatelemetri = $true }
foreach ($id in $beklenenGruplar.Keys) {
    $g = $Gruplar | Where-Object Id -eq $id
    Dogrula ($null -ne $g) "$id grubu yok"
    Dogrula ([bool]$g.Varsayilan -eq $beklenenGruplar[$id]) "$id varsayılanı yanlış"
    Dogrula ((($Kategoriler | Where-Object Ad -eq 'Gizlilik').Idler) -contains $id) "$id Gizlilik kategorisinde değil"
}
Dogrula ((Al-Rozet 'tanilama') -eq 'tercih') 'tanilama rozeti tercih olmalı'
$derin = Grup-Anahtarlari 'derintelemetri'
foreach ($b in 'Reg|HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\DiagLog|Start',
               'Reg|HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger|Start',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI|AllowRecallEnablement',
               'Reg|HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting|DontSendAdditionalData',
               'Reg|HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy|HasAcceptedPrivacyPolicy',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search|EnableDynamicContentInWSB',
               'Reg|HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement|ScoobeSystemSettingEnabled',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors|DisableLocation',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\WMDRM|DisableOnline',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy|LetAppsGetDiagnosticInfo',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy|LetAppsAccessLocation',
               'Gorev|\Microsoft\Windows\Diagnosis\|Scheduled',
               'Gorev|\Microsoft\Windows\CloudExperienceHost\|CreateObjectTask',
               'Gorev|\Microsoft\Windows\Shell\|FamilySafetyMonitor',
               'Gorev|\Microsoft\Windows\Device Information\|Device',
               'Gorev|\Microsoft\Windows\SettingSync\|BackgroundUploadTask',
               'Gorev|\Microsoft\Windows\PushToInstall\|Registration',
               'Gorev|\Microsoft\Windows\WDI\|ResolutionHost',
               'Servis|diagnosticshub.standardcollector.service', 'Servis|wisvc', 'Servis|RetailDemo',
               'Reg|HKCU:\Software\Policies\Microsoft\Windows\CloudContent|ConfigureWindowsSpotlight',
               'Reg|HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager|ContentDeliveryAllowed',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\Messaging|AllowMessageSync',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\System|EnableFontProviders',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform|NoGenTicket',
               'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat|DisablePCA') {
    Dogrula ($derin -contains $b) "derintelemetri içinde yok: $b"
}
$tani = Grup-Anahtarlari 'tanilama'
foreach ($b in 'Servis|DPS', 'Servis|WdiServiceHost', 'Servis|WdiSystemHost', 'Servis|PcaSvc', 'Reg|HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors|DisableSensors') {
    Dogrula ($tani -contains $b) "tanilama içinde yok: $b"
}
$don = Grup-Anahtarlari 'donanimtelemetri'
foreach ($b in 'Ozel|AmdKullanimVerisi', 'Servis|IntelSURService', 'Servis|IntelAnalyticsService') { Dogrula ($don -contains $b) "donanimtelemetri içinde yok: $b" }
$amd = ($Gruplar | Where-Object Id -eq 'donanimtelemetri').Ogeler | Where-Object { $_.Kimlik -eq 'AmdKullanimVerisi' }
if (-not (Test-Path 'HKLM:\SOFTWARE\AMD\CN')) { Dogrula ($null -eq (Kontrol-Oge $amd)) 'AMD yokken AMD öğesi "bu bilgisayarda yok" olmalı' }
$uyg = Grup-Anahtarlari 'uygulamatelemetri'
foreach ($b in 'Reg|HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry|SendTelemetry',
               'Reg|HKCU:\Software\Policies\Microsoft\Office\16.0\Common|qmenable',
               'Reg|HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback|Enabled',
               'Gorev|\Microsoft\Office\|Office Background Push Maintenance') { Dogrula ($uyg -contains $b) "uygulamatelemetri içinde yok: $b" }
# Kullanicinin hariç tuttuklari hiçbir grupta olmamali
$hepsi = foreach ($g in $Gruplar) { foreach ($o in $g.Ogeler) { Oge-Anahtari $o } }
foreach ($yasak in 'DisableDiagnosticDataViewer', 'AllowCommercialDataPipeline', 'AllowUpdateComplianceProcessing', 'MaxTelemetryAllowed',
                   'NVIDIA', 'NvTelemetry', 'KernelCeipTask', 'BthSQM', 'Uploader', 'DmClient', 'QueueReporting', 'Mozilla',
                   'TELEMETRY_OPTOUT', 'DO_NOT_TRACK', 'VisualStudio', 'SpynetReporting', 'SubmitSamplesConsent',
                   'FamilySafetyRefreshTask', 'Servis|lfsvc', 'LetAppsAccessMicrophone', 'LetAppsAccessCamera') {
    Dogrula (-not ($hepsi | Where-Object { $_ -like "*$yasak*" })) "hariç tutulan ayar eklenmiş: $yasak"
}

'TAMAM'
