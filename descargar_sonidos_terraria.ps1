$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$destino = Join-Path $PSScriptRoot "assets\MP3\terraria"
New-Item -ItemType Directory -Force -Path $destino | Out-Null
$sonidos = @(
	"Item_11", "Item_41", "Item_40", "Item_36", "Item_38", "Item_5", "Item_34", "Item_14", "Item_61", "Item_62",
	"Item_4", "Item_29", "Item_8", "Item_20",
	"NPC_Hit_1", "NPC_Hit_4", "NPC_Killed_1", "NPC_Killed_2",
	"Player_Hit_0", "Player_Hit_1", "Player_Hit_2", "Player_Killed",
	"Dig_0", "Dig_1", "Splash_1", "Roar_0", "Roar_2",
	"Coin_0", "Coin_1", "Coin_2", "Coin_3", "Coin_4", "Coins", "Grab",
	"Menu_Tick", "Menu_Open", "Menu_Close", "Unlock", "Research_0", "Achievement_complete",
	"Tink_0", "Tink_1", "Tink_2", "Double_Jump"
)
$fuentes = @("https://terraria.fandom.com/api.php", "https://terraria.wiki.gg/api.php")
$cabeceras = @{ "User-Agent" = "NecroxSoundDownloader/1.0 (proyecto personal de Godot)" }
$bien = 0
$fallas = @()
function Buscar-Url($api, $archivo) {
	$consulta = $api + "?action=query&titles=File:" + [uri]::EscapeDataString($archivo) + "&prop=imageinfo&iiprop=url&format=json"
	$respuesta = Invoke-RestMethod -Uri $consulta -Headers $cabeceras -UseBasicParsing
	foreach ($pagina in $respuesta.query.pages.PSObject.Properties) {
		if ($pagina.Value.imageinfo) { return $pagina.Value.imageinfo[0].url }
	}
	return $null
}
foreach ($sonido in $sonidos) {
	$archivo = $sonido + ".wav"
	$salida = Join-Path $destino $archivo
	$listo = $false
	$ultimo = ""
	foreach ($api in $fuentes) {
		try {
			$url = Buscar-Url $api $archivo
			if (-not $url) { $ultimo = "no existe en " + $api; continue }
			Invoke-WebRequest -Uri $url -Headers $cabeceras -OutFile $salida -UseBasicParsing
			$listo = $true
			break
		}
		catch {
			$ultimo = $_.Exception.Message
		}
	}
	if ($listo) {
		Write-Host "OK     $archivo" -ForegroundColor Green
		$bien++
	}
	else {
		Write-Host "FALLO  $archivo  ($ultimo)" -ForegroundColor Red
		$fallas += $sonido
	}
	Start-Sleep -Milliseconds 400
}
Write-Host ""
Write-Host "Descargados $bien de $($sonidos.Count) en $destino" -ForegroundColor Cyan
if ($fallas.Count -gt 0) { Write-Host ("Fallaron: " + ($fallas -join ", ")) -ForegroundColor Yellow }
Read-Host "Enter para cerrar"
