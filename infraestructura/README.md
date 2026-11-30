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

## Problemas comunes de SSH

Si aparece `REMOTE HOST IDENTIFICATION HAS CHANGED`, la PC cliente tiene guardada una huella anterior para `[localhost]:2222`. En una instalación local nueva esto puede pasar porque cada equipo genera su propia llave de host, o si se eliminó el volumen `bastion_host_keys`. Verifique la huella actual en la máquina donde corre Docker:

```powershell
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml exec bastion ssh-keygen -lf /etc/ssh/host_keys/ssh_host_ed25519_key.pub
```

Si se confirma que corresponde al bastión de WalletHub, borre solo la entrada antigua en la PC cliente y vuelva a conectarse:

```powershell
ssh-keygen -R "[localhost]:2222"
ssh -i .\.secrets\wallethub_bastion -p 2222 wallethub@localhost
```

Al reconectar, compare la huella que muestra SSH con la del comando de verificación antes de aceptar.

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

Netdata está en `management_net`, lee el socket Docker y muestra métricas de contenedores en `http://localhost:19999`, ligado a loopback. Docker Desktop puede no exponer los contadores de red por servicio a Netdata; use la captura TCP documentada abajo como evidencia de tráfico.

### Capturar tráfico de la API con tcpdump

En una ventana de CMD, inicie la captura. El contenedor temporal comparte la interfaz de red de la API y observa TCP al puerto 8080:

```cmd
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml --profile capture run --rm capture -i any -nn -tttt "tcp port 8080"
```

Deje esa ventana abierta. En una segunda ventana de CMD genere tráfico por el frontend hacia la API:

```cmd
for /L %i in (1,1,20) do @curl -s -o NUL http://localhost:3000/api/Login
```

La API responderá `405 Method Not Allowed` a ese GET, lo cual es normal: el controlador de login acepta POST y cada solicitud llega igualmente al puerto 8080. En la primera ventana deben aparecer paquetes con direcciones origen/destino y `8080`. Capture esa terminal durante la actividad para el anexo.

Detenga la captura con `Ctrl+C`. El servicio es temporal, usa `--rm` y no queda corriendo ni publica puertos.

Consulte los detalles de [bastión](bastion/README.md), [monitoreo](monitoreo/README.md) y [DNS/redes](redes/README.md).
