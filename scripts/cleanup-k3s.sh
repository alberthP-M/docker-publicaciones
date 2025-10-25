#!/bin/bash

# Script para limpiar completamente la aplicación de autopartes en K3s
# Autor: Sistema de Autopartes - K3s Cleanup
# Fecha: $(date)

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

NAMESPACE="autoparts-app"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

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

# Función para verificar prerrequisitos
check_prerequisites() {
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl no está disponible."
        exit 1
    fi
    
    if ! kubectl cluster-info &> /dev/null; then
        print_error "No se puede conectar al cluster K3s."
        exit 1
    fi
}

# Función para mostrar información actual
show_current_state() {
    print_header "Estado actual de la aplicación"
    
    if kubectl get namespace $NAMESPACE &> /dev/null; then
        echo -e "${YELLOW}Namespace encontrado: $NAMESPACE${NC}"
        
        echo ""
        echo -e "${YELLOW}Pods:${NC}"
        kubectl get pods -n $NAMESPACE 2>/dev/null || echo "  No hay pods"
        
        echo ""
        echo -e "${YELLOW}Servicios:${NC}"
        kubectl get services -n $NAMESPACE 2>/dev/null || echo "  No hay servicios"
        
        echo ""
        echo -e "${YELLOW}Ingress:${NC}"
        kubectl get ingress -n $NAMESPACE 2>/dev/null || echo "  No hay ingress"
        
        echo ""
        echo -e "${YELLOW}PVC:${NC}"
        kubectl get pvc -n $NAMESPACE 2>/dev/null || echo "  No hay PVC"
        
        echo ""
        echo -e "${YELLOW}Secrets:${NC}"
        kubectl get secrets -n $NAMESPACE 2>/dev/null || echo "  No hay secrets"
        
        echo ""
        echo -e "${YELLOW}ConfigMaps:${NC}"
        kubectl get configmaps -n $NAMESPACE 2>/dev/null || echo "  No hay configmaps"
    else
        print_warning "Namespace '$NAMESPACE' no existe"
    fi
}

# Función para hacer backup de la base de datos
backup_database() {
    print_header "Creando backup de la base de datos"
    
    # Verificar si el pod de postgres existe
    POSTGRES_POD=$(kubectl get pods -l app=postgres -n $NAMESPACE -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
    
    if [ ! -z "$POSTGRES_POD" ]; then
        print_message "Pod de PostgreSQL encontrado: $POSTGRES_POD"
        
        # Crear directorio de backup
        mkdir -p "$PROJECT_ROOT/backups"
        BACKUP_FILE="$PROJECT_ROOT/backups/postgres_backup_$(date +%Y%m%d_%H%M%S).sql"
        
        print_message "Creando backup en: $BACKUP_FILE"
        
        # Ejecutar pg_dump
        if kubectl exec $POSTGRES_POD -n $NAMESPACE -- pg_dump -U postgres app_db > "$BACKUP_FILE" 2>/dev/null; then
            print_message "Backup creado exitosamente ✓"
            echo "  Archivo: $BACKUP_FILE"
            echo "  Tamaño: $(du -h "$BACKUP_FILE" | cut -f1)"
        else
            print_warning "No se pudo crear el backup de la base de datos"
        fi
    else
        print_warning "Pod de PostgreSQL no encontrado, saltando backup"
    fi
}

# Función para detener port-forwarding
stop_port_forwarding() {
    print_header "Deteniendo port-forwarding"
    
    # Buscar procesos de port-forward relacionados con kubectl
    KUBECTL_PF_PIDS=$(pgrep -f "kubectl port-forward" 2>/dev/null || true)
    
    if [ ! -z "$KUBECTL_PF_PIDS" ]; then
        print_message "Deteniendo procesos de port-forward..."
        echo "$KUBECTL_PF_PIDS" | while read -r pid; do
            if kill $pid 2>/dev/null; then
                print_message "Proceso $pid detenido ✓"
            fi
        done
    else
        print_message "No hay procesos de port-forward activos"
    fi
}

# Función para eliminar recursos de Kubernetes
cleanup_kubernetes_resources() {
    print_header "Eliminando recursos de Kubernetes"
    
    if kubectl get namespace $NAMESPACE &> /dev/null; then
        print_message "Eliminando recursos del namespace $NAMESPACE..."
        
        # Eliminar HPA primero (para evitar problemas de scaling)
        print_message "Eliminando HPA..."
        kubectl delete hpa --all -n $NAMESPACE --ignore-not-found=true
        
        # Eliminar ingress
        print_message "Eliminando Ingress..."
        kubectl delete ingress --all -n $NAMESPACE --ignore-not-found=true
        
        # Eliminar servicios
        print_message "Eliminando Services..."
        kubectl delete services --all -n $NAMESPACE --ignore-not-found=true
        
        # Eliminar deployments
        print_message "Eliminando Deployments..."
        kubectl delete deployments --all -n $NAMESPACE --ignore-not-found=true
        
        # Esperar a que los pods terminen
        print_message "Esperando a que los pods terminen..."
        kubectl wait --for=delete pods --all -n $NAMESPACE --timeout=120s 2>/dev/null || true
        
        # Eliminar ConfigMaps y Secrets
        print_message "Eliminando ConfigMaps y Secrets..."
        kubectl delete configmaps --all -n $NAMESPACE --ignore-not-found=true
        kubectl delete secrets --all -n $NAMESPACE --ignore-not-found=true
        
        # Eliminar PVC
        print_message "Eliminando PVC..."
        kubectl delete pvc --all -n $NAMESPACE --ignore-not-found=true
        
        # Eliminar network policies
        print_message "Eliminando Network Policies..."
        kubectl delete networkpolicies --all -n $NAMESPACE --ignore-not-found=true
        
        # Finalmente eliminar el namespace
        print_message "Eliminando namespace $NAMESPACE..."
        kubectl delete namespace $NAMESPACE --ignore-not-found=true
        
        print_message "Recursos de Kubernetes eliminados ✓"
    else
        print_warning "Namespace '$NAMESPACE' no existe"
    fi
}

# Función para limpiar volúmenes persistentes
cleanup_persistent_volumes() {
    print_header "Limpiando volúmenes persistentes"
    
    # Buscar PV relacionados con la aplicación
    PVS=$(kubectl get pv -o jsonpath='{.items[?(@.spec.hostPath.path=="/var/lib/rancher/k3s/storage/postgres-data")].metadata.name}' 2>/dev/null || true)
    
    if [ ! -z "$PVS" ]; then
        print_message "Eliminando volúmenes persistentes..."
        for pv in $PVS; do
            kubectl delete pv $pv --ignore-not-found=true
            print_message "PV $pv eliminado ✓"
        done
    else
        print_message "No hay volúmenes persistentes que limpiar"
    fi
    
    # Preguntar si eliminar datos del host
    echo ""
    read -p "¿Deseas eliminar los datos persistentes del host? (y/N): " delete_data
    if [[ $delete_data =~ ^[Yy]$ ]]; then
        print_warning "Eliminando datos persistentes..."
        sudo rm -rf /var/lib/rancher/k3s/storage/postgres-data 2>/dev/null || true
        print_message "Datos persistentes eliminados ✓"
    else
        print_message "Datos persistentes conservados"
    fi
}

# Función para verificar limpieza
verify_cleanup() {
    print_header "Verificando limpieza"
    
    # Verificar namespace
    if kubectl get namespace $NAMESPACE &> /dev/null; then
        print_warning "El namespace '$NAMESPACE' aún existe"
    else
        print_message "Namespace eliminado correctamente ✓"
    fi
    
    # Verificar pods
    REMAINING_PODS=$(kubectl get pods -A | grep autoparts || true)
    if [ ! -z "$REMAINING_PODS" ]; then
        print_warning "Aún hay pods relacionados con autoparts:"
        echo "$REMAINING_PODS"
    else
        print_message "No quedan pods relacionados ✓"
    fi
    
    # Verificar servicios
    REMAINING_SERVICES=$(kubectl get services -A | grep autoparts || true)
    if [ ! -z "$REMAINING_SERVICES" ]; then
        print_warning "Aún hay servicios relacionados con autoparts:"
        echo "$REMAINING_SERVICES"
    else
        print_message "No quedan servicios relacionados ✓"
    fi
    
    # Verificar procesos de port-forward
    KUBECTL_PF_PIDS=$(pgrep -f "kubectl port-forward" 2>/dev/null || true)
    if [ ! -z "$KUBECTL_PF_PIDS" ]; then
        print_warning "Aún hay procesos de port-forward activos:"
        ps aux | grep "kubectl port-forward" | grep -v grep || true
    else
        print_message "No hay procesos de port-forward activos ✓"
    fi
}

# Función para mostrar resumen final
show_final_summary() {
    print_header "Resumen de limpieza"
    
    echo -e "${GREEN}🧹 Limpieza completada exitosamente${NC}"
    echo ""
    echo -e "${YELLOW}Lo que se eliminó:${NC}"
    echo "• Namespace: $NAMESPACE"
    echo "• Todos los deployments, services, e ingress"
    echo "• ConfigMaps y Secrets"
    echo "• PVC y volúmenes persistentes"
    echo "• Network policies"
    echo "• Procesos de port-forward"
    echo ""
    
    if [ -d "$PROJECT_ROOT/backups" ]; then
        echo -e "${YELLOW}Backups disponibles:${NC}"
        ls -la "$PROJECT_ROOT/backups/" 2>/dev/null || echo "  No hay backups"
    fi
    
    echo ""
    echo -e "${YELLOW}Para volver a desplegar la aplicación:${NC}"
    echo "  ./scripts/deploy-to-k3s.sh"
    echo ""
    echo -e "${YELLOW}Para desinstalar K3s completamente:${NC}"
    echo "  sudo /usr/local/bin/k3s-uninstall.sh"
    echo ""
}

# Función de limpieza selectiva
selective_cleanup() {
    print_header "Limpieza selectiva"
    
    echo "¿Qué deseas limpiar?"
    echo "1) Solo pods y deployments (mantener configuración)"
    echo "2) Aplicación completa (mantener namespace y PV)"
    echo "3) Limpieza completa (todo incluyendo datos)"
    echo "4) Solo detener port-forwarding"
    echo "5) Cancelar"
    
    read -p "Selecciona una opción (1-5): " option
    
    case $option in
        1)
            print_message "Reiniciando deployments..."
            kubectl delete deployments --all -n $NAMESPACE --ignore-not-found=true
            print_message "Deployments eliminados. Los pods se recrearán automáticamente."
            ;;
        2)
            stop_port_forwarding
            kubectl delete deployments,services,ingress,hpa --all -n $NAMESPACE --ignore-not-found=true
            print_message "Aplicación eliminada. Namespace y datos conservados."
            ;;
        3)
            full_cleanup
            ;;
        4)
            stop_port_forwarding
            ;;
        5)
            print_message "Operación cancelada"
            exit 0
            ;;
        *)
            print_error "Opción no válida"
            exit 1
            ;;
    esac
}

# Función de limpieza completa
full_cleanup() {
    backup_database
    stop_port_forwarding
    cleanup_kubernetes_resources
    cleanup_persistent_volumes
    verify_cleanup
    show_final_summary
}

# Función principal
main() {
    local mode="${1:-interactive}"
    
    print_header "Limpieza de la aplicación de autopartes en K3s"
    
    check_prerequisites
    show_current_state
    
    case $mode in
        "full")
            echo ""
            print_warning "⚠️  Limpieza completa - Se eliminará TODA la aplicación y datos"
            read -p "¿Estás seguro? Escribe 'confirmar' para continuar: " confirm
            if [[ $confirm == "confirmar" ]]; then
                full_cleanup
            else
                print_message "Operación cancelada"
            fi
            ;;
        "selective")
            selective_cleanup
            ;;
        "interactive"|*)
            echo ""
            echo "Modos de limpieza disponibles:"
            echo "1) Limpieza completa (elimina todo)"
            echo "2) Limpieza selectiva (opciones)"
            echo "3) Cancelar"
            
            read -p "Selecciona un modo (1-3): " mode_choice
            
            case $mode_choice in
                1)
                    print_warning "⚠️  Limpieza completa - Se eliminará TODA la aplicación y datos"
                    read -p "¿Estás seguro? Escribe 'confirmar' para continuar: " confirm
                    if [[ $confirm == "confirmar" ]]; then
                        full_cleanup
                    else
                        print_message "Operación cancelada"
                    fi
                    ;;
                2)
                    selective_cleanup
                    ;;
                3)
                    print_message "Operación cancelada"
                    exit 0
                    ;;
                *)
                    print_error "Opción no válida"
                    exit 1
                    ;;
            esac
            ;;
    esac
}

# Mostrar ayuda
if [[ "$1" == "help" ]] || [[ "$1" == "--help" ]] || [[ "$1" == "-h" ]]; then
    echo "Script de limpieza para la aplicación de autopartes en K3s"
    echo ""
    echo "Uso: $0 [MODO]"
    echo ""
    echo "Modos disponibles:"
    echo "  (sin parámetros)  - Modo interactivo"
    echo "  full              - Limpieza completa"
    echo "  selective         - Limpieza selectiva"
    echo "  help              - Mostrar esta ayuda"
    echo ""
    echo "Ejemplos:"
    echo "  $0                # Modo interactivo"
    echo "  $0 full           # Limpieza completa"
    echo "  $0 selective      # Limpieza selectiva"
    exit 0
fi

# Ejecutar función principal
main "$@"