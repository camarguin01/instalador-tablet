@echo off
title Modo Download - tablet Samsung
set "PELANDA_BAT=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:PELANDA_BAT); iex $t.Substring($t.LastIndexOf('#INICIO'))"
echo.
pause
exit /b
#INICIO
# Pede ao tablet Samsung ligado no USB que reinicie em modo Download. Nao grava nem apaga nada.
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
