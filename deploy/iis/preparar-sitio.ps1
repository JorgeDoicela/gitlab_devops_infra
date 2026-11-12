# Aprovisionamiento inicial del sitio en IIS (Ejecutar como Administrador).
# Crea carpetas, Application Pool sin codigo administrado, Web Applications y permisos ACL.

param(
    [Parameter(Mandatory = $true)][string]$Proyecto,
    [Parameter(Mandatory = $true)][string]$UsuarioDespliegue,
    [string]$SitioIis = 'Default Web Site',
    [string]$Raiz = 'C:\inetpub\wwwroot'
)
$ErrorActionPreference = 'Stop'
Import-Module WebAdministration

if ($Proyecto -notmatch '^[A-Za-z0-9]+$') { throw 'Proyecto: solo caracteres alfanumericos.' }

$api  = Join-Path $Raiz "api$Proyecto"
$app  = Join-Path $Raiz "app$Proyecto"
$pool = "pool-$Proyecto"

New-Item -ItemType Directory -Force -Path $api, $app, "C:\despliegue\$Proyecto", "C:\respaldos-despliegue\$Proyecto" | Out-Null

# 1. Crear Pool de Aplicacion para ASP.NET Core (Sin codigo administrado)
if (-not (Test-Path "IIS:\AppPools\$pool")) {
    New-WebAppPool -Name $pool | Out-Null
}
Set-ItemProperty "IIS:\AppPools\$pool" -Name managedRuntimeVersion -Value ''

# 2. Crear las Aplicaciones IIS para API y SPA
foreach ($par in @(@("api$Proyecto", $api), @("app$Proyecto", $app))) {
    $ruta = "IIS:\Sites\$SitioIis\$($par[0])"
    if (-not (Test-Path $ruta)) {
        New-WebApplication -Name $par[0] -Site $SitioIis -PhysicalPath $par[1] -ApplicationPool $pool | Out-Null
    }
}

# 3. Permisos para el usuario de despliegue SSH
foreach ($carpeta in @($api, $app, "C:\despliegue\$Proyecto", "C:\respaldos-despliegue\$Proyecto")) {
    icacls $carpeta /grant "${UsuarioDespliegue}:(OI)(CI)M" | Out-Null
}

# 4. Permisos de lectura/escritura para la identidad del Pool IIS
icacls $api /grant "IIS AppPool\${pool}:(OI)(CI)RX" | Out-Null
foreach ($sub in @('logs', 'Uploads')) {
    $d = Join-Path $api $sub
    New-Item -ItemType Directory -Force -Path $d | Out-Null
    icacls $d /grant "IIS AppPool\${pool}:(OI)(CI)M" | Out-Null
}

# 5. Habilitar Autenticacion Anonima
Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/anonymousAuthentication" -Name enabled -Value True -PSPath "IIS:\Sites\$SitioIis\api$Proyecto"
Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/anonymousAuthentication" -Name enabled -Value True -PSPath "IIS:\Sites\$SitioIis\app$Proyecto"

Write-Output "Aprovisionamiento completado exitosamente: $api y $app enlazados al pool $pool."
Write-Output "Configuracion pendiente: Crear $api\appsettings.Production.json con las cadenas de conexion de produccion."

