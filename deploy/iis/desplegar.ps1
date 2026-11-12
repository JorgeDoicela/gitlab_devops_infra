# Despliegue idempotente y seguro en IIS por SSH (Agnostico).
# Incluye copia atomica, proteccion app_offline.htm, sondeo de salud y rollback automatico.

param(
    [Parameter(Mandatory = $true)][string]$Proyecto,
    [Parameter(Mandatory = $true)][string]$ApiDll,
    [string]$Zip,
    [string]$Rollback,
    [string]$Raiz = 'C:\inetpub\wwwroot',
    [string]$UrlBase = 'http://localhost',
    [string]$Entorno = 'dev',
    [int]$Conservar = 5,
    [switch]$SinPurgar
)
$ErrorActionPreference = 'Stop'

if ($Proyecto -notmatch '^[A-Za-z0-9]+$') { throw 'Proyecto: solo caracteres alfanumericos.' }
if ($Entorno -and $Entorno -notmatch '^[A-Za-z0-9]+$') { throw 'Entorno: solo caracteres alfanumericos.' }

$Api       = Join-Path $Raiz "api$Proyecto"
$App       = Join-Path $Raiz "app$Proyecto"
$Sufijo    = if ($Entorno) { "-$Entorno" } else { '' }
$Trabajo   = "C:\despliegue\$Proyecto$Sufijo"
$Respaldo  = "C:\respaldos-despliegue\$Proyecto$Sufijo"
$UrlApp    = "$UrlBase/app$Proyecto/"
$UrlSalud  = "$UrlBase/api$Proyecto/health/live"

# Archivos protegidos que NUNCA se sobrescriben en el servidor
$NoTocarArchivos = @('appsettings*.json', 'web.config', 'app_offline.htm')
$NoTocarCarpetas = @('Uploads', 'logs', 'archivos')

New-Item -ItemType Directory -Force -Path $Trabajo, $Respaldo | Out-Null

function Copiar {
    param([string]$Origen, [string]$Destino, [bool]$Espejo)
    $modo = if ($Espejo) { '/MIR' } else { '/E' }
    for ($i = 1; $i -le 3; $i++) {
        $salida = robocopy $Origen $Destino $modo /XF @NoTocarArchivos /XD @NoTocarCarpetas /R:3 /W:5 /NJH /NJS /NP /NDL
        if ($LASTEXITCODE -lt 8) { return }
        Write-Output "robocopy retorno codigo $LASTEXITCODE (reintento $i de 3) en ${Destino}."
        Start-Sleep -Seconds 5
    }
    throw "Fallo definitivo de robocopy: $Origen -> $Destino"
}

function Estado-Http {
    param([string]$Url)
    try {
        return [int](Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 30).StatusCode
    } catch [System.Net.WebException] {
        if ($_.Exception.Response) { return [int]$_.Exception.Response.StatusCode }
        return 0
    }
}

function Comprobar-Salud {
    $app = 0; $api = 0
    for ($i = 1; $i -le 6; $i++) {
        Start-Sleep -Seconds 5
        $app = Estado-Http $UrlApp
        $api = Estado-Http $UrlSalud
        Write-Output "Verificacion de Salud (intento $i): app=$app api=$api"
        if ($app -eq 200 -and $api -eq 200) {
            Write-Output "OK: Servicio operativo (Liveness probe 200 OK)."
            return
        }
    }
    throw "Salud incorrecta tras despliegue: app=$app api=$api"
}

function Esperar-Api-Liberada {
    $dll = Join-Path $Api $ApiDll
    if (-not (Test-Path $dll)) { return }
    for ($i = 1; $i -le 30; $i++) {
        try {
            $f = [System.IO.File]::Open($dll, 'Open', 'ReadWrite', 'None')
            $f.Close()
            return
        } catch { Start-Sleep -Seconds 2 }
    }
    Write-Output "Aviso: la DLL sigue retenida tras 60 s; procediendo con reemplazo."
}

function Primer-Web-Config {
    param([string]$Origen, [string]$Destino)
    $o = Join-Path $Origen 'web.config'
    $d = Join-Path $Destino 'web.config'
    if ((Test-Path $o) -and -not (Test-Path $d)) {
        $contenido = Get-Content -Path $o -Raw -ErrorAction SilentlyContinue
        $rewriteDll = Join-Path $env:windir 'System32\inetsrv\rewrite.dll'
        if ($contenido -match '<rewrite\b' -and -not (Test-Path $rewriteDll)) {
            Write-Output "Aviso: Se omite instalacion inicial de web.config en $Destino porque requiere el modulo IIS URL Rewrite ($rewriteDll no encontrado)."
            return
        }
        Copy-Item $o $d
        Write-Output "web.config instalado inicialmente en $Destino"
    }
}

function Restaurar {
    param([string]$Carpeta)
    Copiar (Join-Path $Carpeta 'api') $Api $false
    Copiar (Join-Path $Carpeta 'app') $App $true
}

function Con-Api-Fuera-De-Linea {
    param([scriptblock]$Accion)
    $marca = Join-Path $Api 'app_offline.htm'
    Set-Content -Path $marca -Value '<html><body>Servicio en mantenimiento temporal. Reintente en breve.</body></html>' -Encoding ascii
    try {
        Esperar-Api-Liberada
        & $Accion
    } finally {
        Remove-Item $marca -Force -ErrorAction SilentlyContinue
    }
}

if (-not (Test-Path $Api) -or -not (Test-Path $App)) {
    throw "Faltan las carpetas destino ($Api, $App). Ejecutar primero preparar-sitio.ps1 con permisos de Administrador."
}

if ($Rollback) {
    $carpeta = Join-Path $Respaldo $Rollback
    if (-not (Test-Path (Join-Path $carpeta 'api'))) { throw "No existe el respaldo solicitado en $carpeta" }
    Con-Api-Fuera-De-Linea { Restaurar $carpeta }
    Comprobar-Salud
    Write-Output "Rollback completado exitosamente a version $Rollback"
    exit 0
}

if (-not $Zip -or -not (Test-Path $Zip)) { throw "Archivo ZIP no especificado o inexistente." }

$id = (Get-Date).ToString('yyyyMMdd-HHmmss')
$prep = Join-Path $Trabajo "preparado-$id"
$exito = $false

try {
    Expand-Archive -Path $Zip -DestinationPath $prep -Force
    if (-not (Test-Path (Join-Path $prep "api\$ApiDll"))) { throw "El paquete no contiene la DLL requerida ($ApiDll)" }
    if (-not (Test-Path (Join-Path $prep 'app\index.html'))) { throw 'El paquete no contiene index.html para la SPA' }

    # 1. Respaldo del estado previo
    $copia = Join-Path $Respaldo $id
    Copiar $Api (Join-Path $copia 'api') $false
    Copiar $App (Join-Path $copia 'app') $false
    Write-Output "Respaldo preventivo generado en: $copia"

    # 2. Despliegue con proteccion de rollback
    try {
        Primer-Web-Config (Join-Path $prep 'api') $Api
        Primer-Web-Config (Join-Path $prep 'app') $App
        Con-Api-Fuera-De-Linea { Copiar (Join-Path $prep 'api') $Api $false }
        Copiar (Join-Path $prep 'app') $App (-not $SinPurgar)
        Comprobar-Salud
        $exito = $true
    } catch {
        Write-Output "FALLO EN DESPLIEGUE: $($_.Exception.Message). Ejecutando rollback automatico a $id"
        Con-Api-Fuera-De-Linea { Restaurar $copia }
        try {
            Comprobar-Salud
            Write-Output "Sitio restaurado al estado previo funcional."
        } catch {
            Write-Output "ALERTA: Rollback aplicado pero la comprobacion de salud fallo. Se requiere intervencion manual."
        }
    }
} finally {
    Remove-Item $prep -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $Zip -Force -ErrorAction SilentlyContinue
}

if (-not $exito) { exit 1 }

# 3. Purgar respaldos antiguos manteniendo los N mas recientes
Get-ChildItem $Respaldo -Directory | Sort-Object Name -Descending | Select-Object -Skip $Conservar |
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue

Write-Output "Despliegue finalizado con exito: version $id"

