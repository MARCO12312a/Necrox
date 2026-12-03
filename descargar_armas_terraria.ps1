$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$destino = Join-Path $PSScriptRoot "assets\png\armas"
New-Item -ItemType Directory -Force -Path $destino | Out-Null
$armas = @(
	"Flintlock Pistol", "Musket", "Revolver", "Handgun", "The Undertaker", "Red Ryder",
	"Boomstick", "Quad-Barrel Shotgun", "Shotgun", "Tactical Shotgun", "Uzi",
	"Clockwork Assault Rifle", "Sniper Rifle", "Minishark", "Chain Gun",
	"Grenade Launcher", "Rocket Launcher", "Flamethrower", "Harpoon", "Blowpipe",
	"Dart Pistol", "Dart Rifle"
)
$fuentes = @("https://terraria.fandom.com/api.php", "https://terraria.wiki.gg/api.php")
$cabeceras = @{ "User-Agent" = "NecroxSpriteDownloader/1.0 (proyecto personal de Godot)" }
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
foreach ($arma in $armas) {
	$archivo = ($arma -replace " ", "_") + ".png"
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
		$fallas += $arma
	}
	Start-Sleep -Milliseconds 500
}
Write-Host ""
Write-Host "Descargadas $bien de $($armas.Count) en $destino" -ForegroundColor Cyan
if ($fallas.Count -gt 0) { Write-Host ("Fallaron: " + ($fallas -join ", ")) -ForegroundColor Yellow }
Read-Host "Enter para cerrar"
