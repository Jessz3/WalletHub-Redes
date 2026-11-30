# WalletHub

Aplicación web de gestión de billeteras. El entorno Docker levanta el frontend, la API .NET, SQL Server y DNS interno con un solo comando y cuatro redes Docker segmentadas.

## Requisitos

- Docker Desktop actualizado con Docker Compose v2.
- Al menos 4 GB de memoria asignada a Docker para SQL Server.
- Puertos `3000` y las subredes `192.168.10.0/24` disponibles en el equipo.

## Inicio rápido

Desde la raíz del repositorio:

1. Copie la plantilla de variables:

   ```powershell
   Copy-Item .env.example .env
   ```

2. Inicie todos los contenedores, construyendo las imágenes:

   ```powershell
   docker compose up --build -d
   ```

3. Compruebe el estado:

   ```powershell
   docker compose ps
   ```

4. Abra [http://localhost:3000](http://localhost:3000).

Para iniciar también el bastión SSH y Netdata del Avance 2 con un único comando, consulte [infraestructura/README.md](infraestructura/README.md).

La primera ejecución descarga imágenes y compila el backend, por lo que puede tardar varios minutos. La API aplica las migraciones de Entity Framework al iniciar. SQL Server conserva sus datos en el volumen `sqlserver_data`.

## Variables de entorno

| Variable | Uso | Valor de plantilla |
|---|---|---|
| `WEB_PORT` | Puerto publicado para la web | `3000` |
| `DB_PASSWORD` | Contraseña del usuario `sa` de SQL Server; mínimo 8 caracteres y al menos 3 de estos grupos: mayúsculas, minúsculas, números y símbolos | `WalletHub_Local_2026!` |
| `JWT_KEY` | Clave de firma de los tokens JWT (mínimo 32 caracteres) | Clave de desarrollo de `.env.example` |
| `DNS_IMAGE` | Nombre de la imagen del DNS | `wallethub-dns:1.0` |

Los valores de `.env.example` sirven para desarrollo local. Cambie `DB_PASSWORD` y `JWT_KEY` por valores propios antes de compartir o desplegar el entorno. No suba `.env` al repositorio.

## Servicios y redes

| Servicio Compose | Función | Red(es) | Publicación al equipo |
|---|---|---|---|
| `web` | Nginx sirve el frontend y enruta `/api` y `/swagger` a la API | `frontend_net`, `backend_net` | `3000:80` |
| `api` | API ASP.NET Core, escucha en `8080` | `backend_net`, `data_net` | Solo dentro de Docker |
| `database` | SQL Server 2022 Express | `data_net` | Ninguna |
| `dns` | DNS interno `dnsmasq` | `backend_net` | Ninguna |

Las redes mantienen las subredes del diseño:

| Red | Subred | Servicios |
|---|---|---|
| `frontend_net` | `192.168.10.16/28` | Nginx (`.18`) |
| `backend_net` | `192.168.10.0/28` | Nginx (`.6`), DNS (`.5`), API |
| `data_net` | `192.168.10.32/29` | API, SQL Server (`.34`) |
| `management_net` | `192.168.10.40/29` | Reservada para los componentes de administración aún no incluidos |

SQL Server no publica `1433` al host y no comparte red con el frontend. El acceso a la base de datos ocurre desde la API a través de `data_net`. Docker Compose crea estas redes y aplica las IP reservadas al arrancar.

## Operación

Ver logs:

```powershell
docker compose logs -f
docker compose logs -f api
```

Detener los contenedores conservando la base de datos:

```powershell
docker compose down
```

Borrar también la base de datos local (acción irreversible):

```powershell
docker compose down --volumes
```

Reconstruir después de cambios en el código:

```powershell
docker compose up --build -d
```

Si el puerto `3000` está ocupado, cambie `WEB_PORT` en `.env` y vuelva a ejecutar Compose. Si la subred entra en conflicto con otra red Docker o VPN de su equipo, ajuste las subredes y las IP fijas en `docker-compose.yml` y `infraestructura/dns/wallethub.hosts` de forma coordinada.

## Estructura

- `frontend/`: páginas estáticas, recursos y configuración Nginx.
- `backend/WalletHub/WalletHub/`: API ASP.NET Core y migraciones.
- `infraestructura/dns/`: imagen y registros DNS internos.
- `infraestructura/redes/`: configuración anterior y utilidades de pruebas de red.
