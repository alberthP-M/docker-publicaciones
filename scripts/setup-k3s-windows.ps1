# PowerShell Script para configurar K3s en Windows usando WSL2
# Autor: Sistema de Autopartes - K3s Setup para Windows
# Fecha: Get-Date

param(
    [string]$Distro = "Ubuntu",
    [switch]$CloneRepo = $false,
    [switch]$Help = $false
)

function Show-Help {
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "K3s Setup para Windows con WSL2" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "Uso:" -ForegroundColor Yellow
    Write-Host "  .\setup-k3s-windows.ps1 [-Distro <nombre>] [-CloneRepo] [-Help]"
    Write-Host ""
    Write-Host "Parámetros:" -ForegroundColor Yellow
    Write-Host "  -Distro <nombre>  Nombre de la distribución WSL2 (default: Ubuntu)"
    Write-Host "  -CloneRepo        Clonar automáticamente el repositorio del proyecto"
    Write-Host "  -Help             Mostrar esta ayuda"
    Write-Host ""
    Write-Host "Ejemplos:" -ForegroundColor Yellow
    Write-Host "  .\setup-k3s-windows.ps1"
    Write-Host "  .\setup-k3s-windows.ps1 -Distro Ubuntu -CloneRepo"
    Write-Host "  .\setup-k3s-windows.ps1 -Help"
    Write-Host ""
    exit 0
}

function Write-ColorText {
    param(
        [string]$Text,
        [string]$Color = "White"
    )
    Write-Host $Text -ForegroundColor $Color
}

function Test-WSL {
    try {
        $wslVersion = wsl --version 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-ColorText "✅ WSL2 detectado correctamente" "Green"
            return $true
        }
    }
    catch {
        Write-ColorText "❌ WSL2 no está instalado o configurado" "Red"
        Write-ColorText "" "White"
        Write-ColorText "Para instalar WSL2:" "Yellow"
        Write-ColorText "1. Ejecuta como administrador: wsl --install" "White"
        Write-ColorText "2. Reinicia tu computadora" "White"
        Write-ColorText "3. Instala Ubuntu desde Microsoft Store" "White"
        Write-ColorText "4. Ejecuta Ubuntu y configura tu usuario" "White"
        return $false
    }
}

function Show-WSLDistros {
    Write-ColorText "📋 Distribuciones WSL disponibles:" "Cyan"
    wsl -l -v
    Write-Host ""
}

function Install-K3sInWSL {
    param([string]$Distribution)
    
    Write-ColorText "🚀 Instalando K3s en WSL2 ($Distribution)..." "Cyan"
    Write-Host ""
    
    # Crear script temporal
    $tempScript = @"
#!/bin/bash
set -e

echo "🔄 Actualizando sistema..."
sudo apt update && sudo apt upgrade -y

echo "📦 Instalando dependencias..."
sudo apt install -y curl wget git

echo "⬇️ Descargando e instalando K3s..."
curl -sfL https://get.k3s.io | sh -

echo "⚙️ Configurando kubectl..."
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown `$USER:`$USER ~/.kube/config
export KUBECONFIG=~/.kube/config
echo 'export KUBECONFIG=~/.kube/config' >> ~/.bashrc

echo "🔍 Verificando instalación..."
kubectl get nodes

echo ""
echo "✅ K3s instalado correctamente en WSL2!"
echo ""
echo "🎯 Próximos pasos:"
echo "1. Clona el repositorio: git clone https://github.com/RMP11/docker-rmp"
echo "2. Ve al directorio: cd docker-rmp"  
echo "3. Haz ejecutables los scripts: chmod +x scripts/*.sh"
echo "4. Despliega la app: ./scripts/deploy-to-k3s.sh"
echo ""
"@
    
    # Guardar script temporal
    $tempScript | Out-File -FilePath "temp_k3s_setup.sh" -Encoding UTF8
    
    # Ejecutar en WSL
    try {
        wsl -d $Distribution bash temp_k3s_setup.sh
        if ($LASTEXITCODE -eq 0) {
            Write-ColorText "✅ Instalación completada exitosamente" "Green"
            return $true
        } else {
            Write-ColorText "❌ Error durante la instalación" "Red"
            return $false
        }
    }
    catch {
        Write-ColorText "❌ Error ejecutando script en WSL" "Red"
        return $false
    }
    finally {
        # Limpiar archivo temporal
        if (Test-Path "temp_k3s_setup.sh") {
            Remove-Item "temp_k3s_setup.sh"
        }
    }
}

function Clone-Repository {
    param([string]$Distribution)
    
    Write-ColorText "📥 Clonando repositorio del proyecto..." "Cyan"
    
    $cloneScript = @"
cd ~
git clone https://github.com/RMP11/docker-rmp
cd docker-rmp
chmod +x scripts/*.sh
echo "✅ Repositorio clonado en ~/docker-rmp"
echo ""
echo "Para desplegar la aplicación:"
echo "  wsl -d $Distribution"
echo "  cd docker-rmp"
echo "  ./scripts/deploy-to-k3s.sh"
"@
    
    try {
        $cloneScript | wsl -d $Distribution bash
        Write-ColorText "✅ Repositorio clonado correctamente" "Green"
    }
    catch {
        Write-ColorText "❌ Error clonando repositorio" "Red"
    }
}

function Show-PostInstallInfo {
    param([string]$Distribution)
    
    Write-Host ""
    Write-ColorText "========================================" "Cyan"
    Write-ColorText "🎉 Configuración completada" "Green"
    Write-ColorText "========================================" "Cyan"
    Write-Host ""
    
    Write-ColorText "🔧 Comandos útiles:" "Yellow"
    Write-Host "  Acceder a WSL2:     wsl -d $Distribution"
    Write-Host "  Detener K3s:        wsl -d $Distribution sudo systemctl stop k3s"
    Write-Host "  Iniciar K3s:        wsl -d $Distribution sudo systemctl start k3s"
    Write-Host "  Estado K3s:         wsl -d $Distribution sudo systemctl status k3s"
    Write-Host "  Ver pods:           wsl -d $Distribution kubectl get pods -A"
    Write-Host ""
    
    Write-ColorText "🌐 URLs de acceso (después del despliegue):" "Yellow"
    Write-Host "  Frontend:           http://localhost:30080"
    Write-Host "  Backend API:        http://localhost:30500/api"
    Write-Host "  Adminer:            http://localhost:30808"
    Write-Host "  Dozzle:             http://localhost:30809"
    Write-Host ""
    
    Write-ColorText "📝 Credenciales de la aplicación:" "Yellow"
    Write-Host "  Usuario:            admin@fake.com"
    Write-Host "  Contraseña:         123456"
    Write-Host ""
}

# Función principal
function Main {
    if ($Help) {
        Show-Help
    }
    
    Write-ColorText "========================================" "Cyan"
    Write-ColorText "K3s Setup para Windows con WSL2" "Cyan"
    Write-ColorText "========================================" "Cyan"
    Write-Host ""
    
    # Verificar WSL2
    if (-not (Test-WSL)) {
        exit 1
    }
    
    # Mostrar distribuciones disponibles
    Show-WSLDistros
    
    # Verificar si la distribución existe
    $distros = wsl -l -q
    if ($distros -notcontains $Distro) {
        Write-ColorText "❌ Distribución '$Distro' no encontrada" "Red"
        Write-ColorText "Distribuciones disponibles:" "Yellow"
        $distros | ForEach-Object { Write-Host "  - $_" }
        exit 1
    }
    
    Write-ColorText "🎯 Usando distribución: $Distro" "Green"
    Write-Host ""
    
    # Instalar K3s
    if (Install-K3sInWSL -Distribution $Distro) {
        Write-Host ""
        
        # Clonar repositorio si se solicitó
        if ($CloneRepo) {
            Clone-Repository -Distribution $Distro
        } else {
            $clone = Read-Host "¿Deseas clonar el repositorio del proyecto? (s/N)"
            if ($clone -eq "s" -or $clone -eq "S") {
                Clone-Repository -Distribution $Distro
            }
        }
        
        # Mostrar información post-instalación
        Show-PostInstallInfo -Distribution $Distro
        
        Write-ColorText "🚀 ¡Listo! K3s está configurado y funcionando." "Green"
    } else {
        Write-ColorText "❌ La instalación falló. Revisa los logs anteriores." "Red"
        exit 1
    }
}

# Ejecutar función principal
Main