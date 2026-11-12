# Runbook Operativo de Administracion y Despliegue en Servidores

Este manual consolida los comandos exactos de configuracion en sistemas operativos Windows Server, servicios IIS, configuracion de OpenSSH y resolucion de incidentes operacionales.

---

## 1. Comandos de Preparacion en IIS (Ejecutar como Administrador)

### A. Respaldo Preventivo de la Configuracion Global de IIS
Antes de incorporar o modificar sitios en IIS, capture siempre un snapshot de la configuracion del servidor:

```cmd
%windir%\system32\inetsrv\appcmd add backup SnapshotPrevio
%windir%\system32\inetsrv\appcmd list backup
```

Para revertir la configuracion en caso de corrupcion:
```cmd
%windir%\system32\inetsrv\appcmd restore backup SnapshotPrevio
```

### B. Creacion de Application Pool y Aplicaciones
```powershell
Import-Module WebAdministration

# Crear Pool para .NET Core (sin codigo administrado)
$pool = "pool-MiApp"
if (-not (Test-Path "IIS:\AppPools\$pool")) {
    New-WebAppPool -Name $pool
}
Set-ItemProperty "IIS:\AppPools\$pool" -Name managedRuntimeVersion -Value ''

# Asociar Aplicaciones Web dentro del Sitio Existente
$sitio = "Default Web Site" # O el nombre del sitio de desarrollo/staging
New-WebApplication -Name "apiMiApp" -Site $sitio -PhysicalPath "C:\inetpub\sitios\dev\apiMiApp" -ApplicationPool $pool
New-WebApplication -Name "appMiApp" -Site $sitio -PhysicalPath "C:\inetpub\sitios\dev\appMiApp" -ApplicationPool $pool

# Habilitar Autenticacion Anonima
Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/anonymousAuthentication" -Name enabled -Value True -PSPath "IIS:\Sites\$sitio\apiMiApp"
Set-WebConfigurationProperty -Filter "/system.webServer/security/authentication/anonymousAuthentication" -Name enabled -Value True -PSPath "IIS:\Sites\$sitio\appMiApp"
```

---

## 2. Permisos del Sistema de Archivos (NTFS / icacls)

> [!IMPORTANT]
> En Windows con idioma en español, los nombres de grupos (`Administrators`, `SYSTEM`) fallan en `icacls`. Use siempre **Identificadores de Seguridad (SID)** estandar:
> - `*S-1-5-32-544`: Grupo Administradores.
> - `*S-1-5-18`: Cuenta Local SYSTEM.

### Permisos para el Usuario de Despliegue (`svc-deploy`)
```cmd
icacls "C:\inetpub\sitios\dev\apiMiApp" /grant "svc-deploy:(OI)(CI)M"
icacls "C:\inetpub\sitios\dev\appMiApp" /grant "svc-deploy:(OI)(CI)M"
icacls "C:\despliegue\MiApp-dev" /grant "svc-deploy:(OI)(CI)M"
icacls "C:\respaldos-despliegue\MiApp-dev" /grant "svc-deploy:(OI)(CI)M"
```

### Permisos para la Identidad del Pool de IIS (`IIS AppPool\<PoolName>`)
```cmd
icacls "C:\inetpub\sitios\dev\apiMiApp" /grant "IIS AppPool\pool-MiApp:(OI)(CI)RX"
icacls "C:\inetpub\sitios\dev\apiMiApp\logs" /grant "IIS AppPool\pool-MiApp:(OI)(CI)M"
icacls "C:\inetpub\sitios\dev\apiMiApp\Uploads" /grant "IIS AppPool\pool-MiApp:(OI)(CI)M"
```

### Proteccion de Cadenas de Conexion (`appsettings.Production.json`)
El archivo de configuracion con contraseñas de bases de datos de produccion no debe ser accesible por el usuario de despliegue ni usuarios estandar:
```cmd
icacls "C:\inetpub\sitios\dev\apiMiApp\appsettings.Production.json" /inheritance:r /grant "IIS AppPool\pool-MiApp:R" "*S-1-5-32-544:F"
```

---

## 3. Configuracion de OpenSSH Server en Windows

Para habilitar despliegues automatizados por SSH sin contraseñas:

1. **Instalar la caracteristica OpenSSH Server:**
   ```powershell
   Add-WindowsCapability -Online -Name OpenSSH.Server~~~~0.0.1.0
   Start-Service sshd
   Set-Service -Name sshd -StartupType 'Automatic'
   ```

2. **Configuracion de `sshd_config` (`C:\ProgramData\ssh\sshd_config`):**
   ```text
   PubkeyAuthentication yes
   PasswordAuthentication no
   PermitEmptyPasswords no
   AuthorizedKeysFile .ssh/authorized_keys
   ```

3. **Ubicacion de Claves Autorizadas:**
   - Para usuarios no administradores (ej. `svc-deploy`):
     `C:\Users\svc-deploy\.ssh\authorized_keys`
   - Permisos estrictos requeridos por SSH en Windows (si los permisos son muy amplios, sshd rechaza la conexion):
     ```cmd
     icacls "C:\Users\svc-deploy\.ssh" /inheritance:r /grant "svc-deploy:(OI)(CI)F" "*S-1-5-18:F"
     icacls "C:\Users\svc-deploy\.ssh\authorized_keys" /inheritance:r /grant "svc-deploy:R" "*S-1-5-18:F"
     ```

---

## 4. Trampas Operacionales Comunes y Diagnostico

1. **SSH en Windows abre `cmd.exe` por defecto:**
   - Las instrucciones de PowerShell remotas deben ejecutarse como:
     `powershell -NoProfile -ExecutionPolicy Bypass -Command "..."` o `-File C:\ruta\script.ps1`.
2. **`DEPLOY_SSH_KEY` sin salto de linea final:**
   - Las claves privadas OpenSSH (`-----END OPENSSH PRIVATE KEY-----`) requieren estrictamente un carácter de nueva línea (`\n`) al final. Sin él, el cliente OpenSSH en el runner falla silenciosamente o reporta formato de clave inválido.
3. **`DEPLOY_HOST_KEY` debe ser la clave publica del servidor:**
   - Se obtiene desde cualquier terminal con:
     `ssh-keyscan -p <puerto> <ip-servidor>`
   - Corresponde a la entrada que va en `known_hosts`.
4. **Módulo URL Rewrite ausente en IIS:**
   - Si la SPA Angular utiliza un `web.config` con reglas `<rewrite>`, pero el módulo URL Rewrite de IIS no está instalado, IIS arrojará un error `HTTP 500.19`.
   - El script `desplegar.ps1` detecta automáticamente si `rewrite.dll` existe en `%windir%\system32\inetsrv\` antes de copiar dicho archivo para prevenir la caída del sitio.

