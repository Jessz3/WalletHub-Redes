# Infraestructura de WalletHub

Esta carpeta contiene la red segmentada, el DNS interno, el bastión SSH y el monitoreo del Avance 2. La capa de infraestructura se integra con el stack de la aplicación de la raíz del repositorio.

## Requisitos en una PC nueva

- Docker Desktop con Docker Compose v2 iniciado.
- Git para clonar el repositorio.
- PowerShell 5.1 o posterior.
- Cliente OpenSSH con `ssh-keygen` (incluido como característica opcional de Windows).
- Al menos 4 GB de memoria asignada a Docker para SQL Server.

## Inicio automatizado

Desde la raíz del repositorio en Windows:

```powershell
powershell -ExecutionPolicy Bypass -File .\infraestructura\iniciar.ps1
```

En Linux o macOS:

```sh
sh infraestructura/iniciar.sh
```

El script crea `.env` desde `.env.example` si no existe, genera una llave Ed25519 local si hace falta, prepara la llave pública autorizada y ejecuta el Compose de aplicación e infraestructura. No copia la llave privada al contenedor ni la incluye en Git. Para acceso remoto, el propietario debe compartir la llave pública con el compañero que administrará esta PC; nunca se comparte la privada.

El primer inicio compila/descarga imágenes. Al terminar:

- Aplicación: `http://localhost:3000`
- Netdata: `http://localhost:19999` (ligado solo a localhost)
- Bastión SSH: `localhost:2222`

## Validación y acceso

```powershell
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml ps
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml logs -f
```

Conexión SSH local:

```powershell
ssh -i .\.secrets\wallethub_bastion -p 2222 wallethub@localhost
```

Con túnel local a la API a través del bastión:

```powershell
ssh -i .\.secrets\wallethub_bastion -p 2222 -L 8080:api.wallethub.internal:8080 wallethub@localhost
```

Con túnel local a SQL Server (requiere un cliente SQL en la PC):

```powershell
ssh -i .\.secrets\wallethub_bastion -p 2222 -L 1433:db.wallethub.internal:1433 wallethub@localhost
```

Al terminar el túnel, conéctese a `localhost:8080` o `localhost,1433` respectivamente. El usuario SSH solo acepta llave pública, no admite contraseña y solo permite forward a API y base de datos. SQL Server y la API no publican puertos al host. La única exposición remota es el puerto SSH 2222; cámbielo con `BASTION_PORT` en `.env` si hace falta.

## Detención

Conserva datos y llaves:

```powershell
powershell -ExecutionPolicy Bypass -File .\infraestructura\detener.ps1
```

Para borrar también volúmenes persistentes (incluye la base de datos), ejecute manualmente:

```powershell
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml down --volumes
```

## Arquitectura y direccionamiento

| Segmento | Subred | Conectados en Avance 2 | Función |
|---|---|---|---|
| Frontend | `192.168.10.16/28` | web (`.18`) | Entrada HTTP de la aplicación |
| Backend | `192.168.10.0/28` | web (`.6`), DNS (`.5`), API (`.8`), bastión (`.7`) | Aplicación y administración |
| Datos | `192.168.10.32/29` | API (`.36`), SQL Server (`.34`), bastión (`.35`) | Persistencia aislada |
| Administración | `192.168.10.40/29` | bastión (`.42`), Netdata (`.43`) | Gestión y monitoreo |

El bastión es multi-homed entre administración, backend y datos. No se conecta a frontend. Las redes Docker segmentan la pertenencia y los servicios no publican puertos innecesarios; dentro de una misma red Docker no hay filtrado por puerto, por lo que el bastión restringe los destinos que acepta para túneles SSH.

## DNS

`dnsmasq` escucha en `192.168.10.5` dentro de `backend_net`. Resuelve `*.wallethub.internal` según [wallethub.hosts](dns/wallethub.hosts) y reenvía consultas al DNS integrado de Docker. Los servicios también pueden usar el descubrimiento DNS de Docker por nombre de servicio (`api`, `database`).

## Monitoreo y evidencia

Netdata está en `management_net`, lee el socket de Docker para inventariar y observar contenedores y presenta métricas en `http://localhost:19999`. La interfaz se liga a loopback para no publicar el panel a la red. Para el anexo del curso, abra el panel, seleccione los contenedores `wallethub-api-1` o `wallethub-web-1` en la vista Docker y capture las métricas de actividad durante solicitudes de la aplicación.

Consulte los detalles de [bastión](bastion/README.md), [monitoreo](monitoreo/README.md) y [DNS/redes](redes/README.md).
