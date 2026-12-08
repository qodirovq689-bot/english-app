param(
    [Parameter(Mandatory = $true)]
    [string]$RepoUrl,
    [string]$GitName = "English App Builder",
    [string]$GitEmail = "builder@local"
)

Set-Location "D:\Phone Link"
if (-not (Test-Path ".git")) {
    git init
}
git branch -M main

if (-not (git config user.name)) {
    git config user.name $GitName
}
if (-not (git config user.email)) {
    git config user.email $GitEmail
}

git add .
git commit -m "A1-C1 English Learning App (Flutter + Android + iOS)"

$existingRemote = git remote 2>$null
if ($existingRemote -contains "origin") {
    git remote set-url origin $RepoUrl
} else {
    git remote add origin $RepoUrl
}

git push -u origin main
Write-Host ""
Write-Host "Yuborildi! Endi GitHub repozitoriyangizdagi Actions bo'limini oching — 'Build iOS (iPhone IPA)' avtomatik ishga tushgan bo'ladi."
