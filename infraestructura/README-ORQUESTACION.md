# WalletHub – Documentación de Orquestación con Docker Swarm

## 1. Objetivo

Este documento describe la infraestructura de orquestación implementada para WalletHub, incluyendo Docker Swarm, balanceo de carga, escalabilidad de servicios, segmentación de redes, gestión de secretos, Portainer y Netdata.

También explica cómo los integrantes del equipo pueden obtener los archivos de configuración y preparar su propio entorno para ejecutar la infraestructura.

## 2. ¿Cómo pueden acceder los demás integrantes?

La configuración se encuentra en la rama:

`feature/orquestacion`

Repositorio:

`https://github.com/Jessz3/WalletHub-Redes`

Para obtener los archivos de esta rama, cada integrante debe ejecutar:

```bash
git clone https://github.com/Jessz3/WalletHub-Redes.git
cd WalletHub-Redes
git fetch origin
git checkout feature/orquestacion
git pull origin feature/orquestacion
```

Si ya tienen el repositorio clonado, no necesitan clonarlo nuevamente. Pueden cambiar de rama y actualizarla:

```bash
git fetch origin
git checkout feature/orquestacion
git pull origin feature/orquestacion
```

### Importante: tener la rama no significa tener la infraestructura ejecutándose

Git comparte los archivos del proyecto, pero no transfiere automáticamente:

- Los contenedores que están ejecutándose en Docker Desktop.
- Las imágenes construidas localmente.
- Los secretos almacenados en Docker Swarm.
- Los volúmenes y los datos de SQL Server.
- La configuración interna del entorno Docker de otro integrante.

Por tanto, cada integrante que quiera ejecutar la infraestructura en su computadora debe preparar su propio entorno.

## 3. Requisitos previos

Cada integrante que vaya a ejecutar el despliegue necesita:

- Windows, Linux o un entorno compatible con Docker.
- Docker Desktop instalado y funcionando, o Docker Engine compatible.
- Docker Swarm habilitado.
- Git instalado.
- Recursos suficientes de memoria y CPU.
- Acceso a las imágenes necesarias o capacidad para construirlas localmente.

Para comprobar Docker:

```powershell
docker version
docker info
docker node ls
```

El último comando requiere que Swarm esté inicializado.

Si el equipo todavía no tiene Swarm habilitado, puede inicializarlo con:

```powershell
docker swarm init
```

No se debe ejecutar nuevamente si Swarm ya está activo.

## 4. Arquitectura implementada

La infraestructura utiliza Docker Swarm para administrar los servicios de WalletHub.

### Servicios desplegados

| Servicio | Réplicas | Función |
|---|---:|---|
| API | 2 | Procesamiento de solicitudes del backend |
| Web | 2 | Interfaz web de WalletHub |
| Balanceador | 1 | Distribución de solicitudes entre frontend y API |
| Database | 1 | Almacenamiento en SQL Server |
| Bastion | 1 | Acceso administrativo mediante SSH |
| Monitor | 1 | Monitoreo con Netdata |

Las réplicas permiten distribuir solicitudes entre varias instancias de los servicios.

El balanceador Nginx funciona como punto de entrada de la aplicación y dirige el tráfico hacia el frontend o el backend según la ruta solicitada.

### Flujo general de comunicación

1. El usuario accede a WalletHub mediante el puerto 80.
2. El balanceador Nginx recibe la solicitud.
3. Las solicitudes generales se dirigen al frontend.
4. Las rutas `/api/` y `/swagger/` se dirigen al backend.
5. El backend se comunica con SQL Server mediante la red de datos.

La configuración de Swagger depende del entorno de ejecución. En Production puede devolver 404 porque la aplicación no habilita Swagger en ese entorno.

## 5. Redes segmentadas

Se configuraron cuatro redes overlay de Docker Swarm, utilizando como base `192.168.10.0/24`.

| Red | Subred | Gateway | Uso |
|---|---|---|---|
| Backend | 192.168.10.0/28 | 192.168.10.1 | Comunicación del backend |
| Frontend | 192.168.10.16/28 | 192.168.10.17 | Acceso a la interfaz web |
| Data | 192.168.10.32/29 | 192.168.10.33 | Comunicación con la base de datos |
| Management | 192.168.10.40/29 | 192.168.10.41 | Administración y monitoreo |

Las redes Backend y Data se configuraron como internas.

Las redes Frontend y Management permiten la comunicación externa que necesitan sus respectivos servicios.

Los servicios utilizan el DNS interno de Docker Swarm para localizarse. No es necesario configurar direcciones IP estáticas para cada réplica.

## 6. Balanceador y escalabilidad

El balanceador utiliza Nginx.

Sus principales responsabilidades son:

- Recibir las solicitudes HTTP.
- Distribuir las solicitudes entre las réplicas del frontend.
- Enviar las rutas de API al backend.
- Utilizar el DNS interno de Swarm para localizar las tareas disponibles.

La configuración se encuentra en:

`infraestructura/balanceador/nginx.conf`

Se configuraron dos réplicas para cada uno de estos servicios:

- `wallethub_web`
- `wallethub_api`

### Prueba realizada

Se enviaron diez solicitudes consecutivas al balanceador.

Se observaron dos identificadores de contenedor diferentes en la cabecera `X-Served-By`, alternándose entre las solicitudes.

Esto permitió comprobar que el balanceador estaba distribuyendo las solicitudes entre las dos réplicas del frontend.

## 7. Docker Secrets

Se configuró Docker Secrets para evitar almacenar directamente las credenciales sensibles dentro de los archivos de configuración o imágenes.

Secretos utilizados:

- `wallethub_db_password_v2`
- `wallethub_jwt_key_v2`
- `wallethub_bastion_authorized_keys_v1`

Los secretos se consumen dentro de los contenedores mediante archivos montados en `/run/secrets/`.

Los archivos locales que contienen las claves y credenciales no deben subirse al repositorio.

**Cada integrante que despliegue la infraestructura debe crear sus propios secretos en su entorno.** Los nombres deben coincidir con los declarados en el archivo `stack.yml`.

Ejemplo de creación:

```powershell
docker secret create wallethub_db_password_v2 .secrets/db_password.txt
docker secret create wallethub_jwt_key_v2 .secrets/jwt_key.txt
docker secret create wallethub_bastion_authorized_keys_v1 .secrets/authorized_keys
```

Los archivos de ejemplo deben existir localmente y contener valores válidos. No se deben compartir credenciales reales por Git ni por mensajes públicos.

La contraseña de SQL Server debe ser coherente con la configuración de la base de datos. Si se utiliza una base de datos ya inicializada, no se debe cambiar la contraseña sin realizar también la correspondiente actualización en SQL Server.

## 8. Imágenes y volúmenes

Las imágenes personalizadas utilizadas por el stack son:

- `wallethub-api:swarm-secrets`
- `wallethub-web:swarm`
- `wallethub-balanceador:swarm`
- `wallethub-database:swarm-secrets`
- `wallethub-bastion:swarm`

Netdata y Portainer utilizan imágenes de sus respectivos proyectos.

Las imágenes personalizadas se construyeron localmente para el entorno de Swarm. Por eso, un integrante que despliegue desde otra computadora debe construirlas utilizando los Dockerfiles y contextos declarados en la configuración del proyecto, o disponer de un registro de imágenes al que pueda acceder.

Los volúmenes mantienen datos y configuraciones persistentes, por ejemplo:

- Datos de SQL Server.
- Claves de acceso del Bastion.
- Datos de Netdata.
- Información de Portainer.

Los volúmenes de una computadora no se transfieren a otra mediante Git. Cada entorno necesita sus propios volúmenes o una restauración de la base de datos desde un respaldo.

No se deben eliminar los volúmenes durante un apagado normal del entorno.

## 9. Despliegue del stack

Archivo principal:

`infraestructura/stack/stack.yml`

Antes de desplegar, cada integrante debe verificar:

1. Docker Swarm activo.
2. Imágenes personalizadas construidas.
3. Redes externas creadas con los nombres y subredes esperados.
4. Secretos creados con los nombres requeridos.
5. Volúmenes externos existentes, cuando correspondan.
6. Configuración de la base de datos y migraciones preparada.

Para revisar la configuración:

```powershell
docker stack config -c infraestructura/stack/stack.yml
```

Una vez preparados los requisitos:

```powershell
docker stack deploy -c infraestructura/stack/stack.yml wallethub
```

Para comprobar el despliegue:

```powershell
docker stack services wallethub
docker stack ps wallethub
```

El despliegue inicial de un entorno nuevo también requiere preparar la base de datos y ejecutar las migraciones correspondientes. No se debe asumir que los datos de la computadora de otro integrante aparecerán automáticamente.

## 10. Portainer

Portainer permite administrar visualmente los recursos de Docker Swarm.

Archivo:

`infraestructura/portainer/portainer-agent-stack.yml`

Se despliega por separado del stack de WalletHub:

```powershell
docker stack deploy -c infraestructura/portainer/portainer-agent-stack.yml portainer
```

Acceso:

`https://localhost:9443`

Desde Portainer se pueden consultar:

- Stacks.
- Services.
- Containers.
- Networks.
- Volumes.
- Logs.
- Estado de las réplicas.

El primer acceso requiere configurar el usuario administrador de Portainer.

El acceso utiliza un certificado autofirmado en el entorno local.

## 11. Netdata

Netdata se utiliza para observar el estado y consumo de recursos del entorno.

Acceso:

`http://localhost:19999`

Permite consultar métricas como:

- Uso de CPU.
- Memoria.
- Actividad del sistema.
- Consumo de recursos.
- Información de los contenedores.

## 12. Puertos publicados

| Puerto | Servicio | Acceso |
|---:|---|---|
| 80 | Balanceador / WalletHub | HTTP |
| 9443 | Portainer | HTTPS |
| 19999 | Netdata | HTTP |
| 2222 | Bastion | SSH |

SQL Server no se publica directamente hacia el host; su comunicación se realiza a través de la red interna de datos.

Los puertos administrativos deben mantenerse restringidos a los equipos y redes autorizados. No se recomienda exponer Portainer, Netdata o SSH directamente a Internet.

## 13. Acceso a la aplicación

Una vez que el stack está desplegado correctamente:

- WalletHub: `http://localhost`
- Portainer: `https://localhost:9443`
- Netdata: `http://localhost:19999`

El acceso principal a WalletHub se realiza mediante el balanceador, no directamente desde cada réplica.

En Docker Swarm los puertos pueden publicarse a nivel de servicio. Por eso, Docker Desktop no necesariamente muestra el enlace de acceso en cada contenedor individual, como ocurría con la configuración anterior de Docker Compose.

## 14. Comprobaciones operativas

Para consultar el estado general:

```powershell
docker info
docker node ls
docker stack services wallethub
docker stack services portainer
```

Para comprobar las réplicas:

```powershell
docker service ps wallethub_web
docker service ps wallethub_api
docker service ps wallethub_balanceador
```

Para revisar los logs:

```powershell
docker service logs wallethub_balanceador
docker service logs wallethub_web
docker service logs wallethub_api
docker service logs wallethub_database
```

Para comprobar el acceso a la aplicación:

```powershell
curl.exe -I http://localhost/
curl.exe -I http://localhost/healthz
```

Se espera que las solicitudes válidas respondan con HTTP 200.

## 15. Limitación del entorno actual

La implementación actual se ejecuta en un único nodo Docker Swarm:

`docker-desktop`

Por tanto, se ha demostrado:

- Orquestación mediante Docker Swarm.
- Escalabilidad de los servicios.
- Ejecución de dos réplicas del frontend.
- Ejecución de dos réplicas del backend.
- Distribución de solicitudes mediante Nginx.
- Segmentación de redes.
- Gestión de secretos.
- Administración y monitoreo.

Sin embargo, las réplicas se ejecutan sobre el mismo nodo físico. Esto no representa alta disponibilidad entre servidores independientes ni garantiza continuidad ante la caída del equipo anfitrión.

## 16. Historial de implementación

La configuración principal de orquestación se registró en Git mediante commits separados:

- `8c845ff` – Despliegue de WalletHub con Swarm, secrets y balanceador.
- `db9285f` – Incorporación del stack de administración de Portainer.

Rama de trabajo:

`feature/orquestacion`

El árbol de trabajo quedó limpio después de registrar la configuración de Portainer.

---

## 17. Conclusión

La infraestructura de WalletHub fue adaptada para utilizar Docker Swarm como plataforma de orquestación. Se incorporaron réplicas para frontend y backend, un balanceador Nginx, redes overlay segmentadas, secretos para credenciales y servicios de administración y monitoreo mediante Portainer y Netdata.

La implementación permite administrar los servicios desde un stack, consultar su estado, distribuir solicitudes y mantener separados los componentes de la arquitectura.

Para ejecutar la solución en otra computadora es necesario preparar su propio entorno Docker, construir o descargar las imágenes, crear los secretos y redes requeridos y desplegar los stacks. La rama de Git proporciona la configuración y el código, pero no transfiere el estado de ejecución ni los datos locales de Docker.