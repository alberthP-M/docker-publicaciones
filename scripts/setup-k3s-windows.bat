@echo off
:: Script para configurar K3s en Windows usando WSL2
:: Autor: Sistema de Autopartes - K3s Setup para Windows
:: Fecha: %date%

echo ================================
echo K3s Setup para Windows con WSL2
echo ================================
echo.

:: Verificar si WSL2 está instalado
wsl --version >nul 2>&1
if %errorlevel% neq 0 (
    echo ERROR: WSL2 no está instalado o configurado correctamente.
    echo.
    echo Para instalar WSL2:
    echo 1. Ejecuta como administrador: wsl --install
    echo 2. Reinicia tu computadora
    echo 3. Instala Ubuntu desde Microsoft Store
    echo 4. Ejecuta Ubuntu y configura tu usuario
    echo.
    pause
    exit /b 1
)

echo WSL2 detectado correctamente.
echo.

:: Verificar distribución de Linux
echo Distribuciones de WSL disponibles:
wsl -l -v
echo.

:: Preguntar por la distribución a usar
set /p "distro=Ingresa el nombre de tu distribución WSL (ej: Ubuntu): "
if "%distro%"=="" set distro=Ubuntu

echo.
echo Usando distribución: %distro%
echo.

:: Crear script temporal para ejecutar en WSL
echo #!/bin/bash > temp_k3s_setup.sh
echo echo "🚀 Configurando K3s en WSL2..." >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Actualizando sistema..." >> temp_k3s_setup.sh
echo sudo apt update ^&^& sudo apt upgrade -y >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Instalando dependencias..." >> temp_k3s_setup.sh
echo sudo apt install -y curl wget git >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Descargando e instalando K3s..." >> temp_k3s_setup.sh
echo curl -sfL https://get.k3s.io ^| sh - >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Configurando kubectl..." >> temp_k3s_setup.sh
echo mkdir -p ~/.kube >> temp_k3s_setup.sh
echo sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config >> temp_k3s_setup.sh
echo sudo chown $USER:$USER ~/.kube/config >> temp_k3s_setup.sh
echo export KUBECONFIG=~/.kube/config >> temp_k3s_setup.sh
echo echo 'export KUBECONFIG=~/.kube/config' ^>^> ~/.bashrc >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Verificando instalación..." >> temp_k3s_setup.sh
echo kubectl get nodes >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "✅ K3s instalado correctamente en WSL2!" >> temp_k3s_setup.sh
echo echo "" >> temp_k3s_setup.sh
echo echo "Próximos pasos:" >> temp_k3s_setup.sh
echo echo "1. Clona el repositorio: git clone https://github.com/RMP11/docker-rmp" >> temp_k3s_setup.sh
echo echo "2. Ve al directorio: cd docker-rmp" >> temp_k3s_setup.sh
echo echo "3. Ejecuta: chmod +x scripts/*.sh" >> temp_k3s_setup.sh
echo echo "4. Despliega la app: ./scripts/deploy-to-k3s.sh" >> temp_k3s_setup.sh

:: Ejecutar script en WSL
echo Ejecutando instalación de K3s en WSL2...
echo.
wsl -d %distro% bash temp_k3s_setup.sh

:: Limpiar archivo temporal
del temp_k3s_setup.sh

echo.
echo ================================
echo Configuración completada
echo ================================
echo.
echo Para acceder a tu entorno WSL2:
echo   wsl -d %distro%
echo.
echo Para detener K3s:
echo   wsl -d %distro% sudo systemctl stop k3s
echo.
echo Para iniciar K3s:
echo   wsl -d %distro% sudo systemctl start k3s
echo.
echo Para ver el estado:
echo   wsl -d %distro% sudo systemctl status k3s
echo.

:: Preguntar si desea clonar el repositorio
set /p "clone=¿Deseas clonar el repositorio del proyecto ahora? (s/N): "
if /i "%clone%"=="s" (
    echo.
    echo Clonando repositorio...
    wsl -d %distro% bash -c "cd ~ && git clone https://github.com/RMP11/docker-rmp && cd docker-rmp && chmod +x scripts/*.sh"
    echo.
    echo Repositorio clonado en ~/docker-rmp
    echo.
    echo Para desplegar la aplicación:
    echo   wsl -d %distro%
    echo   cd docker-rmp
    echo   ./scripts/deploy-to-k3s.sh
)

echo.
pause