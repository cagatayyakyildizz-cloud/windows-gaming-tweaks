# =====================================================================
#  src\Gruplar.ps1 - Tum ayar gruplari, kategoriler ve rozetler
# =====================================================================

$P   = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows'
$CU  = 'HKCU:\Software\Microsoft\Windows\CurrentVersion'
$CDM = "$CU\ContentDeliveryManager"

$Gruplar = @(
    @{ Id = 'gizlilik'; Varsayilan = $true; Ad = 'Gizlilik ve telemetri'
       Aciklama = 'Telemetri en düşük seviye, reklam kimliği, etkinlik geçmişi, önerilen/otomatik yüklenen uygulamalar, Bing/Cortana araması, yazma ve mürekkep verisi, geri bildirim istekleri, hata raporlama ve güncellemelerin P2P paylaşımı kapatılır. Windows Update, Defender ve Store etkilenmez.'
       Ogeler = @(
        (Rk "$P\DataCollection" 'AllowTelemetry' 0), (Rk "$P\DataCollection" 'DoNotShowFeedbackNotifications' 1),
        (Rk "$P\DataCollection" 'AllowDeviceNameInTelemetry' 0), (Rk "$P\DataCollection" 'LimitDiagnosticLogCollection' 1),
        (Rk "$P\DataCollection" 'LimitDumpCollection' 1), (Rk "$P\DataCollection" 'DisableOneSettingsDownloads' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\SQMClient\Windows' 'CEIPEnable' 0),
        (Rk "$P\AppCompat" 'AITEnable' 0), (Rk "$P\AppCompat" 'DisableInventory' 1), (Rk "$P\AppCompat" 'DisableUAR' 1),
        (Rk "$P\Windows Error Reporting" 'Disabled' 1),
        (Rk "$P\AdvertisingInfo" 'DisabledByGroupPolicy' 1), (Rk "$CU\AdvertisingInfo" 'Enabled' 0),
        (Rk "$P\System" 'EnableActivityFeed' 0), (Rk "$P\System" 'PublishUserActivities' 0), (Rk "$P\System" 'UploadUserActivities' 0),
        (Rk "$P\CloudContent" 'DisableWindowsConsumerFeatures' 1), (Rk "$P\CloudContent" 'DisableSoftLanding' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableTailoredExperiencesWithDiagnosticData' 1),
        (Rk $CDM 'SilentInstalledAppsEnabled' 0), (Rk $CDM 'SystemPaneSuggestionsEnabled' 0), (Rk $CDM 'SoftLandingEnabled' 0),
        (Rk $CDM 'SubscribedContent-338388Enabled' 0), (Rk $CDM 'SubscribedContent-338389Enabled' 0),
        (Rk $CDM 'SubscribedContent-353694Enabled' 0), (Rk $CDM 'SubscribedContent-353696Enabled' 0),
        (Rk "$P\Windows Search" 'AllowCortana' 0), (Rk "$P\Windows Search" 'DisableWebSearch' 1), (Rk "$P\Windows Search" 'ConnectedSearchUseWeb' 0),
        (Rk "$CU\Search" 'BingSearchEnabled' 0), (Rk "$CU\Search" 'CortanaConsent' 0),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitInkCollection' 1),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization' 'RestrictImplicitTextCollection' 1),
        (Rk 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' 'HarvestContacts' 0),
        (Rk 'HKCU:\Software\Microsoft\Personalization\Settings' 'AcceptedPrivacyPolicy' 0),
        (Rk 'HKCU:\Software\Microsoft\Input\TIPC' 'Enabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Siuf\Rules' 'NumberOfSIUFInPeriod' 0),
        (Rk "$CU\Explorer\Advanced" 'Start_TrackProgs' 0),
        (Rk "$P\DeliveryOptimization" 'DODownloadMode' 0)
       ) },

    @{ Id = 'oyun'; Varsayilan = $true; Ad = 'Oyun ayarları'
       Aciklama = 'Oyun Modu açık, arka planda oyun kaydı (Game DVR) kapalı, fare ivmesi kapalı, multimedya zamanlayıcısında oyunlara biraz daha CPU payı (SystemResponsiveness = 10). Fare ivmesi anında geçerli olur. HAGS ayarı ayrı tekil karttadır.'
       Ogeler = @(
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'AutoGameModeEnabled' 1), (Rk 'HKCU:\Software\Microsoft\GameBar' 'AllowAutoGameMode' 1),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_Enabled' 0), (Rk "$CU\GameDVR" 'AppCaptureEnabled' 0), (Rk "$P\GameDVR" 'AllowGameDVR' 0),
        (Rk 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'), (Rk 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'), (Rk 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'SystemResponsiveness' 10),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'GPU Priority' 8),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Priority' 6),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'Scheduling Category' 'High' 'String'),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games' 'SFIO Priority' 'High' 'String')
       ) },

    @{ Id = 'hagskapali'; Varsayilan = $false; Ad = 'HAGS kapalı (CPU-limitli oyunlar)'
       Aciklama = 'Donanım hızlandırmalı GPU zamanlamasını (HwSchMode = 1) kapatır. CS2 gibi ağır CPU-limitli rekabetçi oyunlarda ve Discord/OBS açıkken daha tutarlı %1 low verebilir. DİKKAT: RTX 40/50 serisinde DLSS 3/4 Frame Generation kullanıyorsan bunu uygulama (HAGS açık kalmalıdır). Yeniden başlatma ister.'
       Ogeler = @( (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' 'HwSchMode' 1 'DWord' 'Donanım hızlandırmalı GPU zamanlaması (HAGS) kapalı') ) },

    @{ Id = 'servis'; Varsayilan = $true; Ad = 'Telemetri servisleri'
       Aciklama = 'DiagTrack (telemetri toplayıcı) ve dmwappushservice kapatılır. Çevrimdışı haritalar servisi (MapsBroker) sadece gerekince çalışır.'
       Ogeler = @( (Sk 'DiagTrack' 4), (Sk 'dmwappushservice' 4), (Sk 'MapsBroker' 3) ) },

    @{ Id = 'gorev'; Varsayilan = $true; Ad = 'Veri toplayan zamanlanmış görevler'
       Aciklama = 'Uyumluluk telemetrisi, Müşteri Deneyimi Programı, disk tanılama veri toplayıcı, Office performans izleyicisi, Chrome kullanım verisi görevleri, Haritalar bildirimleri ve uzaktan ayar indirme görevi kapatılır. Bilgisayarda olmayan görevler atlanır. Tarayıcı ve Office güncelleme görevlerine dokunulmaz.'
       Ogeler = @(
        (Gk 'Microsoft Compatibility Appraiser' '\Microsoft\Windows\Application Experience\'), (Gk 'ProgramDataUpdater' '\Microsoft\Windows\Application Experience\'),
        (Gk 'MareBackup' '\Microsoft\Windows\Application Experience\'),
        (Gk 'Consolidator' '\Microsoft\Windows\Customer Experience Improvement Program\'), (Gk 'UsbCeip' '\Microsoft\Windows\Customer Experience Improvement Program\'),
        (Gk 'Proxy' '\Microsoft\Windows\Autochk\'),
        (Gk 'Microsoft-Windows-DiskDiagnosticDataCollector' '\Microsoft\Windows\DiskDiagnostic\'),
        (Gk 'MapsToastTask' '\Microsoft\Windows\Maps\'), (Gk 'RefreshCache' '\Microsoft\Windows\Flighting\OneSettings\'),
        (Gk 'Office Performance Monitor' '\Microsoft\Office\'),
        (Gk 'RunPlatformExperienceHelper_*')
       ) },

    @{ Id = 'ag'; Varsayilan = $true; Ad = 'Ağ: NetBIOS, LLMNR ve kart güç tasarrufu'
       Aciklama = 'Eski isim çözümleme protokolleri NetBIOS ve LLMNR kapatılır (güvenlik). Ağ kartındaki güç tasarrufu özellikleri (Energy Efficient Ethernet, Green Ethernet, PCIe güç tasarrufu vb.) kartta varsa kapatılır. İnternet birkaç saniye kopabilir.'
       Ogeler = @( $OzelNetBIOS, (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' 'EnableMulticast' 0), $OzelAgGuc ) },

    @{ Id = 'agkarti'; Varsayilan = $false; Ad = 'Ağ kartı gecikme ayarları'
       Aciklama = 'Kablolu ve kablosuz ağ kartı sürücüsünün gecikme ayarları: paketleri biriktirip topluca işleme (Interrupt Moderation), büyük paket birleştirme (LSO) ve akış denetimi kapatılır, alım ve gönderim tamponları 512 yapılır (gereksiz yerel kuyruk şişmesini önler), ağdan uyandırma kapatılır. Kartın desteklemediği ayar atlanır. Yan etkileri: yoğun indirmede işlemci kullanımı artar; ağdan uyandırma (Wake-on-LAN) kullanıyorsan uygulama. Uygularken ve geri alırken internet birkaç saniye kesilir.'
       Ogeler = @(
        (Ak '*InterruptModeration' 0 'Kesme biriktirme (Interrupt Moderation) kapalı'),
        (Ak '*FlowControl' 0 'Akış denetimi (Flow Control) kapalı'),
        (Ak '*LsoV2IPv4' 0 'Büyük paket birleştirme (LSO v2, IPv4) kapalı'),
        (Ak '*LsoV2IPv6' 0 'Büyük paket birleştirme (LSO v2, IPv6) kapalı'),
        (Ak '*ReceiveBuffers' 512 'Alım tamponu 512'),
        (Ak '*TransmitBuffers' 512 'Gönderim tamponu 512'),
        (Ak '*WakeOnMagicPacket' 0 'Ağdan uyandırma (Magic Packet) kapalı'),
        (Ak '*WakeOnPattern' 0 'Ağdan uyandırma (Pattern Match) kapalı')
       ) },

    @{ Id = 'agrss'; Varsayilan = $false; Ad = 'Ağ kartı RSS çekirdek yerleşimi'
       Aciklama = 'Ağ kartının paket işleme kuyruklarını (Receive Side Scaling) Core 0''dan ayırıp üst P-Core çekirdeklerine taşır (8+ izlekli işlemcide; hibrit Intel''de E-Core''a taşmaz). Uygularken internet birkaç saniye kesilir, yeniden başlatma gerektirmez.'
       Ogeler = @( $OzelAgRss ) },

    @{ Id = 'agrsc'; Varsayilan = $false; Ad = 'Ağ kartı paket birleştirme (RSC) kapalı'
       Aciklama = 'Ağ kartının gelen küçük TCP paketlerini sürücü katmanında birleştirmesini (Receive Segment Coalescing) kapatır; destekleyen kartlarda online oyun paket gecikme dalgalanmasını (jitter) azaltır. Desteklemeyen kartlarda otomatik atlanır.'
       Ogeler = @( $OzelAgRsc ) },

    @{ Id = 'afdudp'; Varsayilan = $false; Ad = 'AFD UDP hızlı çekirdek yolu'
       Aciklama = 'Windows AFD sürücüsünde UDP paketlerini hızlı çekirdek yoluna alan eşikleri yükseltir (FastSendDatagramThreshold = 65536, FastCopyReceiveThreshold = 65536) ve DoNotHoldNicBuffers = 1 yapar. Rekabetçi UDP oyunları içindir; yeniden başlatma ister.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastSendDatagramThreshold' 65536 'DWord' 'AFD UDP hızlı gönderim eşiği (65536)'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'FastCopyReceiveThreshold' 65536 'DWord' 'AFD UDP hızlı alım eşiği (65536)'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Services\AFD\Parameters' 'DoNotHoldNicBuffers' 1 'DWord' 'AFD ağ kartı tamponlarını bekletme kapalı')
       ) },

    @{ Id = 'nagle'; Varsayilan = $false; Ad = 'Nagle algoritması kapalı (TCPNoDelay)'
       Aciklama = 'Aktif fiziksel ağ kartlarında TCP paket biriktirmeyi (TcpAckFrequency = 1, TCPNoDelay = 1, TcpDelAckTicks = 0) kapatır. TCP tabanlı oyun/istemci tepkilerini hızlandırabilir; yeniden başlatma ister.'
       Ogeler = @( $OzelNagle ) },

    @{ Id = 'cs2qos'; Varsayilan = $false; Ad = 'cs2.exe UDP QoS önceliği (DSCP 46)'
       Aciklama = 'cs2.exe sürecinin giden UDP paketlerine Windows QoS politikası ile DSCP 46 (Expedited Forwarding) öncelik etiketi ekler. Modem/router QoS destekliyorsa oyun paketlerine öncelik tanınır; desteklemiyorsa zararsızca yok sayılır.'
       Ogeler = @( $OzelCs2Qos ) },

    @{ Id = 'netthrottling'; Varsayilan = $false; Ad = 'Ağ hız sınırı kapalı (NetworkThrottlingIndex)'
       Aciklama = 'Multimedya/oyun çalışırken Windows''un arka plan ağ trafiğine koyduğu 10 paket/ms (~120 Mbps) sınırını kaldırır (NetworkThrottlingIndex = 0xFFFFFFFF). Gigabit bağlantıda oyun + indirme/yayın sırasında faydalı olabilir; çok eski sistemlerde ses çıtırtısı yaparsa geri al.'
       Ogeler = @( (Rk 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile' 'NetworkThrottlingIndex' -1 'DWord' 'MMCSS ağ paket sınırı kapalı (NetworkThrottlingIndex)') ) },

    @{ Id = 'acilis'; Varsayilan = $false; Ad = 'Açılış zamanlayıcısı: Windows varsayılanı'
       Aciklama = 'ReviOS ve bazı ince ayar araçlarının açılışa eklediği zamanlayıcı ayarlarını (useplatformtick, disabledynamictick, useplatformclock) kaldırıp Windows varsayılanına döndürür. Bu ayarların oyunlara faydası kanıtlanmış değil; bazı bilgisayarlarda gecikmeyi artırabilir ve 0x101 mavi ekranında şüphelidir, ama kesin kanıt yok. Yeniden başlatma ister.'
       Ogeler = @(
        (Bk 'useplatformtick' 'useplatformtick kaldırılmış'),
        (Bk 'disabledynamictick' 'disabledynamictick kaldırılmış'),
        (Bk 'useplatformclock' 'useplatformclock kaldırılmış')
       ) },

    @{ Id = 'dns'; Varsayilan = $false; Ad = 'DNS: Cloudflare (1.1.1.1)'
       Aciklama = 'Bağlı kablolu/kablosuz kartların DNS sunucusu 1.1.1.1 ve 1.0.0.1 yapılır. Şirket veya okul ağındaysan işaretleme.'
       Ogeler = @( $OzelDNS ) },

    @{ Id = 'guc'; Varsayilan = $true; Ad = 'USB ve PCIe güç tasarrufu (gecikme)'
       Aciklama = 'Güç planında USB seçici askıya alma ve PCIe bağlantı durumu güç yönetimi (ASPM) kapatılır; fare, klavye ve USB denetleyicileri için "güç tasarrufu için bilgisayar bu aygıtı kapatabilir" seçeneği kaldırılır. Uyku/uyanma geçişlerinden kaynaklanan küçük gecikme sıçramalarını önler. Dizüstü bilgisayarda pil süresini biraz kısaltabilir.'
       Ogeler = @( $OzelUsb, $OzelPcie, $OzelGirisCihazi ) },

    @{ Id = 'guvenlik'; Varsayilan = $true; Ad = 'Güvenlik ve sistem düzeltmeleri'
       Aciklama = 'Kullanıcı Hesabı Denetimi (UAC) varsayılan seviyede açılır, sunucu ayarı LargeSystemCache kapatılır, bellek sıkıştırma açılır, Internet Explorer 11 / Work Folders / PowerShell 2.0 kaldırılır. UAC ve özellikler yeniden başlatma ister.'
       Ogeler = @(
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'ConsentPromptBehaviorAdmin' 5),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'PromptOnSecureDesktop' 1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'LargeSystemCache' 0),
        $OzelBellekSikistirma,
        (Ok 'Internet-Explorer-Optional-amd64'), (Ok 'WorkFolders-Client'), (Ok 'MicrosoftWindowsPowerShellV2Root')
       ) },

    @{ Id = 'surucu'; Varsayilan = $false; Ad = 'Windows Update sürücü değiştirmesin'
       Aciklama = 'Windows Update elle kurduğun sürücüleri (NVIDIA vb.) eski sürümlerle değiştirmez. Bundan sonra sürücüleri elle güncellemen gerekir.'
       Ogeler = @( (Rk "$P\WindowsUpdate" 'ExcludeWUDriversInQualityUpdate' 1), (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\DriverSearching' 'SearchOrderConfig' 0) ) },

    @{ Id = 'tcp'; Varsayilan = $false; Ad = 'Düşük gecikme: TCP Auto-Tuning kapalı'
       Aciklama = 'Yükleme yaparken ping artışını azaltır (bizim ölçümde +21 ms yerine +7 ms). Ama tek bağlantılı indirmeleri (tarayıcıdan dosya, yurt dışı sunucular) yavaşlatabilir. Steam gibi çok bağlantılı indirmeler etkilenmez.'
       Ogeler = @( $OzelAutoTuning ) },

    @{ Id = 'trim'; Varsayilan = (Test-OtomatikBakimKapali); Ad = 'SSD haftalık TRIM'
       Aciklama = 'Windows SSD''ye TRIM komutunu Otomatik Bakım sırasında gönderir. Otomatik Bakım kapalıysa (ReviOS, PC-Tuning vb. kapatır) TRIM hiç çalışmaz ve dolu SSD''ler zamanla yavaşlar. Bu grup, Otomatik Bakım''ı açmadan her çarşamba 18:00''de sadece TRIM yapan bir görev oluşturur ve hemen bir kez çalıştırır. Bilgisayar o saatte kapalıysa açılınca çalışır. Otomatik Bakım kapalı bilgisayarlarda varsayılan olarak işaretli gelir.'
       Ogeler = @( $OzelTrim ) },

    @{ Id = 'ekgizlilik'; Varsayilan = $true; Ad = 'Ek gizlilik ve güvenlik'
       Aciklama = 'WPBT kapalı (anakartın BIOS''tan Windows''a sessizce program kurması engellenir), otomatik oynatma kapalı, Uzak Yardım kapalı, yeniden başlatma sonrası otomatik oturum açma kapalı, Copilot, haberler ve ilgi alanları, kilit ekranı reklamları, Ayarlar''daki çevrimiçi ipuçları, yazma içgörüleri, cihaz takınca üretici yazılımı indirme, cihazlar arası pano, ayar eşitleme, Cihazımı Bul, Store arama önerileri kapalı; tüm uygulamalar için konum erişimi kapalı; dosya uzantıları görünür.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'DisableWpbtExecution' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoDriveTypeAutoRun' 255),
        (Rk "$CU\Explorer\AutoplayHandlers" 'DisableAutoplay' 1),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance' 'fAllowToGetHelp' 0),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'DisableAutomaticRestartSignOn' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'AllowOnlineTips' 0),
        (Rk 'HKCU:\SOFTWARE\Microsoft\input\Settings' 'InsightsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Device Metadata' 'PreventDeviceMetadataFromNetwork' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Feeds' 'EnableFeeds' 0),
        (Rk "$CU\Feeds" 'ShellFeedsTaskbarViewMode' 2),
        (Rk $CDM 'RotatingLockScreenEnabled' 0), (Rk $CDM 'RotatingLockScreenOverlayEnabled' 0), (Rk $CDM 'SubscribedContent-338393Enabled' 0),
        (Rk "$P\System" 'AllowCrossDeviceClipboard' 0),
        (Rk "$P\SettingSync" 'DisableSettingSync' 2), (Rk "$P\SettingSync" 'DisableSettingSyncUserOverride' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' 'AllowFindMyDevice' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\WindowsStore' 'DisableStoreSearchSuggestions' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Deny' 'String'),
        (Rk "$CU\Explorer\Advanced" 'HideFileExt' 0)
       ) },

    @{ Id = 'tarayici'; Varsayilan = $true; Ad = 'Tarayıcı gizliliği (Edge, Chrome, Brave)'
       Aciklama = 'Politika ile: Edge''in tanılama verisi, öneriler, alışveriş, Rewards, Copilot/Kenar Çubuğu, yeni sekme haber akışı ve arka planda çalışma/ön yükleme kapatılır. Chrome''un kullanım istatistikleri, Privacy Sandbox (reklam konuları/ölçüm), GenAI model eğitim paylaşımı ve arka planda çalışması kapatılır. Brave''in Rewards, Wallet, VPN, Leo AI, haberler, Talk, Tor, Stats Ping ve P3A kapatılır. Standart Güvenli Tarama koruması açık kalır.'
       Ogeler = @(
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'DiagnosticData' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'PersonalizationReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ShowRecommendationsEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HideFirstRunExperience' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'UserFeedbackAllowed' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ConfigureDoNotTrack' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'AlternateErrorPagesEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeCollectionsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeShoppingAssistantEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'MicrosoftEdgeInsiderPromotionEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ShowMicrosoftRewards' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'WebWidgetAllowed' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'EdgeAssetDeliveryServiceEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'WalletDonationEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'DefaultBrowserSettingsCampaignEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BackgroundModeEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'NewTabPageContentEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'CopilotCDPPageContext' 0), (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'Microsoft365CopilotChatIconEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'SpotlightExperiencesAndRecommendationsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'MetricsReportingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'DeviceMetricsReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'UserFeedbackAllowed' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'ChromeCleanupReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'ChromeCleanupEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'SafeBrowsingExtendedReportingEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BackgroundModeEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'PrivacySandboxPromptEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'PrivacySandboxAdTopicsEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'PrivacySandboxSiteEnabledAdsEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'PrivacySandboxAdMeasurementEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'GenAiDefaultSettings' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BackgroundModeEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveRewardsDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveWalletDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveVPNDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveAIChatEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveStatsPingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveNewsDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveTalkDisabled' 1), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'TorDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'BraveP3AEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'UrlKeyedAnonymizedDataCollectionEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'SafeBrowsingExtendedReportingEnabled' 0), (Rk 'HKLM:\SOFTWARE\Policies\BraveSoftware\Brave' 'MetricsReportingEnabled' 0)
       ) },

    @{ Id = 'kullanim'; Varsayilan = $true; Ad = 'Kullanım kolaylığı'
       Aciklama = 'Menüler gecikmesiz açılır, Gezgin klasör türünü tahmin etmeye çalışmaz (klasörler daha hızlı açılır), 15''ten fazla dosya seçilince sağ tık menüsü kısıtlanmaz, Shift''e 5 kez basınca çıkan Yapışkan Tuşlar ve Filtre Tuşları kısayolları kapanır (oyunda pencere açılmaz), Hızlı Başlangıç kapatılır (her kapatmada tam kapanma, sürücü sorunlarını önler).'
       Ogeler = @(
        (Rk 'HKCU:\Control Panel\Desktop' 'MenuShowDelay' '0' 'String'),
        (Rk 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\AllFolders\Shell' 'FolderType' 'NotSpecified' 'String'),
        (Rk "$CU\Explorer" 'MultipleInvokePromptMinimum' 300),
        (Rk 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '0' 'String'),
        (Rk 'HKCU:\Control Panel\Accessibility\Keyboard Response' 'Flags' '0' 'String'),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled' 0)
       ) },

    @{ Id = 'ntfs'; Varsayilan = $true; Ad = 'NTFS: son erişim zamanı ve 8.3 adları kapalı'
       Aciklama = 'Her dosya okunduğunda "son erişim" tarihinin diske yazılması ve eski DOS tarzı kısa dosya adlarının (8.3) oluşturulması kapatılır. Gereksiz disk yazmasını azaltır. Yeniden başlatma ister. Sadece çok eski 16 bit programlar 8.3 adlarına ihtiyaç duyar.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisableLastAccessUpdate' -2147483647),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'NtfsDisable8dot3NameCreation' 1)
       ) },

    @{ Id = 'derintelemetri'; Varsayilan = $true; Ad = 'Derin Windows telemetrisi'
       Aciklama = 'DiagTrack kapalıyken bile çalışan izleme oturumları (AutoLogger: DiagLog, SQMLogger, DiagTrack dinleyicileri) kapatılır. Windows 11 yapay zekâ / Recall / Click to Do, hata raporlama ek ayarları, el yazısı veri paylaşımı, çevrimiçi konuşma tanıma, yazma kişiselleştirmesi, arama kutusundaki günlük içerik ve bulut araması, Başlat önerileri ve hesap bildirimleri, "kurulumu tamamla" ekranı, konum politikası, Windows Media DRM çevrimiçi erişimi, Media Player kullanım takibi, Spotlight ve önerilen içerik, mağazanın sessizce uygulama kurması, mesaj eşitleme, çevrimiçi yazı tipi indirme, çevrimdışı harita indirme, Insider / deneme yapılandırması, program uyumluluk izleme ve KMS doğrulama verisi kapatılır. Uygulamaların tanılama bilgisi, hesap, arama geçmişi, kişiler, mesajlar, görevler ve konuma erişimi engellenir (mikrofon ve kamera açık kalır). Telemetri / tanılama görevleri ve servisleri (Diagnostics Hub, Insider, Mağaza demo) kapatılır.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\AutoLogger-Diagtrack-Listener' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\Diagtrack-Listener' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\DiagLog' 'Start' 0),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\SQMLogger' 'Start' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableClickToDo' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'Disabled' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'DontSendAdditionalData' 1),
        (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting' 'LoggingDisabled' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports' 'PreventHandwritingErrorReports' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\TabletPC' 'PreventHandwritingDataSharing' 1),
        (Rk 'HKCU:\Software\Microsoft\Speech_OneCore\Settings\OnlineSpeechPrivacy' 'HasAcceptedPrivacyPolicy' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\InputPersonalization' 'AllowInputPersonalization' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'EnableDynamicContentInWSB' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowSearchToUseLocation' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDynamicSearchBoxEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsDeviceSearchHistoryEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsMSACloudSearchEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings' 'IsAADCloudSearchEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_AccountNotifications' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocation' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableLocationScripting' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\WMDRM' 'DisableOnline' 1),
        (Rk 'HKCU:\Software\Microsoft\MediaPlayer\Preferences' 'UsageTracking' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsGetDiagnosticInfo' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessAccountInfo' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessCallHistory' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessContacts' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessMessaging' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessTasks' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessLocation' 2),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableCloudOptimizedContent' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableConsumerAccountStateContent' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'ConfigureWindowsSpotlight' 2),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableThirdPartySuggestions' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightFeatures' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightWindowsWelcomeExperience' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnActionCenter' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightOnSettings' 1),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'ContentDeliveryAllowed' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'PreInstalledAppsEverEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'OemPreInstalledAppsEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager' 'FeatureManagementEnabled' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Messaging' 'AllowMessageSync' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'EnableFontProviders' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AutoDownloadAndUpdateMapData' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Maps' 'AllowUntriggeredNetworkTrafficOnSettingsPage' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds' 'AllowBuildPreview' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds' 'EnableConfigFlighting' 0),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppCompat' 'DisablePCA' 1),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\CurrentVersion\Software Protection Platform' 'NoGenTicket' 1),
        (Gk 'StartupAppTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'PcaPatchDbTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'SdbinstMergeDbTask' '\Microsoft\Windows\Application Experience\'),
        (Gk 'Sqm-Tasks' '\Microsoft\Windows\PI\'),
        (Gk 'GatherNetworkInfo' '\Microsoft\Windows\NetTrace\'),
        (Gk 'AnalyzeSystem' '\Microsoft\Windows\Power Efficiency Diagnostics\'),
        (Gk 'MapsUpdateTask' '\Microsoft\Windows\Maps\'),
        (Gk 'CreateObjectTask' '\Microsoft\Windows\CloudExperienceHost\'),
        (Gk 'RecommendedTroubleshootingScanner' '\Microsoft\Windows\Diagnosis\'),
        (Gk 'Scheduled' '\Microsoft\Windows\Diagnosis\'),
        (Gk 'FamilySafetyMonitor' '\Microsoft\Windows\Shell\'),
        (Gk 'Device' '\Microsoft\Windows\Device Information\'),
        (Gk 'Device User' '\Microsoft\Windows\Device Information\'),
        (Gk 'Diagnostics' '\Microsoft\Windows\DiskFootprint\'),
        (Gk 'BackgroundUploadTask' '\Microsoft\Windows\SettingSync\'),
        (Gk 'NetworkStateChangeTask' '\Microsoft\Windows\SettingSync\'),
        (Gk 'LoginCheck' '\Microsoft\Windows\PushToInstall\'),
        (Gk 'Registration' '\Microsoft\Windows\PushToInstall\'),
        (Gk 'Notifications' '\Microsoft\Windows\Location\'),
        (Gk 'WindowsActionDialog' '\Microsoft\Windows\Location\'),
        (Gk 'SpeechModelDownloadTask' '\Microsoft\Windows\Speech\'),
        (Gk 'ResolutionHost' '\Microsoft\Windows\WDI\'),
        (Sk 'diagnosticshub.standardcollector.service' 4), (Sk 'wisvc' 4), (Sk 'RetailDemo' 4)
       ) },

    @{ Id = 'tanilama'; Varsayilan = $false; Ad = 'Tanılama servisleri ve sensörler (yan etkili)'
       Aciklama = 'Tanılama ilkesi servisleri (DPS, WdiServiceHost, WdiSystemHost, diagsvc), WdiContextLog oturumu ve Program Uyumluluk Yardımcısı (PcaSvc) kapatılır, sensörler politika ile kapatılır. Yan etkileri: Windows''un yerleşik sorun gidericileri (ör. Ağ Sorun Gidericisi) çalışmaz, çok eski bazı oyunların uyumluluk katmanı etkilenebilir, laptop / tablette ekran döndürme ve ortam ışığı sensörü kapanır.'
       Ogeler = @(
        (Sk 'DPS' 4), (Sk 'WdiServiceHost' 4), (Sk 'WdiSystemHost' 4), (Sk 'diagsvc' 4), (Sk 'PcaSvc' 4),
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\WMI\Autologger\WdiContextLog' 'Start' 0 'DWord' 'WdiContextLog ETW oturumu kapalı'),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' 'DisableSensors' 1)
       ) },

    @{ Id = 'uwparkaplan'; Varsayilan = $false; Ad = 'UWP arka plan uygulamaları kapalı'
       Aciklama = 'Windows Store (UWP) uygulamalarının (Hava Durumu, Fotoğraflar, Haberler vb.) sen açmadan arka planda sessizce CPU/RAM kullanmasını kapatır (GlobalUserDisabled = 1). Normal masaüstü oyunları ve programları etkilenmez.'
       Ogeler = @( (Rk 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' 'GlobalUserDisabled' 1 'DWord' 'UWP arka plan uygulamaları kapalı') ) },

    @{ Id = 'donanimtelemetri'; Varsayilan = $true; Ad = 'Donanım sürücüsü telemetrisi (AMD, Intel)'
       Aciklama = 'AMD yazılımı kuruluysa AMD kullanım verisi toplama kapatılır. Intel kullanım raporu ve analiz servisleri (IntelSURService, IntelAnalyticsService) ve Intel telemetri görevleri kapatılır. Bu donanım / yazılım yoksa hiçbir şey yapılmaz. Sürücülere, FreeSync''e veya kontrol panellerine dokunulmaz.'
       Ogeler = @(
        $OzelAmdKullanim,
        (Sk 'IntelSURService' 4), (Sk 'IntelAnalyticsService' 4),
        (Gk '*Intel*Telemetry*'), (Gk '*IntelSUR*')
       ) },

    @{ Id = 'uygulamatelemetri'; Varsayilan = $true; Ad = 'Office telemetrisi'
       Aciklama = 'Microsoft Office (2016 / 2019 / 2021 / 365) için telemetri, müşteri deneyimi programı, müşteri verisi gönderimi ve geri bildirim (e-posta / ekran görüntüsü ekleme dahil) politika ile kapatılır; Office telemetri aracısı ve arka plan gönderme bakım görevleri kapatılır. Office güncelleme görevlerine dokunulmaz. Office kurulu değilse politika yine yazılır, zararı yoktur.'
       Ogeler = @(
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry' 'SendTelemetry' 3),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\ClientTelemetry' 'DisableTelemetry' 1),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common' 'qmenable' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common' 'sendcustomerdata' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'Enabled' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'IncludeEmail' 0),
        (Rk 'HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Feedback' 'IncludeScreenshot' 0),
        (Gk 'OfficeTelemetryAgentLogOn*'), (Gk 'OfficeTelemetryAgentFallBack*'),
        (Gk 'Office Background Push Maintenance' '\Microsoft\Office\')
       ) },

    @{ Id = 'sistemtepki'; Varsayilan = $false; Ad = 'Sistem tepkisi ve arka plan (ReviOS ayarları)'
       Aciklama = 'ReviOS''un kendiliğinden yaptığı ayarlar; ReviOS olmayan bilgisayara aynı kurulumu taşımak için: ön plandaki programa daha kısa ve öncelikli işlemci dilimi (Win32PrioritySeparation = 38), iletişim sırasında diğer seslerin kısılması kapalı, Game Bar açılış paneli ve kumanda tuşu kapalı, minimum işlemci durumu %100 ve disk uykusu kapalı (fişe takılıyken; laptopta pil tüketimini artırır), hata raporlama ve uzak kayıt defteri servisleri kapalı, Xbox servisleri kapalı (Xbox uygulaması / Game Pass kullanıyorsan uygulama).'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl' 'Win32PrioritySeparation' 38),
        (Rk 'HKCU:\Software\Microsoft\Multimedia\Audio' 'UserDuckingPreference' 3),
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'UseNexusForGameBarEnabled' 0),
        (Rk 'HKCU:\Software\Microsoft\GameBar' 'ShowStartupPanel' 0),
        $OzelMinIslemci, $OzelDiskUykusu,
        (Sk 'WerSvc' 4), (Sk 'RemoteRegistry' 4),
        (Sk 'XblAuthManager' 4), (Sk 'XblGameSave' 4), (Sk 'XboxNetApiSvc' 4)
       ) },

    @{ Id = 'gorunum'; Varsayilan = $false; Ad = 'Görünüm ve kişisel tercihler'
       Aciklama = 'Kişisel tercih, performansa etkisi yok denecek kadar az: saydamlık efektleri kapalı, gizli dosyalar görünür, pano geçmişi (Win+V) kapalı, Depolama Algılayıcısı (otomatik çöp temizliği) kapalı.'
       Ogeler = @(
        (Rk "$CU\Themes\Personalize" 'EnableTransparency' 0),
        (Rk "$CU\Explorer\Advanced" 'Hidden' 1),
        (Rk 'HKCU:\Software\Microsoft\Clipboard' 'EnableClipboardHistory' 0),
        (Rk "$CU\StorageSense\Parameters\StoragePolicy" '01' 0)
       ) },

    @{ Id = 'ileri'; Varsayilan = $false; Ad = 'İleri seviye: çekirdek RAM kilidi & bulut bildirimi'
       Aciklama = 'Etkisi modern NVMe ve 16+ GB RAM sistemlerde kanıtlanmamış eski ayarlar: Windows çekirdeği RAM''de tutulur (DisablePagingExecutive = 1) ve mağaza uygulamalarının bulut bildirimleri kapatılır. FSO ve NetworkThrottlingIndex ayrı tekil kartlara ayrılmıştır.'
       Ogeler = @(
        (Rk 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'DisablePagingExecutive' 1 'DWord' 'Çekirdek bellek sayfalama kapalı (DisablePagingExecutive)'),
        (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\PushNotifications' 'NoCloudApplicationNotification' 1 'DWord' 'Mağaza bulut bildirimleri kapalı')
       ) },

    @{ Id = 'fso'; Varsayilan = $false; Ad = 'Tam ekran optimizasyonları kapalı (Global FSO)'
       Aciklama = 'DirectX 11 oyunlarda tam ekran optimizasyonlarını global olarak kapatır. Eski DX11 tam ekran oyunlarda gecikmeyi azaltabilir; ancak Windows 11''de çerçevesiz/DX12/AutoHDR oyunları etkiliyorsa geri al.'
       Ogeler = @(
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_FSEBehaviorMode' 2 'DWord' 'Global FSO kapalı (FSEBehaviorMode = 2)'),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_HonorUserFSEBehaviorMode' 0 'DWord' 'Kullanıcı FSO geçersiz kılma kapalı'),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_DXGIHonorFSEWindowsCompatible' 0 'DWord' 'DXGI FSO uyumluluk kapalı'),
        (Rk 'HKCU:\System\GameConfigStore' 'GameDVR_EFSEFeatureFlags' 0 'DWord' 'EFSE bayrakları kapalı')
       ) },

    @{ Id = 'mpodisable'; Varsayilan = $false; Ad = 'MPO devre dışı (çift monitör / Alt-Tab düzeltmesi)'
       Aciklama = 'Multi-Plane Overlay (OverlayTestMode = 5) katmanını kapatır. Çift monitörde (ör. 165 Hz + 60 Hz), Alt-Tab''da siyah ekran veya Discord/tarayıcı açıkken takılma yaşayanlar için resmi NVIDIA sorun giderme ayarıdır. Sorun yaşamıyorsan açmana gerek yoktur (pencereli Independent Flip''i etkiler). Yeniden başlatma ister.'
       Ogeler = @( (Rk 'HKLM:\SOFTWARE\Microsoft\Windows\Dwm' 'OverlayTestMode' 5 'DWord' 'MPO (Multi-Plane Overlay) kapalı (OverlayTestMode = 5)') ) },

    @{ Id = 'gpumsi'; Varsayilan = $false; Ad = 'Ekran kartı MSI modu'
       Aciklama = 'Ekran kartının paylaşımlı kesme hattı yerine mesaj tabanlı kesme (MSI) kullanmasını sağlar. Sadece ekran kartına uygulanır ve sadece sürücü MSI desteğini bildiriyorsa. RTX 20 ve sonrası NVIDIA ile modern AMD kartlarda zaten açıktır; asıl fark eski kartlarda olur. DİKKAT: Desteklemeyen bir kartta siyah ekran veya açılış sorunu yapabilir (Güvenli Mod''dan Geri Al ile düzelir). Ekran kartı sürücüsü temiz kurulunca (DDU) bu ayar sıfırlanır. Yeniden başlatma ister.'
       Ogeler = @( $OzelGpuMsi ) },

    @{ Id = 'audiomsi'; Varsayilan = $false; Ad = 'HD Audio denetleyicileri MSI modu'
       Aciklama = 'Anakart (Realtek/Intel) ve GPU HDMI/DP High Definition Audio denetleyicilerini eski paylaşımlı kesme hattından çıkarıp MSI moduna (MSISupported = 1) alır. Yoğun GPU yükünde ses/DPC gecikme sıçramasını azaltabilir; nadiren ses cızırtısı olursa Geri Al ile dönebilirsin. Yeniden başlatma ister.'
       Ogeler = @( $OzelAudioMsi ) },

    @{ Id = 'gameinput'; Varsayilan = $false; Ad = 'Çift Microsoft GameInput servisi kapalı'
       Aciklama = 'Windows 10/11''de rastgele oyun donması ve takılmalara (stutter) yol açabilen sonradan kurulu GameInputRedistService servisini kapatır. Yalnız klavye/fare ve Steam oyunları kullanıyorsan güvenlidir; Xbox kontrolcüsü veya Game Pass kullanıyorsan uygulama.'
       Ogeler = @( (Sk 'GameInputRedistService' 4) ) },

    @{ Id = 'gamebarwriter'; Varsayilan = $false; Ad = 'GameBarPresenceWriter kapalı'
       Aciklama = 'Game Bar ve Game DVR kapalı olsa bile oyun açılışında devreye giren GameBarPresenceWriter.exe WinRT aktivasyonunu kapatır (ActivationType = 0). Dosya silinmez; Geri Al ile anında 1''e döner.'
       Ogeler = @( $OzelGameBarPresence ) },

    @{ Id = 'nvmeguc'; Varsayilan = $false; Ad = 'NVMe uyku geçiş toleransı 0 ms (AC)'
       Aciklama = 'Microsoft StorNVMe sürücüsünde Primary ve Secondary Power State Transition Latency Tolerance değerlerini fişe takılıyken (AC) 0 ms yapar; NVMe SSD''nin kısa boşluklarda PS3/PS4 derin uyku durumlarına inip I/O takılması yaratmasını engeller (Dengeli güç planında etkilidir; Yüksek Performans planında genelde zaten 0 ms''dir).'
       Ogeler = @( $OzelNvmeGuc ) },

    @{ Id = 'usb3lpm'; Varsayilan = $false; Ad = 'USB 3 bağlantı güç yönetimi (LPM) kapalı (AC)'
       Aciklama = 'Fişe takılıyken (AC) USB 3.x bağlantı noktalarının düşük güç durumuna geçmesini (USB 3 Link Power Management) kapatır; yüksek tarama hızlı (1000 Hz+) fare ve USB ses aygıtlarında uyanma gecikmesini önler.'
       Ogeler = @( $OzelUsb3Lpm ) },

    @{ Id = 'defenderoyun'; Varsayilan = $false; Ad = 'Defender oyun klasörleri tarama dışı'
       Aciklama = 'Windows Defender''ı KAPATMADAN yalnızca bilgisayarda mevcut Steam, Epic, Riot ve XboxGames oyun klasörlerini gerçek zamanlı taramadan hariç tutar; oyun içi doku/harita yükleme (asset streaming) takılmalarını azaltır. Defender olmayan sistemlerde (ReviOS vb.) otomatik atlanır.'
       Ogeler = @( $OzelDefenderOyun ) },

    @{ Id = 'sysmain'; Varsayilan = $false; Ad = 'SysMain (Superfetch) kapalı'
       Aciklama = 'Eski mekanik harddiskler için program önyüklemesi yapan SysMain servisini kapatır. NVMe/SATA SSD kullanan sistemlerde gereksiz arka plan disk/RAM tarama sıçramalarını önler.'
       Ogeler = @( (Sk 'SysMain' 4) ) },

    @{ Id = 'wsearch'; Varsayilan = $false; Ad = 'Windows Arama indeksleme (WSearch) kapalı'
       Aciklama = 'Diski arka planda sürekli indeksleyen Windows Search (WSearch) servisini kapatır. Başlat menüsü program araması yine çalışır, ancak Dosya Gezgini içi klasör/içerik araması yavaşlar.'
       Ogeler = @( (Sk 'WSearch' 4) ) },

    @{ Id = 'hibernation'; Varsayilan = $false; Ad = 'Hazırda bekletme kapalı (powercfg /h off)'
       Aciklama = 'Hazırda bekletmeyi kapatır ve hiberfil.sys dosyasını siler (6-16 GB SSD alanı açar, Hızlı Başlangıç''ı kökten kapatır). Dizüstünde Hazırda Beklet kullanıyorsan uygulama.'
       Ogeler = @( $OzelHibernation ) },

    @{ Id = 'noreboot'; Varsayilan = $false; Ad = 'Oturum açıkken zorla yeniden başlatma engeli'
       Aciklama = 'Windows Update güncellemeleri indirse bile oturum açıkken / oyun ortasındayken bilgisayarı kendiliğinden zorla yeniden başlatmasını engeller (NoAutoRebootWithLoggedOnUsers = 1).'
       Ogeler = @( (Rk 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoRebootWithLoggedOnUsers' 1 'DWord' 'Oturum açıkken otomatik yeniden başlatma kapalı') ) },

    @{ Id = 'usbaygitguc'; Varsayilan = $false; Ad = 'USB aygıt düzeyi güç yönetimi kapalı'
       Aciklama = 'Enum\USB kayıtlarındaki tüm USB aygıtlarının (kablosuz fare alıcısı, klavye, USB kulaklık/DAC) EnhancedPowerManagementEnabled ve SelectiveSuspendEnabled değerlerini 0 yapar. Kısa boşluklarda port uyanma takılmalarını keser. Yeniden başlatma ister.'
       Ogeler = @( $OzelUsbAygitGuc ) },

    @{ Id = 'heteropolicy'; Varsayilan = $false; Ad = 'Hibrit Intel P-Core zamanlama politikası'
       Aciklama = '12-14. nesil hibrit (P+E çekirdekli) Intel işlemcilerde oyun ve ağır iş parçacıklarını performans çekirdeklerine (P-Core) yönlendirir (HeteroPolicy = 3, AC). Hibrit olmayan işlemcilerde otomatik atlanır.'
       Ogeler = @( $OzelHeteroPolicy ) },

    @{ Id = 'perfboost'; Varsayilan = $false; Ad = 'İşlemci Turbo Boost modu Agresif (AC)'
       Aciklama = 'Aktif güç planında CPU Turbo Boost tepkisini fişe takılıyken Agresif (PERFBOOSTMODE = 2) yapar; Dengeli/OEM planlardaki frekans yükselme gecikmesini kaldırır.'
       Ogeler = @( $OzelPerfBoost ) },

    @{ Id = 'nvmemsi'; Varsayilan = $false; Ad = 'NVMe depolama denetleyicisi MSI modu'
       Aciklama = 'PCIe NVMe depolama denetleyicisinde sürücü destekliyorsa MSI modunu (MSISupported = 1) etkinleştirir; paylaşımlı kesme hattı darboğazını kaldırır. Yeniden başlatma ister.'
       Ogeler = @( $OzelNvmeMsi ) },

    @{ Id = 'usbmsi'; Varsayilan = $false; Ad = 'USB 3.1 xHCI denetleyicisi MSI modu'
       Aciklama = 'USB 3.1 xHCI ana denetleyicisinde sürücü destekliyorsa MSI modunu (MSISupported = 1) etkinleştirir; yüksek tarama hızlı (1000 Hz+) fare kesmelerinde DPC gecikmesini azaltır. Yeniden başlatma ister.'
       Ogeler = @( $OzelUsbMsi ) },

    @{ Id = 'ahcilpm'; Varsayilan = $false; Ad = 'AHCI SATA bağlantı güç yönetimi kapalı (AC)'
       Aciklama = 'SATA SSD/HDD bulunan bilgisayarlarda AHCI Link Power Management (HIPM/DIPM) ayarını fişe takılıyken Active (0) yapar; SATA diskten yükleme sırasındaki uyanma takılmalarını önler.'
       Ogeler = @( $OzelAhciLpm ) },

    @{ Id = 'irqgpu'; Varsayilan = $false; Ad = 'Ekran kartı IRQ Pinning (özel P-Core)'
       Aciklama = 'Ekran kartı donanım kesmelerini Core 0''dan ayırıp ayrı bir fiziksel P-Core çekirdeğine Yüksek (High) öncelikle sabitler. Hibrit Intel 12-14. nesilde E-Core''a düşmez; 8 P-Core izleğinden az işlemcide atlanır. Yeniden başlatma ister, DDU sonrası sıfırlanabilir.'
       Ogeler = @( $OzelIrqGpu ) },

    @{ Id = 'irqusb'; Varsayilan = $false; Ad = 'USB 3.1 xHCI IRQ Pinning (fare/klavye)'
       Aciklama = 'USB 3.1 xHCI denetleyicisinin (fare/klavye) donanım kesmelerini ekran kartı ve Core 0''dan ayrı bir P-Core çekirdeğine Yüksek (High) öncelikle sabitler. Giriş gecikmesi tutarlılığını artırmayı hedefler; yeniden başlatma ister.'
       Ogeler = @( $OzelIrqUsb ) },

    @{ Id = 'irqag'; Varsayilan = $false; Ad = 'Ethernet kartı IRQ Pinning (özel P-Core)'
       Aciklama = 'Aktif PCIe Ethernet kartının donanım kesmelerini GPU ve USB''den ayrı bir P-Core çekirdeğine Normal öncelikle sabitler. Ağ yükünün fare/GPU kesmeleriyle çakışmasını azaltır; yeniden başlatma ister.'
       Ogeler = @( $OzelIrqAg ) },

    @{ Id = 'cs2cfg'; Varsayilan = $false; Ad = 'cs2.exe CFG kapalı (Control Flow Guard)'
       Aciklama = 'Yalnızca cs2.exe için Windows Control Flow Guard (CFG) güvenlik denetimini kapatır; sistem genelindeki korumaya dokunulmaz. CPU ağırlıklı sahnelerde %1 low FPS düşüşlerini azaltabilir.'
       Ogeler = @( $OzelCs2Cfg ) },

    @{ Id = 'speedshiftepp'; Varsayilan = $false; Ad = 'Intel Speed Shift tepki önceliği (PERFEPP = 0)'
       Aciklama = 'İşlemci donanım frekans ölçekleme (HWP / Speed Shift) tepki önceliğini fişe takılıyken 0 (maksimum tepki) yapar; çekirdekler yük geldiğinde gecikmesiz turbo frekansa çıkar. Sınırlı soğutmada işlemci sıcaklıklarını kontrol et.'
       Ogeler = @( $OzelSpeedShiftEpp ) },

    @{ Id = 'coreparking'; Varsayilan = $false; Ad = 'CPU çekirdek park etme kapalı (Core Parking)'
       Aciklama = 'Aktif güç planında işlemci çekirdeklerinin boştayken park edilmesini kapatır (CPMINCORES = 100). Anlık uyanma gecikmelerini önler; çift CCD AMD Ryzen 9 X3D işlemcilerde (7900X3D/7950X3D/9900X3D/9950X3D) oyun çekirdek yönlendirmesini bozmamak için otomatik atlanır.'
       Ogeler = @( $OzelCoreParking ) },

    @{ Id = 'powerthrottling'; Varsayilan = $false; Ad = 'Windows güç kısması kapalı (Power Throttling)'
       Aciklama = 'Masaüstü bilgisayarlarda Windows''un arka plan veya hibrit çekirdek güç kısmasını (PowerThrottlingOff = 1) kapatır. Dizüstü bilgisayarlarda pil koruması için otomatik atlanır; yeniden başlatma ister.'
       Ogeler = @( $OzelPowerThrottling ) },

    @{ Id = 'win11timer'; Varsayilan = $false; Ad = 'Win11 genel zamanlayıcı hassasiyeti'
       Aciklama = 'Windows 11''de GlobalTimerResolutionRequests = 1 yapar; 0.5 ms / 1 ms yüksek zamanlayıcı çözünürlüğünün sistem genelinde tutarlı uygulanmasını sağlar. Windows 10''da otomatik atlanır; yeniden başlatma ister.'
       Ogeler = @( $OzelWin11Timer ) },

    @{ Id = 'win11flip'; Varsayilan = $false; Ad = 'Win11 Flip Model & VRR optimizasyonu'
       Aciklama = 'Windows 11''de pencereli ve çerçevesiz DX10/DX11 oyunlar için Flip Model yükseltmesini ve VRR optimizasyonunu (SwapEffectUpgradeEnable=1; VRROptimizeEnable=1) mevcut DirectX ayarlarını koruyarak açar. Windows 10''da otomatik atlanır.'
       Ogeler = @( $OzelWin11FlipVrr ) }
)

# Arayuz icin kategoriler ve rozetler (siralari sabit)
$Kategoriler = @(
    @{ Ad = 'Gizlilik';           Idler = @('gizlilik', 'ekgizlilik', 'derintelemetri', 'tarayici', 'uygulamatelemetri', 'donanimtelemetri', 'servis', 'gorev', 'tanilama', 'uwparkaplan') }
    @{ Ad = 'Oyun ve gecikme';    Idler = @('oyun', 'hagskapali', 'guc', 'usbaygitguc', 'nvmeguc', 'usb3lpm', 'ahcilpm', 'tcp', 'gpumsi', 'audiomsi', 'nvmemsi', 'usbmsi', 'irqgpu', 'irqusb', 'irqag', 'gameinput', 'gamebarwriter', 'defenderoyun', 'fso', 'mpodisable', 'cs2cfg', 'speedshiftepp', 'perfboost', 'heteropolicy', 'coreparking', 'powerthrottling', 'win11timer', 'win11flip') }
    @{ Ad = 'Ağ';                 Idler = @('ag', 'agkarti', 'agrss', 'agrsc', 'afdudp', 'nagle', 'cs2qos', 'netthrottling', 'dns') }
    @{ Ad = 'Sistem';             Idler = @('guvenlik', 'surucu', 'trim', 'ntfs', 'kullanim', 'sistemtepki', 'acilis', 'sysmain', 'wsearch', 'hibernation', 'noreboot') }
    @{ Ad = 'İleri ve tercihler'; Idler = @('gorunum', 'ileri') }
)

function Al-Rozet([string]$Id) {
    switch ($Id) {
        'gpumsi'          { return 'riskli' }
        'irqgpu'          { return 'riskli' }
        'irqusb'          { return 'riskli' }
        'irqag'           { return 'riskli' }
        'ileri'           { return 'ölçülmemiş' }
        'fso'             { return 'ölçülmemiş' }
        'netthrottling'   { return 'ölçülmemiş' }
        'afdudp'          { return 'ölçülmemiş' }
        'nagle'           { return 'ölçülmemiş' }
        'cs2qos'          { return 'ölçülmemiş' }
        'hagskapali'      { return 'tercih' }
        'audiomsi'        { return 'tercih' }
        'nvmemsi'         { return 'tercih' }
        'usbmsi'          { return 'tercih' }
        'usbaygitguc'     { return 'tercih' }
        'heteropolicy'    { return 'tercih' }
        'perfboost'       { return 'tercih' }
        'ahcilpm'         { return 'tercih' }
        'uwparkaplan'     { return 'tercih' }
        'noreboot'        { return 'tercih' }
        'gameinput'       { return 'tercih' }
        'gamebarwriter'   { return 'tercih' }
        'nvmeguc'         { return 'tercih' }
        'usb3lpm'         { return 'tercih' }
        'defenderoyun'    { return 'tercih' }
        'mpodisable'      { return 'tercih' }
        'sysmain'         { return 'tercih' }
        'wsearch'         { return 'tercih' }
        'hibernation'     { return 'tercih' }
        'gorunum'         { return 'tercih' }
        'sistemtepki'     { return 'tercih' }
        'tanilama'        { return 'tercih' }
        'agkarti'         { return 'tercih' }
        'agrss'           { return 'tercih' }
        'agrsc'           { return 'tercih' }
        'cs2cfg'          { return 'tercih' }
        'speedshiftepp'   { return 'tercih' }
        'coreparking'     { return 'tercih' }
        'powerthrottling' { return 'tercih' }
        'win11timer'      { return 'tercih' }
        'win11flip'       { return 'tercih' }
        'dns'             { return 'tercih' }
        default           { return '' }
    }
}
