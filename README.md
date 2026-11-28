# WalletHub

## 1. Descripción del proyecto

WalletHub es un proyecto que implementa una infraestructura de servicios contenerizados para una aplicación web de gestión de billeteras.

La infraestructura se organiza en tres servicios principales:

- **Frontend:** interfaz web de la aplicación.
- **Backend/API:** procesamiento de solicitudes y comunicación con la base de datos.
- **Base de datos:** almacenamiento de la información mediante SQL Server.

La infraestructura contempla segmentación de redes, resolución DNS interna, balanceo de carga, réplicas, acceso administrativo mediante SSH y monitoreo.

## 2. Tecnologías utilizadas

| Componente | Tecnología |
|---|---|
| Frontend | HTML, CSS, JavaScript y Chart.js |
| Backend | C# / .NET |
| Base de datos | SQL Server |
| Contenedores | Docker |
| Orquestación | Docker Compose o Docker Swarm |
| DNS interno | dnsmasq |
| Balanceador | Por definir |
| Bastion SSH | Por definir |
| Monitoreo | Por definir |

## 3. Arquitectura de red

La infraestructura utiliza como red base privada `192.168.10.0/24`, dividida mediante VLSM en cuatro segmentos.

| Segmento | Subred | Máscara |
|---|---|---|
| Backend | `192.168.10.0/28` | `255.255.255.240` |
| Frontend | `192.168.10.16/28` | `255.255.255.240` |
| Data | `192.168.10.32/29` | `255.255.255.248` |
| Management | `192.168.10.40/29` | `255.255.255.248` |

El diseño detallado de direccionamiento, distribución de direcciones IP, puertos y diagrama de red se encuentra en el documento de Avance 1.

### 3.1. Arquitectura de implementación en Docker

Las redes Docker se organizarán de acuerdo con los cuatro segmentos definidos en el diseño.

| Red Docker | Subred | Servicios conectados |
|---|---|---|
| `frontend_net` | `192.168.10.16/28` | Frontend y balanceador |
| `backend_net` | `192.168.10.0/28` | API, DNS y balanceador |
| `data_net` | `192.168.10.32/29` | SQL Server y API |
| `management_net` | `192.168.10.40/29` | Bastion y monitoreo |

**Conexiones previstas:**

- El balanceador estará conectado a `frontend_net` y `backend_net`.
- La API estará conectada a `backend_net` y `data_net`.
- SQL Server estará conectado únicamente a `data_net`.
- El DNS deberá ser accesible desde las redes de los servicios que necesiten resolver nombres internos.
- El bastion tendrá conexiones administrativas controladas a las redes que requieran administración.
- El monitoreo deberá poder supervisar los servicios correspondientes.

**Consideraciones de implementación:**

1. Las subredes definidas representan el diseño lógico de la infraestructura y deberán configurarse en Docker mediante IPAM.
2. Las réplicas utilizarán los nombres de servicio y mecanismos de descubrimiento de Docker, evitando depender de direcciones IP fijas.
3. La conexión de un contenedor a varias redes no implica que tenga acceso irrestricto a todos los servicios.
4. Se deberán definir y probar las restricciones de comunicación entre segmentos.
5. No se crearán gateways independientes como contenedores, salvo que la implementación requiera expresamente routers o firewalls adicionales. Los gateways de la planificación deberán distinguirse de los gateways virtuales que Docker asigna a sus redes.

### 3.2. Comunicación entre servicios

La siguiente tabla establece las comunicaciones previstas y sus restricciones.

| Origen | Destino | Puerto | Acceso |
|---|---|---|---|
| Internet / usuario | Balanceador | 80, 443 TCP | Permitido |
| Balanceador | Frontend | Puerto web definido | Permitido |
| Balanceador | Backend/API | 8080 TCP | Permitido |
| Frontend | SQL Server | 1433 TCP | No permitido |
| Backend/API | SQL Server | 1433 TCP | Permitido |
| Servicios internos | DNS | 53 UDP/TCP | Permitido |
| Administrador autorizado | Bastion | 22 TCP | Permitido |
| Bastion | Servicios autorizados | 22 TCP | Permitido |
| Servicios supervisados | Monitoreo | Por definir | Permitido |

Las restricciones deberán comprobarse mediante pruebas de conectividad. No será suficiente con que los servicios estén conectados a redes diferentes.

La base de datos no deberá publicar su puerto directamente hacia Internet.

## 4. Acuerdos técnicos

Todos los integrantes deberán utilizar las mismas configuraciones y convenciones para facilitar la integración.

### 4.1. Servicios y puertos

| Elemento | Configuración |
|---|---|
| Repositorio | `github.com/jalveo926/WalletHub` |
| Backend | C# / .NET |
| Frontend | HTML, CSS, JavaScript y Chart.js |
| Base de datos | SQL Server |
| Contenedores | Docker |
| Orquestación | Docker Compose o Swarm |
| DNS interno | dnsmasq |
| API | Puerto interno 8080 (pendiente de confirmar) |
| SQL Server | Puerto interno 1433 |
| DNS | Puerto 53 UDP/TCP |
| SSH | Puerto 22 TCP |
| Monitoreo | Herramienta y puerto por definir |

### 4.2. Convenciones compartidas

Antes de la integración, los integrantes deberán acordar y mantener actualizados:

- Nombres de los servicios Docker.
- Nombres de las redes Docker.
- Puertos internos de cada servicio.
- Variables de entorno necesarias.
- URL de comunicación entre frontend y API.
- Endpoint de salud (`health`) del backend.
- Configuración de conexión entre API y SQL Server.
- Nombres DNS internos.
- Herramienta y configuración de monitoreo.

### 4.3. Réplicas y balanceador

La infraestructura deberá contar con al menos dos réplicas de los servicios Frontend y Backend, de acuerdo con los requisitos del proyecto.

El balanceador deberá distribuir las solicitudes entre las instancias disponibles.

Las réplicas no deberán depender de direcciones IP estáticas. Se utilizarán los mecanismos de descubrimiento y distribución de tráfico disponibles en la solución de orquestación seleccionada.

La configuración final deberá demostrar que las solicitudes pueden ser atendidas por las distintas instancias.

### 4.4. Seguridad y secretos

- No se publicarán contraseñas ni credenciales en el repositorio.
- Los archivos `.env` reales no deberán subirse a GitHub.
- Se mantendrá un archivo `.env.example` con las variables necesarias y valores de ejemplo no sensibles.
- Las llaves SSH privadas deberán mantenerse fuera del repositorio.
- Los secretos se administrarán mediante el mecanismo apropiado de la solución de orquestación.
- SQL Server y los servicios administrativos no deberán exponerse directamente a Internet.

## 5. Distribución de responsabilidades

Cada integrante será responsable de desarrollar, probar y documentar su componente.

| Integrante | Responsabilidad | Resultado esperado |
|---|---|---|
| 1 | Frontend y Dockerfile | Frontend funcionando en un contenedor |
| 2 | Backend, SQL Server y Dockerfile | API conectada correctamente a la base de datos |
| 3 | Redes Docker y DNS | Cuatro redes configuradas y resolución de nombres |
| 4 | Orquestación y balanceador | Servicios integrados, réplicas y balanceo |
| 5 | Bastion SSH y monitoreo | Acceso administrativo seguro y supervisión |

Cada integrante deberá entregar:

1. Código o archivos de configuración de su componente.
2. Instrucciones para ejecutarlo.
3. Pruebas realizadas y resultados.
4. Capturas de evidencia.
5. Documentación de su implementación.

## 6. Estructura del repositorio

La estructura inicial propuesta es:

```text
WalletHub/
├── backend/
│   └── WalletHub/
├── frontend/
├── database/
│   └── scripts/
├── infraestructura/
│   ├── redes/
│   ├── dns/
│   ├── balanceador/
│   ├── bastion/
│   ├── monitoreo/
│   └── stack/
├── documentacion/
├── docker-compose.yml
├── .env.example
└── README.md
```

Los archivos y directorios podrán ajustarse conforme avance la implementación, manteniendo una estructura compartida y organizada.

## 7. Flujo de trabajo con GitHub

Todos los integrantes trabajarán desde sus propias computadoras, utilizando ramas independientes.

### 7.1. Ramas de trabajo

| Integrante | Rama |
|---|---|
| 1 | `feature/frontend` |
| 2 | `feature/backend-db` |
| 3 | `feature/redes-dns` |
| 4 | `feature/orquestacion` |
| 5 | `feature/bastion-monitoring` |

### 7.2. Procedimiento de trabajo

1. Clonar el repositorio en la computadora.
2. Cambiar a la rama asignada.
3. Desarrollar y probar el componente localmente.
4. Guardar los cambios mediante commits.
5. Subir la rama a GitHub.
6. Crear un Pull Request hacia `main`.
7. Revisar e integrar los cambios.

Nadie deberá trabajar directamente sobre `main` ni subir credenciales, archivos `.env` reales o llaves privadas.

### 7.3. Comandos iniciales

```bash
git clone https://github.com/jalveo926/WalletHub.git
cd WalletHub

git switch -c feature/nombre-del-componente
```

Para actualizar la rama propia con los cambios de `main`:

```bash
git fetch origin
git merge origin/main
```

Para subir los cambios:

```bash
git add .
git commit -m "Descripción de los cambios"
git push -u origin feature/nombre-del-componente
```

Después se deberá crear el Pull Request en GitHub.

## 8. Etapas de desarrollo e integración

El desarrollo se realizará progresivamente para evitar que todos los componentes se integren únicamente al final.

### Etapa 1. Preparación y desarrollo individual

- Validar el diseño de red y el diagrama de Packet Tracer.
- Revisar las aplicaciones existentes.
- Preparar los Dockerfiles de frontend y backend.
- Definir la configuración inicial de redes, DNS, bastion y monitoreo.
- Crear las ramas de trabajo.

Los integrantes podrán avanzar en paralelo utilizando configuraciones temporales cuando todavía no estén disponibles los componentes definitivos.

### Etapa 2. Primera integración

- Integrar frontend, backend y base de datos.
- Comprobar la comunicación entre los servicios.
- Configurar las redes Docker.
- Incorporar la resolución DNS interna.

### Etapa 3. Infraestructura y seguridad

- Configurar el bastion SSH.
- Configurar la autenticación mediante llaves.
- Establecer las restricciones de acceso.
- Incorporar la herramienta de monitoreo.
- Comprobar la segmentación de red.

### Etapa 4. Orquestación e integración final

- Configurar Docker Compose o Swarm.
- Incorporar las réplicas de frontend y backend.
- Configurar el balanceador.
- Configurar health checks.
- Implementar los secretos.
- Ejecutar las pruebas de integración.

### Etapa 5. Preparación de la entrega

- Completar la documentación.
- Organizar las evidencias.
- Preparar el manual de despliegue.
- Verificar el repositorio.
- Preparar la demostración final.

## 9. Pruebas de integración

El equipo deberá comprobar los siguientes resultados antes de considerar terminada la implementación.

| Prueba | Resultado esperado |
|---|---|
| Acceso al frontend | La aplicación carga correctamente |
| Frontend/API | El frontend obtiene respuestas de la API |
| API/DB | La API consulta SQL Server |
| Frontend/DB | No existe conexión directa |
| DNS | Los nombres internos resuelven correctamente |
| Réplicas | Se encuentran disponibles al menos dos instancias de cada servicio requerido |
| Balanceador | Distribuye solicitudes entre las instancias |
| SSH | El administrador puede acceder mediante llaves |
| Bastion | El acceso a los destinos está restringido |
| Monitoreo | Se visualizan métricas o tráfico de los servicios |

Los resultados deberán documentarse y acompañarse de capturas de evidencia.

## 10. Documentación y entregables

La documentación del proyecto se mantendrá organizada en el repositorio.

Cada integrante será responsable de documentar su componente. La documentación general deberá incluir:

- Arquitectura de la infraestructura.
- Diagrama de red y direccionamiento.
- Configuración de redes Docker y DNS.
- Configuración del balanceador y las réplicas.
- Configuración del bastion y SSH.
- Configuración del monitoreo.
- Resultados de las pruebas.
- Manual de despliegue y ejecución.

El repositorio deberá contener los archivos de configuración necesarios para reproducir la implementación, sin incluir credenciales sensibles.

---

**Nota:** Este README funciona como guía común de organización e implementación. Las decisiones que todavía aparecen como pendientes deberán acordarse antes de la integración final y actualizarse aquí para que todos trabajen con la misma información.