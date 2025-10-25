#!/bin/bash

# Script para desplegar la aplicación de autopartes en K3s
# Autor: Sistema de Autopartes - K3s Deployment
# Fecha: $(date)

set -e

# Colores para output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Variables de configuración
NAMESPACE="autoparts-app"
MANIFESTS_DIR="k3s-manifests"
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
    print_header "Verificando prerrequisitos"
    
    # Verificar que kubectl esté disponible
    if ! command -v kubectl &> /dev/null; then
        print_error "kubectl no está disponible. Asegúrate de que K3s esté instalado y configurado."
        exit 1
    fi
    
    # Verificar conexión al cluster
    if ! kubectl cluster-info &> /dev/null; then
        print_error "No se puede conectar al cluster K3s. Verifica que K3s esté ejecutándose."
        exit 1
    fi
    
    # Verificar que el directorio de manifiestos exista
    if [ ! -d "$PROJECT_ROOT/$MANIFESTS_DIR" ]; then
        print_error "Directorio de manifiestos no encontrado: $PROJECT_ROOT/$MANIFESTS_DIR"
        exit 1
    fi
    
    print_message "Prerrequisitos verificados ✓"
    kubectl cluster-info
}

# Función para crear namespace si no existe
create_namespace() {
    print_header "Configurando namespace"
    
    if kubectl get namespace $NAMESPACE &> /dev/null; then
        print_warning "Namespace '$NAMESPACE' ya existe"
    else
        print_message "Creando namespace '$NAMESPACE'..."
        kubectl apply -f "$PROJECT_ROOT/$MANIFESTS_DIR/namespace.yaml"
    fi
    
    # Establecer namespace como default para esta sesión
    kubectl config set-context --current --namespace=$NAMESPACE
    print_message "Namespace '$NAMESPACE' configurado como default ✓"
}

# Función para aplicar manifiestos en orden
deploy_application() {
    print_header "Desplegando aplicación de autopartes"
    
    cd "$PROJECT_ROOT"
    
    # Orden de despliegue (importante para dependencias)
    local manifests=(
        "namespace.yaml"
        "secrets-configmaps.yaml"
        "postgres-init.yaml"
        "persistent-volumes.yaml"
        "database.yaml"
        "backend.yaml"
        "frontend.yaml"
        "admin-tools.yaml"
        "nodeport-services.yaml"
        "ingress.yaml"
        "hpa.yaml"
        "network-policies.yaml"
    )
    
    for manifest in "${manifests[@]}"; do
        local file_path="$MANIFESTS_DIR/$manifest"
        if [ -f "$file_path" ]; then
            print_message "Aplicando $manifest..."
            kubectl apply -f "$file_path"
            sleep 2
        else
            print_warning "Archivo no encontrado: $file_path"
        fi
    done
    
    print_message "Manifiestos aplicados ✓"
}

# Función para esperar a que los pods estén listos
wait_for_pods() {
    print_header "Esperando a que los pods estén listos"
    
    print_message "Esperando a que la base de datos esté lista..."
    kubectl wait --for=condition=ready pod -l app=postgres --timeout=300s -n $NAMESPACE
    
    print_message "Esperando a que el backend esté listo..."
    kubectl wait --for=condition=ready pod -l app=backend --timeout=300s -n $NAMESPACE
    
    print_message "Esperando a que el frontend esté listo..."
    kubectl wait --for=condition=ready pod -l app=frontend --timeout=300s -n $NAMESPACE
    
    print_message "Esperando a que las herramientas de administración estén listas..."
    kubectl wait --for=condition=ready pod -l app=adminer --timeout=180s -n $NAMESPACE
    kubectl wait --for=condition=ready pod -l app=dozzle --timeout=180s -n $NAMESPACE
    
    print_message "Todos los pods están listos ✓"
}

# Función para verificar el despliegue
verify_deployment() {
    print_header "Verificando despliegue"
    
    print_message "Estado de los pods:"
    kubectl get pods -n $NAMESPACE -o wide
    
    echo ""
    print_message "Estado de los servicios:"
    kubectl get services -n $NAMESPACE
    
    echo ""
    print_message "Estado del ingress:"
    kubectl get ingress -n $NAMESPACE
    
    echo ""
    print_message "Estado de los HPA:"
    kubectl get hpa -n $NAMESPACE
    
    echo ""
    print_message "Uso de recursos:"
    kubectl top pods -n $NAMESPACE 2>/dev/null || print_warning "Metrics server no disponible"
}

# Función para mostrar información de acceso
show_access_info() {
    print_header "Información de acceso a la aplicación"
    
    # Obtener IP del nodo
    NODE_IP=$(kubectl get nodes -o wide --no-headers | awk '{print $6}' | head -1)
    
    echo -e "${GREEN}🎉 Aplicación desplegada exitosamente!${NC}"
    echo ""
    echo -e "${YELLOW}URLs de acceso (NodePort):${NC}"
    echo "• Frontend (Aplicación principal): http://$NODE_IP:30080"
    echo "• Backend API: http://$NODE_IP:30500/api"
    echo "• Documentación API: http://$NODE_IP:30500/api"
    echo "• Adminer (Admin DB): http://$NODE_IP:30808"
    echo "• Dozzle (Logs): http://$NODE_IP:30809"
    echo ""
    echo -e "${YELLOW}URLs de acceso (Ingress - si está configurado):${NC}"
    echo "• Frontend: http://$NODE_IP/ o http://autoparts.local/"
    echo "• Backend API: http://$NODE_IP/api o http://autoparts.local/api"
    echo "• Adminer: http://$NODE_IP/adminer o http://autoparts.local/adminer"
    echo "• Dozzle: http://$NODE_IP/logs o http://autoparts.local/logs"
    echo ""
    echo -e "${YELLOW}Credenciales de la aplicación:${NC}"
    echo "• Usuario: admin@fake.com"
    echo "• Contraseña: 123456"
    echo ""
    echo -e "${YELLOW}Comandos útiles para monitoreo:${NC}"
    echo "• Ver pods: kubectl get pods -n $NAMESPACE"
    echo "• Ver logs del backend: kubectl logs -l app=backend -n $NAMESPACE --tail=50"
    echo "• Ver logs del frontend: kubectl logs -l app=frontend -n $NAMESPACE --tail=50"
    echo "• Escalar backend: kubectl scale deployment/backend --replicas=3 -n $NAMESPACE"
    echo "• Reiniciar backend: kubectl rollout restart deployment/backend -n $NAMESPACE"
    echo ""
    echo -e "${YELLOW}Port forwarding (alternativo):${NC}"
    echo "• Frontend: kubectl port-forward svc/frontend-service 8080:80 -n $NAMESPACE"
    echo "• Backend: kubectl port-forward svc/backend-service 5000:5000 -n $NAMESPACE"
    echo "• Adminer: kubectl port-forward svc/adminer-service 8081:8080 -n $NAMESPACE"
    echo "• Dozzle: kubectl port-forward svc/dozzle-service 8090:8080 -n $NAMESPACE"
}

# Función para configurar port-forwarding automático
setup_port_forwarding() {
    print_header "Configurando port-forwarding"
    
    read -p "¿Deseas configurar port-forwarding automático? (y/N): " setup_pf
    if [[ $setup_pf =~ ^[Yy]$ ]]; then
        print_message "Configurando port-forwarding en segundo plano..."
        
        # Crear script de port-forwarding
        cat << 'EOF' > "$PROJECT_ROOT/scripts/port-forward.sh"
#!/bin/bash
NAMESPACE="autoparts-app"

echo "Iniciando port-forwarding para la aplicación de autopartes..."

# Matar procesos existentes de port-forward
pkill -f "kubectl port-forward" 2>/dev/null || true

# Configurar port-forwarding
kubectl port-forward svc/frontend-service 8080:80 -n $NAMESPACE &
kubectl port-forward svc/backend-service 5000:5000 -n $NAMESPACE &
kubectl port-forward svc/adminer-service 8081:8080 -n $NAMESPACE &
kubectl port-forward svc/dozzle-service 8090:8080 -n $NAMESPACE &

echo "Port-forwarding configurado:"
echo "• Frontend: http://localhost:8080"
echo "• Backend: http://localhost:5000/api"
echo "• Adminer: http://localhost:8081"
echo "• Dozzle: http://localhost:8090"
echo ""
echo "Para detener: pkill -f 'kubectl port-forward'"
EOF
        
        chmod +x "$PROJECT_ROOT/scripts/port-forward.sh"
        
        # Ejecutar port-forwarding
        "$PROJECT_ROOT/scripts/port-forward.sh"
        
        echo ""
        print_message "Port-forwarding configurado ✓"
        echo "• Frontend: http://localhost:8080"
        echo "• Backend: http://localhost:5000/api"
        echo "• Adminer: http://localhost:8081"
        echo "• Dozzle: http://localhost:8090"
    fi
}

# Función para limpiar despliegue
cleanup_deployment() {
    print_header "Limpieza del despliegue"
    
    read -p "¿Estás seguro de que quieres eliminar toda la aplicación? (y/N): " confirm
    if [[ $confirm =~ ^[Yy]$ ]]; then
        print_warning "Eliminando aplicación..."
        
        # Eliminar en orden inverso
        kubectl delete -f "$PROJECT_ROOT/$MANIFESTS_DIR/" --ignore-not-found=true
        kubectl delete namespace $NAMESPACE --ignore-not-found=true
        
        print_message "Aplicación eliminada ✓"
    else
        print_message "Operación cancelada"
    fi
}

# Función principal
main() {
    case "${1:-deploy}" in
        "deploy")
            print_header "Desplegando aplicación de autopartes en K3s"
            check_prerequisites
            create_namespace
            deploy_application
            wait_for_pods
            verify_deployment
            show_access_info
            setup_port_forwarding
            ;;
        "cleanup")
            cleanup_deployment
            ;;
        "verify")
            check_prerequisites
            verify_deployment
            show_access_info
            ;;
        "port-forward")
            setup_port_forwarding
            ;;
        *)
            echo "Uso: $0 [deploy|cleanup|verify|port-forward]"
            echo "  deploy      - Despliega la aplicación (default)"
            echo "  cleanup     - Elimina la aplicación"
            echo "  verify      - Verifica el estado del despliegue"
            echo "  port-forward - Configura port-forwarding"
            exit 1
            ;;
    esac
}

# Ejecutar función principal
main "$@"