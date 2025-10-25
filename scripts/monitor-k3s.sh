#!/bin/bash

# Script para monitorear la aplicación de autopartes en K3s
# Autor: Sistema de Autopartes - K3s Monitoring
# Fecha: $(date)

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

NAMESPACE="autoparts-app"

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

# Función para mostrar estado general
show_status() {
    print_header "Estado general de la aplicación"
    
    echo -e "${YELLOW}Nodos del cluster:${NC}"
    kubectl get nodes -o wide
    
    echo ""
    echo -e "${YELLOW}Pods en el namespace $NAMESPACE:${NC}"
    kubectl get pods -n $NAMESPACE -o wide
    
    echo ""
    echo -e "${YELLOW}Servicios:${NC}"
    kubectl get services -n $NAMESPACE
    
    echo ""
    echo -e "${YELLOW}Ingress:${NC}"
    kubectl get ingress -n $NAMESPACE
    
    echo ""
    echo -e "${YELLOW}HPA (Horizontal Pod Autoscaler):${NC}"
    kubectl get hpa -n $NAMESPACE
    
    echo ""
    echo -e "${YELLOW}PVC (Persistent Volume Claims):${NC}"
    kubectl get pvc -n $NAMESPACE
}

# Función para mostrar logs en tiempo real
show_logs() {
    local component="${1:-all}"
    
    case $component in
        "backend")
            print_header "Logs del Backend (tiempo real)"
            kubectl logs -l app=backend -n $NAMESPACE --tail=100 -f
            ;;
        "frontend")
            print_header "Logs del Frontend (tiempo real)"
            kubectl logs -l app=frontend -n $NAMESPACE --tail=100 -f
            ;;
        "database")
            print_header "Logs de la Base de Datos (tiempo real)"
            kubectl logs -l app=postgres -n $NAMESPACE --tail=100 -f
            ;;
        "adminer")
            print_header "Logs de Adminer (tiempo real)"
            kubectl logs -l app=adminer -n $NAMESPACE --tail=100 -f
            ;;
        "dozzle")
            print_header "Logs de Dozzle (tiempo real)"
            kubectl logs -l app=dozzle -n $NAMESPACE --tail=100 -f
            ;;
        "all")
            print_header "Logs recientes de todos los componentes"
            echo -e "${YELLOW}=== BACKEND ===${NC}"
            kubectl logs -l app=backend -n $NAMESPACE --tail=20
            echo -e "${YELLOW}=== FRONTEND ===${NC}"
            kubectl logs -l app=frontend -n $NAMESPACE --tail=20
            echo -e "${YELLOW}=== DATABASE ===${NC}"
            kubectl logs -l app=postgres -n $NAMESPACE --tail=20
            echo -e "${YELLOW}=== ADMINER ===${NC}"
            kubectl logs -l app=adminer -n $NAMESPACE --tail=10
            echo -e "${YELLOW}=== DOZZLE ===${NC}"
            kubectl logs -l app=dozzle -n $NAMESPACE --tail=10
            ;;
        *)
            print_error "Componente no válido. Opciones: backend, frontend, database, adminer, dozzle, all"
            exit 1
            ;;
    esac
}

# Función para mostrar métricas de recursos
show_metrics() {
    print_header "Métricas de recursos"
    
    echo -e "${YELLOW}Uso de recursos por nodo:${NC}"
    kubectl top nodes 2>/dev/null || print_warning "Metrics server no disponible"
    
    echo ""
    echo -e "${YELLOW}Uso de recursos por pod:${NC}"
    kubectl top pods -n $NAMESPACE 2>/dev/null || print_warning "Metrics server no disponible"
    
    echo ""
    echo -e "${YELLOW}Estado de los HPA:${NC}"
    kubectl get hpa -n $NAMESPACE
    
    echo ""
    echo -e "${YELLOW}Eventos recientes:${NC}"
    kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | tail -20
}

# Función para verificar conectividad
check_connectivity() {
    print_header "Verificando conectividad"
    
    # Obtener IP del nodo
    NODE_IP=$(kubectl get nodes -o wide --no-headers | awk '{print $6}' | head -1)
    
    print_message "IP del nodo K3s: $NODE_IP"
    
    # Verificar servicios NodePort
    echo ""
    echo -e "${YELLOW}Verificando servicios NodePort:${NC}"
    
    services=(
        "frontend-nodeport:30080:Frontend"
        "backend-nodeport:30500:Backend API"
        "adminer-nodeport:30808:Adminer"
        "dozzle-nodeport:30809:Dozzle"
    )
    
    for service_info in "${services[@]}"; do
        IFS=':' read -r service_name port description <<< "$service_info"
        
        if kubectl get service $service_name -n $NAMESPACE &>/dev/null; then
            if timeout 5 bash -c "echo >/dev/tcp/$NODE_IP/$port" 2>/dev/null; then
                print_message "$description: http://$NODE_IP:$port ✓"
            else
                print_warning "$description: http://$NODE_IP:$port (no responde)"
            fi
        else
            print_warning "$description: Servicio $service_name no encontrado"
        fi
    done
    
    # Verificar conectividad interna
    echo ""
    echo -e "${YELLOW}Verificando conectividad interna:${NC}"
    
    # Test desde un pod del frontend al backend
    FRONTEND_POD=$(kubectl get pods -l app=frontend -n $NAMESPACE -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
    if [ ! -z "$FRONTEND_POD" ]; then
        if kubectl exec $FRONTEND_POD -n $NAMESPACE -- wget -q --spider http://backend-service:5000/api 2>/dev/null; then
            print_message "Conectividad Frontend -> Backend ✓"
        else
            print_warning "Conectividad Frontend -> Backend ✗"
        fi
    fi
    
    # Test desde un pod del backend a la base de datos
    BACKEND_POD=$(kubectl get pods -l app=backend -n $NAMESPACE -o jsonpath='{.items[0].metadata.name}' 2>/dev/null)
    if [ ! -z "$BACKEND_POD" ]; then
        if kubectl exec $BACKEND_POD -n $NAMESPACE -- nc -z postgres-service 5432 2>/dev/null; then
            print_message "Conectividad Backend -> Database ✓"
        else
            print_warning "Conectividad Backend -> Database ✗"
        fi
    fi
}

# Función para restart de componentes
restart_component() {
    local component="$1"
    
    case $component in
        "backend")
            print_message "Reiniciando Backend..."
            kubectl rollout restart deployment/backend -n $NAMESPACE
            kubectl rollout status deployment/backend -n $NAMESPACE
            ;;
        "frontend")
            print_message "Reiniciando Frontend..."
            kubectl rollout restart deployment/frontend -n $NAMESPACE
            kubectl rollout status deployment/frontend -n $NAMESPACE
            ;;
        "database")
            print_warning "⚠️  Reiniciar la base de datos puede causar pérdida de datos temporales"
            read -p "¿Estás seguro? (y/N): " confirm
            if [[ $confirm =~ ^[Yy]$ ]]; then
                print_message "Reiniciando Base de Datos..."
                kubectl rollout restart deployment/postgres -n $NAMESPACE
                kubectl rollout status deployment/postgres -n $NAMESPACE
            fi
            ;;
        "adminer")
            print_message "Reiniciando Adminer..."
            kubectl rollout restart deployment/adminer -n $NAMESPACE
            kubectl rollout status deployment/adminer -n $NAMESPACE
            ;;
        "dozzle")
            print_message "Reiniciando Dozzle..."
            kubectl rollout restart deployment/dozzle -n $NAMESPACE
            kubectl rollout status deployment/dozzle -n $NAMESPACE
            ;;
        "all")
            print_message "Reiniciando todos los componentes..."
            kubectl rollout restart deployment/frontend -n $NAMESPACE
            kubectl rollout restart deployment/backend -n $NAMESPACE
            kubectl rollout restart deployment/adminer -n $NAMESPACE
            kubectl rollout restart deployment/dozzle -n $NAMESPACE
            
            print_message "Esperando a que los deployments estén listos..."
            kubectl rollout status deployment/frontend -n $NAMESPACE
            kubectl rollout status deployment/backend -n $NAMESPACE
            kubectl rollout status deployment/adminer -n $NAMESPACE
            kubectl rollout status deployment/dozzle -n $NAMESPACE
            ;;
        *)
            print_error "Componente no válido. Opciones: backend, frontend, database, adminer, dozzle, all"
            exit 1
            ;;
    esac
    
    print_message "Componente $component reiniciado ✓"
}

# Función para escalar componentes
scale_component() {
    local component="$1"
    local replicas="$2"
    
    if [ -z "$replicas" ]; then
        print_error "Debes especificar el número de réplicas"
        exit 1
    fi
    
    case $component in
        "backend")
            print_message "Escalando Backend a $replicas réplicas..."
            kubectl scale deployment/backend --replicas=$replicas -n $NAMESPACE
            ;;
        "frontend")
            print_message "Escalando Frontend a $replicas réplicas..."
            kubectl scale deployment/frontend --replicas=$replicas -n $NAMESPACE
            ;;
        *)
            print_error "Componente no válido para escalado. Opciones: backend, frontend"
            exit 1
            ;;
    esac
    
    print_message "Esperando a que el escalado termine..."
    kubectl rollout status deployment/$component -n $NAMESPACE
    print_message "Componente $component escalado a $replicas réplicas ✓"
}

# Función para mostrar ayuda
show_help() {
    echo "Script de monitoreo para la aplicación de autopartes en K3s"
    echo ""
    echo "Uso: $0 COMANDO [OPCIONES]"
    echo ""
    echo "Comandos disponibles:"
    echo "  status                    - Muestra el estado general de la aplicación"
    echo "  logs [COMPONENTE]         - Muestra logs (backend|frontend|database|adminer|dozzle|all)"
    echo "  metrics                   - Muestra métricas de recursos y eventos"
    echo "  connectivity              - Verifica la conectividad de los servicios"
    echo "  restart COMPONENTE        - Reinicia un componente (backend|frontend|database|adminer|dozzle|all)"
    echo "  scale COMPONENTE REPLICAS - Escala un componente (backend|frontend)"
    echo "  help                      - Muestra esta ayuda"
    echo ""
    echo "Ejemplos:"
    echo "  $0 status"
    echo "  $0 logs backend"
    echo "  $0 restart frontend"
    echo "  $0 scale backend 3"
    echo "  $0 connectivity"
}

# Función principal
main() {
    local command="${1:-status}"
    
    # Verificar que kubectl esté disponible
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl no está disponible. Asegúrate de que K3s esté instalado y configurado."
        exit 1
    fi
    
    # Verificar que el namespace exista
    if ! kubectl get namespace $NAMESPACE &> /dev/null; then
        print_error "Namespace '$NAMESPACE' no encontrado. ¿La aplicación está desplegada?"
        exit 1
    fi
    
    case $command in
        "status")
            show_status
            ;;
        "logs")
            show_logs "${2:-all}"
            ;;
        "metrics")
            show_metrics
            ;;
        "connectivity")
            check_connectivity
            ;;
        "restart")
            if [ -z "$2" ]; then
                print_error "Debes especificar qué componente reiniciar"
                show_help
                exit 1
            fi
            restart_component "$2"
            ;;
        "scale")
            if [ -z "$2" ] || [ -z "$3" ]; then
                print_error "Debes especificar el componente y el número de réplicas"
                show_help
                exit 1
            fi
            scale_component "$2" "$3"
            ;;
        "help")
            show_help
            ;;
        *)
            print_error "Comando no válido: $command"
            show_help
            exit 1
            ;;
    esac
}

# Ejecutar función principal
main "$@"