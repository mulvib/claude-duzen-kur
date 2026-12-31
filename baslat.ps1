# claude-duzen: the start of the setup. Two ways in: the one line pasted into PowerShell, which
# takes the package from GitHub, or KUR.cmd in the unpacked zip, which needs no GitHub account.
#
# This file is public and holds nothing private. It brings the programs, takes the package and
# hands over to kurucu/kurulum.py, which does all the rest. A second run skips what is already
# there. Everything is inside one function, so a half-downloaded file
# runs nothing. No `exit`: it would close the user's window.

function Install-ClaudeDuzen {
    $Depo = 'mulvib/claude-duzen'
    $ClaudeKurucu = 'https://claude.ai/install.ps1'
    $Araclar = Join-Path $HOME 'MyTools'
    $Paket = Join-Path $Araclar 'claude-duzen'
    $Claude = Join-Path $HOME '.local\bin\claude.exe'
    # KUR.cmd names its folder here
    $Zip = $env:CLAUDE_DUZEN_KLASOR
    if ($Zip) { $Zip = [IO.Path]::GetFullPath($Zip).TrimEnd('\') }

    function Update-Yol {
        # A program installed a moment ago is not on this window's PATH yet. Same order as in a
        # new window, so the Python found here is the one the hooks will get
        $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' +
            [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + $env:Path
    }

    function Test-Python {
        # By running it: Windows ships a "python" that only opens the Store
        try { & python -c 'import sys; sys.exit(sys.version_info < (3, 11))' 2>$null } catch { return $false }
        return $LASTEXITCODE -eq 0
    }

    function Install-Program($Ad, $Kimlik, $Ek) {
        Write-Host "  $Ad kuruluyor..."
        & winget install --id $Kimlik --exact --source winget --silent --accept-source-agreements --accept-package-agreements @Ek | Out-Host
        Update-Yol
    }

    function Set-Paket($Yeni) {
        # The old folder steps aside first and comes back when the new one cannot take its place.
        # Not Move-Item: with a file open in the folder it moves the others and leaves it in two halves
        $Eski = "$Paket.eski"
        try {
            if (Test-Path $Paket) {
                if (Test-Path $Eski) { Remove-Item -Recurse -Force $Eski -ErrorAction Stop }
                [IO.Directory]::Move($Paket, $Eski)
            }
            [IO.Directory]::Move($Yeni, $Paket)
        }
        catch {
            if ((Test-Path $Eski) -and -not (Test-Path $Paket)) { [IO.Directory]::Move($Eski, $Paket) }
            Write-Host "HATA: $Paket klasörü yenilenemedi: $_ Bütün Claude pencerelerini kapatıp yeniden dene."
            return $false
        }
        if (Test-Path $Eski) { Remove-Item -Recurse -Force $Eski -ErrorAction SilentlyContinue }
        return $true
    }

    Write-Host ''
    Write-Host 'claude-duzen kuruluyor. Şirket bilgisayarında güvenlik yazılımı kurulumu durdurabilir ya da IT ekibine haber verebilir.'
    Write-Host ''

    Write-Host '1/4 Programlar'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host 'HATA: winget yok. Microsoft Store''dan "Uygulama Yükleyicisi"ni kur, sonra kurulumu yeniden başlat.'
        return
    }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Install-Program 'Git' 'Git.Git' @('--scope', 'user') }
    # The zip needs no administrator; the other installer of GitHub CLI does
    if (-not $Zip -and -not (Get-Command gh -ErrorAction SilentlyContinue)) { Install-Program 'GitHub CLI' 'GitHub.cli' @('--installer-type', 'zip') }
    if (-not (Test-Python)) { Install-Program 'Python' 'Python.Python.3.13' @('--scope', 'user', '--custom', 'PrependPath=1') }
    $gereken = if ($Zip) { @('git') } else { @('git', 'gh') }
    $eksik = @($gereken | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) })
    if (-not (Test-Python)) { $eksik += 'python (bilgisayarda eski bir Python varsa önce onu kaldır)' }
    if ($eksik) {
        Write-Host "HATA: kurulamadı: $($eksik -join ', '). Bilgisayarı yeniden başlatıp kurulumu bir daha çalıştır."
        return
    }

    Write-Host '2/4 GitHub girişi'
    if ($Zip) { Write-Host '  Zip ile kurulumda gerekmez.' }
    else {
        & gh auth status --hostname github.com 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Host '  Tarayıcı açılacak. Ekrandaki kodu oraya yaz ve GitHub hesabınla giriş yap.'
            & gh auth login --hostname github.com --git-protocol https --web
            if ($LASTEXITCODE -ne 0) { Write-Host 'HATA: GitHub girişi yapılmadı.'; return }
        }
        & gh auth setup-git --hostname github.com
    }

    Write-Host '3/4 Paket'
    if ($Zip -eq $Paket) { Write-Host '  Paket zaten yerinde.' }
    elseif (Test-Path (Join-Path $Paket '.git')) {
        if ($Zip) { Write-Host '  Bu bilgisayarda paket GitHub ile kurulmuş: yeni sürüm zip yerine oradan alınıyor.' }
        & git -C $Paket pull --ff-only --quiet
        if ($LASTEXITCODE -ne 0) { Write-Host '  Yeni sürüm alınamadı, eldeki sürümle devam ediliyor.' }
    }
    elseif ((Test-Path $Paket) -and -not (Test-Path (Join-Path $Paket 'kurucu\kurulum.py'))) {
        Write-Host "HATA: $Paket klasörü var ama paket değil. Adını değiştirip kurulumu yeniden çalıştır."
        return
    }
    else {
        New-Item -ItemType Directory -Force $Araclar | Out-Null
        # Under another name until it is complete: a download cut off half way is not the package
        $Yeni = "$Paket.yeni"
        if (Test-Path $Yeni) {
            try { Remove-Item -Recurse -Force $Yeni -ErrorAction Stop }
            catch { Write-Host "HATA: Yarım kalmış $Yeni klasörü silinemedi: $_ Bilgisayarı yeniden başlatıp kurulumu bir daha çalıştır."; return }
        }
        if ($Zip) {
            try {
                New-Item -ItemType Directory $Yeni -ErrorAction Stop | Out-Null
                Get-ChildItem -LiteralPath $Zip -Force -ErrorAction Stop | Copy-Item -Destination $Yeni -Recurse -Force -ErrorAction Stop
            }
            catch { Write-Host "HATA: Paket kopyalanamadı: $_"; return }
        }
        else {
            $davetler = (& gh api user/repository_invitations | Out-String | ConvertFrom-Json)
            foreach ($d in @($davetler | Where-Object { $_.repository.full_name -eq $Depo })) {
                & gh api --method PATCH "user/repository_invitations/$($d.id)" | Out-Null
            }
            & gh repo clone $Depo $Yeni -- --quiet
            if ($LASTEXITCODE -ne 0) {
                Write-Host 'HATA: Paket alınamadı. Paketi veren kişiye GitHub kullanıcı adını yaz, seni davet etsin.'
                return
            }
        }
        if (-not (Set-Paket $Yeni)) { return }
    }

    Write-Host '4/4 Claude Code ve ayarlar'
    if (-not (Test-Path $Claude)) {
        try { Invoke-RestMethod $ClaudeKurucu -ErrorAction Stop | Invoke-Expression }
        catch { Write-Host "HATA: Claude Code kurulamadı: $_"; return }
    }
    & python (Join-Path $Paket 'kurucu\kurulum.py')
    # Not deleted from here: a setup that removes its own files looks like malware to security software
    if ($LASTEXITCODE -eq 0 -and $Zip -and $Zip -ne $Paket) {
        Write-Host "Kurulum bitti. Zip dosyasını ve çıkardığın klasörü artık silebilirsin: $Zip"
    }
}

Install-ClaudeDuzen
