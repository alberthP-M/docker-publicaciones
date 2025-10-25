# Containerización y Orquestación de Contenedores con K3s

## 1. Descripción de la aplicación

La aplicación es una plataforma interna diseñada para la gestión y venta de autopartes exclusivamente para empleados. Los usuarios deben registrarse e iniciar sesión para acceder a la sección de publicaciones, donde pueden crear, editar y gestionar anuncios de autopartes disponibles para la venta.

La plataforma permite a los empleados administrar sus cuentas, buscar autopartes específicas, y realizar ventas internas de forma eficiente.

En resumen, la aplicación combina la funcionalidad de una red de publicaciones interna con herramientas de comercio seguro de autopartes, optimizando la comunicación y gestión de ventas dentro de la empresa.

## 2. Arquitectura general

La aplicación está diseñada con una arquitectura modular que garantiza escalabilidad, seguridad y facilidad de mantenimiento. Sus componentes principales son:

- **Frontend**: Implementado con Vue para una experiencia interactiva y responsiva.
- **Backend**: API central que maneja la lógica de negocio, autenticación, autorización y gestión de publicaciones, realizado con NestJS.
- **Base de Datos**: PostgreSQL relacional para almacenamiento persistente.
- **Adminer**: Herramienta de administración ligera para gestionar la base de datos.
- **Dozzle**: Visualización en tiempo real de los logs generados por la aplicación.

### Arquitectura de K3s

```
┌─────────────────────────────────────────────────────────────┐
│                     K3s Cluster                            │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐        │
│  │  Frontend   │  │   Backend   │  │  PostgreSQL │        │
│  │   (Vue.js)  │  │  (NestJS)   │  │ (Database)  │        │
│  │             │  │             │  │             │        │
│  └─────────────┘  └─────────────┘  └─────────────┘        │
├─────────────────────────────────────────────────────────────┤
│  ┌─────────────┐  ┌─────────────┐                          │
│  │   Adminer   │  │   Dozzle    │                          │
│  │ (DB Admin)  │  │ (Log Viewer)│                          │
│  └─────────────┘  └─────────────┘                          │
├─────────────────────────────────────────────────────────────┤
│                  Traefik Ingress                           │
├─────────────────────────────────────────────────────────────┤
│              Local Path Storage                             │
└─────────────────────────────────────────────────────────────┘
```

## 3. Repositorios y recursos

### Repositorios principales:

- **Archivos de despliegue**: [https://github.com/RMP11/docker-rmp](https://github.com/RMP11/docker-rmp)
- **Backend** (rama develop): [https://github.com/RMP11/publicaciones.backend](https://github.com/RMP11/publicaciones.backend)
- **Frontend** (rama develop): [https://github.com/RMP11/publicaciones.frontend](https://github.com/RMP11/publicaciones.frontend)

### Imágenes Docker Hub:

- **Frontend**: `rmp11/publicaciones.frontend:1.0`
- **Backend**: `rmp11/publicaciones.backend:1.0`

### Credenciales de acceso:

- **Usuario**: `admin@fake.com`
- **Contraseña**: `123456`

## 4. Instalación y configuración de K3s

### 4.1 Prerrequisitos

- Sistema Linux (Ubuntu, CentOS, RHEL, etc.) o macOS
- Al menos 2GB de RAM disponible
- Acceso sudo/root para la instalación
- Conexión a internet para descarga de imágenes

### 4.2 Instalación automática de K3s

```bash
# Clonar el repositorio
git clone https://github.com/RMP11/docker-rmp
cd docker-rmp

# Ejecutar script de instalación automática
chmod +x scripts/install-k3s.sh
./scripts/install-k3s.sh
```

### 4.3 Instalación manual de K3s

```bash
# Instalar K3s
curl -sfL https://get.k3s.io | sh -

# Verificar la instalación
sudo k3s kubectl get nodes

# Configurar kubectl para el usuario actual
mkdir -p ~/.kube
sudo cp /etc/rancher/k3s/k3s.yaml ~/.kube/config
sudo chown $USER:$USER ~/.kube/config
export KUBECONFIG=~/.kube/config

# Agregar la variable de entorno permanentemente
echo 'export KUBECONFIG=~/.kube/config' >> ~/.bashrc
source ~/.bashrc

# Verificar configuración
kubectl get nodes
```

### 4.4 Verificación de la instalación

```bash
# Verificar estado del servicio
sudo systemctl status k3s

# Verificar pods del sistema
kubectl get pods -n kube-system

# Verificar que Traefik esté funcionando
kubectl get pods -n kube-system -l app.kubernetes.io/name=traefik
```

## 5. Despliegue de la aplicación

### 5.1 Despliegue automático

```bash
# Ejecutar script de despliegue
chmod +x scripts/deploy-to-k3s.sh
./scripts/deploy-to-k3s.sh
```

### 5.2 Despliegue manual

```bash
# Aplicar manifiestos en orden
kubectl apply -f k3s-manifests/namespace.yaml
kubectl apply -f k3s-manifests/secrets-configmaps.yaml
kubectl apply -f k3s-manifests/postgres-init.yaml
kubectl apply -f k3s-manifests/persistent-volumes.yaml
kubectl apply -f k3s-manifests/database.yaml
kubectl apply -f k3s-manifests/backend.yaml
kubectl apply -f k3s-manifests/frontend.yaml
kubectl apply -f k3s-manifests/admin-tools.yaml
kubectl apply -f k3s-manifests/nodeport-services.yaml
kubectl apply -f k3s-manifests/ingress.yaml
kubectl apply -f k3s-manifests/hpa.yaml

# Verificar el despliegue
kubectl get all -n autoparts-app
```

### 5.3 Esperar a que los pods estén listos

```bash
# Esperar a que todos los pods estén listos
kubectl wait --for=condition=ready pod -l app=postgres --timeout=300s -n autoparts-app
kubectl wait --for=condition=ready pod -l app=backend --timeout=300s -n autoparts-app
kubectl wait --for=condition=ready pod -l app=frontend --timeout=300s -n autoparts-app
kubectl wait --for=condition=ready pod -l app=adminer --timeout=180s -n autoparts-app
kubectl wait --for=condition=ready pod -l app=dozzle --timeout=180s -n autoparts-app
```

## 6. Acceso a la aplicación

### 6.1 URLs de acceso (NodePort)

Obtener la IP del nodo:

```bash
NODE_IP=$(kubectl get nodes -o wide --no-headers | awk '{print $6}' | head -1)
echo "IP del nodo K3s: $NODE_IP"
```

URLs disponibles:

- **Frontend**: `http://$NODE_IP:30080`
- **Backend API**: `http://$NODE_IP:30500/api`
- **Documentación API**: `http://$NODE_IP:30500/api`
- **Adminer**: `http://$NODE_IP:30808`
- **Dozzle**: `http://$NODE_IP:30809`

### 6.2 Acceso mediante Ingress

Si tienes configurado un DNS local o `/etc/hosts`:

- **Frontend**: `http://autoparts.local/`
- **Backend API**: `http://autoparts.local/api`
- **Adminer**: `http://autoparts.local/adminer`
- **Dozzle**: `http://autoparts.local/logs`

### 6.3 Port-forwarding (desarrollo)

```bash
# Configurar port-forwarding automático
./scripts/deploy-to-k3s.sh port-forward

# O manualmente:
kubectl port-forward svc/frontend-service 8080:80 -n autoparts-app &
kubectl port-forward svc/backend-service 5000:5000 -n autoparts-app &
kubectl port-forward svc/adminer-service 8081:8080 -n autoparts-app &
kubectl port-forward svc/dozzle-service 8090:8080 -n autoparts-app &
```

URLs con port-forwarding:

- **Frontend**: `http://localhost:8080`
- **Backend**: `http://localhost:5000/api`
- **Adminer**: `http://localhost:8081`
- **Dozzle**: `http://localhost:8090`

## 7. Monitoreo y administración

### 7.1 Script de monitoreo

```bash
# Hacer ejecutable el script de monitoreo
chmod +x scripts/monitor-k3s.sh

# Ver estado general
./scripts/monitor-k3s.sh status

# Ver logs en tiempo real
./scripts/monitor-k3s.sh logs backend
./scripts/monitor-k3s.sh logs frontend

# Ver métricas
./scripts/monitor-k3s.sh metrics

# Verificar conectividad
./scripts/monitor-k3s.sh connectivity
```

### 7.2 Comandos útiles de administración

```bash
# Ver estado de pods
kubectl get pods -n autoparts-app

# Ver logs
kubectl logs -l app=backend -n autoparts-app --tail=50
kubectl logs -l app=frontend -n autoparts-app --tail=50

# Reiniciar servicios
kubectl rollout restart deployment/backend -n autoparts-app
kubectl rollout restart deployment/frontend -n autoparts-app

# Escalar servicios
kubectl scale deployment/backend --replicas=3 -n autoparts-app
kubectl scale deployment/frontend --replicas=3 -n autoparts-app

# Ver uso de recursos
kubectl top pods -n autoparts-app
kubectl top nodes

# Ver eventos
kubectl get events -n autoparts-app --sort-by='.lastTimestamp'
```

### 7.3 Comandos de K3s

```bash
# Estado del servicio K3s
sudo systemctl status k3s

# Logs del sistema K3s
sudo journalctl -u k3s -f

# Reiniciar K3s
sudo systemctl restart k3s

# Detener K3s
sudo systemctl stop k3s

# Iniciar K3s
sudo systemctl start k3s
```

## 8. Escalabilidad y rendimiento

### 8.1 Horizontal Pod Autoscaler (HPA)

La aplicación incluye configuración de HPA para escalado automático:

```bash
# Ver estado del HPA
kubectl get hpa -n autoparts-app

# Detalles del HPA
kubectl describe hpa backend-hpa -n autoparts-app
kubectl describe hpa frontend-hpa -n autoparts-app
```

### 8.2 Escalado manual

```bash
# Escalar backend (2-10 réplicas)
kubectl scale deployment/backend --replicas=5 -n autoparts-app

# Escalar frontend (2-5 réplicas)
kubectl scale deployment/frontend --replicas=3 -n autoparts-app

# Verificar escalado
kubectl get pods -n autoparts-app
```

## 9. Seguridad

### 9.1 Network Policies

La aplicación incluye políticas de red para seguridad:

```bash
# Ver políticas de red
kubectl get networkpolicies -n autoparts-app

# Detalles de las políticas
kubectl describe networkpolicy -n autoparts-app
```

### 9.2 Secrets y ConfigMaps

```bash
# Ver secrets
kubectl get secrets -n autoparts-app

# Ver configmaps
kubectl get configmaps -n autoparts-app
```

## 10. Almacenamiento persistente

```bash
# Ver volúmenes persistentes
kubectl get pv,pvc -n autoparts-app

# Detalles del almacenamiento
kubectl describe pvc postgres-pvc -n autoparts-app
```

## 11. Ventajas de K3s

K3s ofrece múltiples ventajas como plataforma de orquestación:

| Característica        | Beneficio                                 |
| --------------------- | ----------------------------------------- |
| **Ligero**            | Solo 512MB RAM requerido                  |
| **Fácil instalación** | Un solo comando de instalación            |
| **Persistencia**      | Almacenamiento nativo del sistema         |
| **Alto rendimiento**  | Optimizado para producción                |
| **Ingress incluido**  | Traefik preconfigurado                    |
| **Escalable**         | Soporte multi-nodo automático             |
| **Empresarial**       | Características de producción integradas  |
| **Certificado**       | Certificaciones de seguridad y compliance |

## 12. Solución de problemas

### 12.1 Problemas comunes

```bash
# Verificar que K3s esté ejecutándose
sudo systemctl status k3s

# Verificar conectividad del cluster
kubectl cluster-info

# Verificar DNS interno
kubectl run test-pod --image=busybox --rm -it -- nslookup kubernetes.default

# Verificar logs del sistema
sudo journalctl -u k3s -f
```

### 12.2 Reinicio completo

```bash
# Reiniciar todos los componentes
./scripts/monitor-k3s.sh restart all

# O reiniciar K3s completo
sudo systemctl restart k3s
kubectl delete pods --all -n autoparts-app
```

### 12.3 Limpieza completa

```bash
# Eliminar la aplicación
./scripts/deploy-to-k3s.sh cleanup

# Desinstalar K3s (si es necesario)
sudo /usr/local/bin/k3s-uninstall.sh
```

## 13. Próximos pasos y mejoras

### 13.1 Mejoras sugeridas

1. **Monitoreo avanzado**: Integrar Prometheus y Grafana
2. **Logs centralizados**: Configurar ELK stack o Loki
3. **Backup automatizado**: Implementar backup de base de datos
4. **CI/CD**: Configurar pipelines de despliegue automático
5. **SSL/TLS**: Configurar certificados automáticos con cert-manager

### 13.2 Configuración de producción

```bash
# Instalar metrics server para HPA
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Configurar backup de base de datos
kubectl create cronjob postgres-backup --image=postgres:15 --schedule="0 2 * * *" \
  --restart=OnFailure -- pg_dump -h postgres-service -U postgres app_db
```

## 14. Soporte y documentación adicional

- [Documentación oficial de K3s](https://docs.k3s.io/)
- [Kubectl Reference](https://kubernetes.io/docs/reference/kubectl/)
- [Kubernetes Concepts](https://kubernetes.io/docs/concepts/)

---

**Nota**: Este proyecto demuestra una implementación completa de containerización y orquestación con K3s, proporcionando un entorno robusto con características empresariales y alta eficiencia de recursos.
