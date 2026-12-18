@echo off
title Modo Download - tablet Samsung
set "PELANDA_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:PELANDA_BAT); iex $t.Substring($t.LastIndexOf('#INICIO'))"
echo.
pause
exit /b
#INICIO
# Pede ao tablet Samsung ligado no USB que reinicie em modo Download. Nao grava nem apaga nada.
# 1o jeito: depuracao USB (adb oficial do Google). 2o jeito: porta de modem da Samsung.
$ProgressPreference = 'SilentlyContinue'
$dir = Join-Path $env:TEMP 'pelanda-adb'
$adb = Join-Path $dir 'platform-tools\adb.exe'
if (-not (Test-Path $adb)) {
  'Baixando o adb do Google...'
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    New-Item -ItemType Directory -Force $dir | Out-Null
    Invoke-WebRequest -UseBasicParsing 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip' -OutFile "$dir\pt.zip"
    Expand-Archive "$dir\pt.zip" $dir -Force
  } catch { 'Aviso: nao consegui baixar o adb. ' + $_.Exception.Message }
}
if (Test-Path $adb) {
  $null = & $adb start-server
  for ($i = 0; $i -lt 10; $i++) {
    $lista = (& $adb devices) -join "`n"
    if ($lista -match '\tdevice') { break }
    if ($i -eq 0 -and $lista -match 'unauthorized') { 'No tablet, marque Sempre permitir e toque em OK.' }
    Start-Sleep 2
  }
  $ids = @([regex]::Matches($lista, '(?m)^(\S+)\tdevice') | ForEach-Object { $_.Groups[1].Value })
  if ($ids.Count -gt 1) { 'HA MAIS DE UM APARELHO NO USB. Deixe so o tablet e tente de novo.'; & $adb kill-server; return }
  if ($ids.Count -eq 1) {
    $modelo = ((& $adb -s $ids[0] shell getprop ro.product.model) -join '').Trim()
    "Tablet encontrado: $modelo"
    if ($modelo -ne 'SM-T560') { 'ESTE APARELHO NAO E O SM-T560. Nada foi feito.'; & $adb kill-server; return }
    & $adb -s $ids[0] reboot download
    & $adb kill-server
    'COMANDO ENVIADO. Olhe o tablet: deve aparecer Downloading...'
    return
  }
  & $adb kill-server
  'Sem depuracao USB. Tentando pela porta de modem...'
}
$usb = @(Get-CimInstance Win32_PnPEntity | Where-Object { $_.DeviceID -match 'VID_04E8' })
$portas = @(Get-CimInstance Win32_POTSModem | Where-Object { $_.DeviceID -match 'VID_04E8' -or $_.Name -match 'SAMSUNG' } | ForEach-Object { $_.AttachedTo })
$portas += $usb | ForEach-Object { if ($_.Name -match '\((COM\d+)\)') { $Matches[1] } }
$portas = @($portas | Where-Object { $_ } | Select-Object -Unique)
if ($usb.Count -eq 0) {
  'TABLET NAO ENCONTRADO NO USB. Confira o cabo e se o tablet esta ligado.'
} elseif ($portas.Count -eq 0) {
  'O tablet esta no USB, mas sem a porta de modem. Instale o driver da Samsung, religue o cabo e tente de novo.'
} else {
  $foi = $false
  foreach ($c in $portas) {
    "Enviando o comando pela porta $c ..."
    $p = New-Object IO.Ports.SerialPort $c, 115200
    $p.WriteTimeout = 5000
    try {
      $p.DtrEnable = $true; $p.RtsEnable = $true; $p.Open()
      $p.Write("AT+SUDDLMOD=0,0`r"); $foi = $true; Start-Sleep 2
      'Resposta: ' + $p.ReadExisting().Trim()
    } catch { 'Aviso: ' + $_.Exception.Message } finally { $p.Dispose() }
  }
  if ($foi) { 'COMANDO ENVIADO. Olhe o tablet: deve aparecer Downloading...' } else { 'NAO FOI POSSIVEL ENVIAR. Mande uma foto desta tela.' }
}
''
'Aparelhos Samsung vistos pelo PC:'
$usb | ForEach-Object { ' - ' + $_.Name + ' [' + $_.Status + ']' }
