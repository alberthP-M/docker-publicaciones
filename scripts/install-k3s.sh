#!/bin/bash

# Script para instalar y configurar K3s
# Autor: Sistema de Autopartes - K3s Setup
# Fecha: $(date)

set -e

echo "🚀 Iniciando instalación y configuración de K3s para la plataforma de autopartes..."

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Función para imprimir mensajes coloreados
print_message() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

print_header() {
    echo -e "${BLUE}===================================================${NC}"
    echo -e "${BLUE}$1${NC}"
    echo -e "${BLUE}===================================================${NC}"
}

# Verificar si se ejecuta como root para algunas operaciones
check_root() {
    if [[ $EUID -eq 0 ]]; then
        print_warning "Ejecutando como root. Algunas operaciones requerirán permisos sudo."
    fi
}

# Función para verificar prerrequisitos
check_prerequisites() {
    print_header "Verificando prerrequisitos"
    
    # Verificar sistema operativo
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        print_message "Sistema Linux detectado ✓"
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        print_message "Sistema macOS detectado ✓"
    else
        print_error "Sistema operativo no soportado: $OSTYPE"
        exit 1
    fi
    
    # Verificar curl
    if command -v curl &> /dev/null; then
        print_message "curl está disponible ✓"
    else
        print_error "curl no está instalado. Por favor instálalo antes de continuar."
        exit 1
    fi
    
    # Verificar git
    if command -v git &> /dev/null; then
        print_message "git está disponible ✓"
    else
        print_warning "git no está instalado. Es recomendable tenerlo para clonar repositorios."
    fi
}

# Función para instalar K3s
install_k3s() {
    print_header "Instalando K3s"
    
    if command -v k3s &> /dev/null; then
        print_warning "K3s ya está instalado. Verificando versión..."
        k3s --version
        read -p "¿Deseas reinstalar K3s? (y/N): " reinstall
        if [[ $reinstall =~ ^[Yy]$ ]]; then
            print_message "Desinstalando K3s existente..."
            if [ -f /usr/local/bin/k3s-uninstall.sh ]; then
                sudo /usr/local/bin/k3s-uninstall.sh
            fi
        else
            print_message "Usando instalación existente de K3s"
            return 0
        fi
    fi
    
    print_message "Descargando e instalando K3s..."
    curl -sfL https://get.k3s.io | sh -
    
    # Verificar instalación
    if command -v k3s &> /dev/null; then
        print_message "K3s instalado correctamente ✓"
        sudo k3s --version
    else
        print_error "Error en la instalación de K3s"
        exit 1
    fi
}

# Función para configurar kubectl
configure_kubectl() {
    print_header "Configurando kubectl"
    
    # Crear directorio .kube si no existe
    mkdir -p ~/.kube
    
    # Copiar configuración de K3s
    if [ -f /etc/rancher/k3s/k3s.yaml ]; then
        print_message "Copiando configuración de K3s a kubectl..."
        sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
        sudo chown $USER:$USER ~/.kube/config
        chmod 600 ~/.kube/config
        
        # Establecer variable de entorno
        export KUBECONFIG=~/.kube/config
        echo 'export KUBECONFIG=~/.kube/config' >> ~/.bashrc
        
        print_message "kubectl configurado correctamente ✓"
    else
        print_error "No se encontró el archivo de configuración de K3s"
        exit 1
    fi
    
    # Verificar conexión
    if kubectl get nodes &> /dev/null; then
        print_message "Conexión con el cluster K3s verificada ✓"
        kubectl get nodes
    else
        print_error "No se pudo conectar al cluster K3s"
        exit 1
    fi
}

# Función para verificar servicios del sistema
verify_k3s_services() {
    print_header "Verificando servicios de K3s"
    
    print_message "Estado del servicio K3s:"
    sudo systemctl status k3s --no-pager
    
    print_message "Verificando pods del sistema:"
    kubectl get pods -n kube-system
    
    print_message "Verificando que Traefik esté funcionando:"
    kubectl get pods -n kube-system -l app.kubernetes.io/name=traefik
}

# Función para crear alias útiles
create_aliases() {
    print_header "Creando aliases útiles"
    
    # Crear archivo de aliases si no existe
    if ! grep -q "# K3s Aliases" ~/.bashrc; then
        cat << 'EOF' >> ~/.bashrc

# K3s Aliases
alias k='kubectl'
alias kgp='kubectl get pods'
alias kgs='kubectl get services'
alias kgn='kubectl get nodes'
alias kga='kubectl get all'
alias kdp='kubectl describe pod'
alias kds='kubectl describe service'
alias klogs='kubectl logs'
alias kns='kubectl config set-context --current --namespace'
alias k3s-start='sudo systemctl start k3s'
alias k3s-stop='sudo systemctl stop k3s'
alias k3s-restart='sudo systemctl restart k3s'
alias k3s-status='sudo systemctl status k3s'
alias k3s-logs='sudo journalctl -u k3s -f'
EOF
        print_message "Aliases creados en ~/.bashrc ✓"
        print_message "Ejecuta 'source ~/.bashrc' para cargar los aliases"
    else
        print_message "Los aliases ya existen en ~/.bashrc"
    fi
}

# Función para mostrar información importante
show_important_info() {
    print_header "Información importante"
    
    echo -e "${GREEN}🎉 Instalación de K3s completada exitosamente!${NC}"
    echo ""
    echo -e "${YELLOW}Información del cluster:${NC}"
    echo "• Nodos: $(kubectl get nodes --no-headers | wc -l)"
    echo "• Version de K3s: $(k3s --version | head -1)"
    echo "• Configuración de kubectl: ~/.kube/config"
    echo ""
    echo -e "${YELLOW}URLs importantes:${NC}"
    NODE_IP=$(kubectl get nodes -o wide --no-headers | awk '{print $6}' | head -1)
    echo "• IP del nodo: $NODE_IP"
    echo "• Traefik Dashboard: http://$NODE_IP:8080 (si está habilitado)"
    echo ""
    echo -e "${YELLOW}Comandos útiles:${NC}"
    echo "• Ver nodos: kubectl get nodes"
    echo "• Ver pods: kubectl get pods -A"
    echo "• Ver servicios: kubectl get services -A"
    echo "• Logs de K3s: sudo journalctl -u k3s -f"
    echo "• Estado de K3s: sudo systemctl status k3s"
    echo ""
    echo -e "${YELLOW}Próximos pasos:${NC}"
    echo "1. Ejecuta: source ~/.bashrc (para cargar aliases)"
    echo "2. Clona el repositorio: git clone https://github.com/RMP11/docker-rmp"
    echo "3. Ve al directorio: cd docker-rmp"
    echo "4. Ejecuta el script de despliegue: ./scripts/deploy-to-k3s.sh"
    echo ""
    echo -e "${GREEN}¡Listo para desplegar la aplicación de autopartes!${NC}"
}

# Función principal
main() {
    print_header "Configuración de K3s para Plataforma de Autopartes"
    
    check_prerequisites
    install_k3s
    configure_kubectl
    verify_k3s_services
    create_aliases
    show_important_info
    
    echo ""
    print_message "¡Instalación completada! K3s está listo para usar."
}

# Ejecutar función principal
main "$@"