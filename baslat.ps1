# claude-duzen: the start of the setup, run by the one line pasted into PowerShell.
#
# This file is public and holds nothing private. It brings the programs, signs in to GitHub,
# takes the private package and hands over to kurucu/kurulum.py, which does all the rest. A second
# run skips what is already there. Everything is inside one function, so a half-downloaded file
# runs nothing. No `exit`: it would close the user's window.

function Install-ClaudeDuzen {
    $Depo = 'mulvib/claude-duzen'
    $ClaudeKurucu = 'https://claude.ai/install.ps1'
    $Araclar = Join-Path $HOME 'MyTools'
    $Paket = Join-Path $Araclar 'claude-duzen'
    $Claude = Join-Path $HOME '.local\bin\claude.exe'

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

    Write-Host ''
    Write-Host 'claude-duzen kuruluyor. Şirket bilgisayarında güvenlik yazılımı kurulumu durdurabilir ya da IT ekibine haber verebilir.'
    Write-Host ''

    Write-Host '1/4 Programlar'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host 'HATA: winget yok. Microsoft Store''dan "Uygulama Yükleyicisi"ni kur, sonra bu satırı yeniden çalıştır.'
        return
    }
    if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Install-Program 'Git' 'Git.Git' @('--scope', 'user') }
    # The zip needs no administrator; the other installer of GitHub CLI does
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) { Install-Program 'GitHub CLI' 'GitHub.cli' @('--installer-type', 'zip') }
    if (-not (Test-Python)) { Install-Program 'Python' 'Python.Python.3.13' @('--scope', 'user', '--custom', 'PrependPath=1') }
    $eksik = @('git', 'gh' | Where-Object { -not (Get-Command $_ -ErrorAction SilentlyContinue) })
    if (-not (Test-Python)) { $eksik += 'python (bilgisayarda eski bir Python varsa önce onu kaldır)' }
    if ($eksik) {
        Write-Host "HATA: kurulamadı: $($eksik -join ', '). Bilgisayarı yeniden başlatıp bu satırı bir daha çalıştır."
        return
    }

    Write-Host '2/4 GitHub girişi'
    & gh auth status --hostname github.com 2>$null | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host '  Tarayıcı açılacak. Ekrandaki kodu oraya yaz ve GitHub hesabınla giriş yap.'
        & gh auth login --hostname github.com --git-protocol https --web
        if ($LASTEXITCODE -ne 0) { Write-Host 'HATA: GitHub girişi yapılmadı.'; return }
    }
    & gh auth setup-git --hostname github.com

    Write-Host '3/4 Paket'
    if (Test-Path (Join-Path $Paket '.git')) {
        & git -C $Paket pull --ff-only --quiet
        if ($LASTEXITCODE -ne 0) { Write-Host '  Yeni sürüm alınamadı, eldeki sürümle devam ediliyor.' }
    }
    elseif (Test-Path $Paket) {
        Write-Host "HATA: $Paket klasörü var ama paket değil. Adını değiştirip bu satırı yeniden çalıştır."
        return
    }
    else {
        $davetler = (& gh api user/repository_invitations | Out-String | ConvertFrom-Json)
        foreach ($d in @($davetler | Where-Object { $_.repository.full_name -eq $Depo })) {
            & gh api --method PATCH "user/repository_invitations/$($d.id)" | Out-Null
        }
        New-Item -ItemType Directory -Force $Araclar | Out-Null
        # Under another name until it is complete: a download cut off half way is not the package
        $Yeni = "$Paket.yeni"
        if (Test-Path $Yeni) {
            try { Remove-Item -Recurse -Force $Yeni -ErrorAction Stop }
            catch { Write-Host "HATA: Yarım kalmış $Yeni klasörü silinemedi: $_ Bilgisayarı yeniden başlatıp bu satırı bir daha çalıştır."; return }
        }
        & gh repo clone $Depo $Yeni -- --quiet
        if ($LASTEXITCODE -ne 0) {
            Write-Host 'HATA: Paket alınamadı. Paketi veren kişiye GitHub kullanıcı adını yaz, seni davet etsin.'
            return
        }
        try { Move-Item $Yeni $Paket -ErrorAction Stop }
        catch { Write-Host "HATA: $Yeni klasörünün adı değiştirilemedi: $_ Bu satırı yeniden çalıştır."; return }
    }

    Write-Host '4/4 Claude Code ve ayarlar'
    if (-not (Test-Path $Claude)) {
        try { Invoke-RestMethod $ClaudeKurucu -ErrorAction Stop | Invoke-Expression }
        catch { Write-Host "HATA: Claude Code kurulamadı: $_"; return }
    }
    & python (Join-Path $Paket 'kurucu\kurulum.py')
}

Install-ClaudeDuzen
