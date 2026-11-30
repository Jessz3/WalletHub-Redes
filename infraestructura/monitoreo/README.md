# Monitoreo

Netdata se ejecuta como servicio `monitor` usando la imagen `netdata/netdata:stable`. Recibe acceso de solo lectura al socket Docker para recopilar métricas de los contenedores y consulta métricas del host mediante `/proc` y `/sys`. El panel se publica en `127.0.0.1:19999`, por lo que no queda expuesto a otros equipos.

## Uso y evidencia

1. Inicie el entorno con `infraestructura/iniciar.ps1`.
2. Abra [http://localhost:19999](http://localhost:19999).
3. En la vista Docker, seleccione `wallethub-api-1` o `wallethub-web-1`.
4. Genere actividad visitando la web o iniciando sesión y observe las métricas del contenedor.
5. Capture la pantalla del panel con el contenedor seleccionado y actividad visible para adjuntarla al avance.

Ver logs del recolector:

```powershell
docker compose -f docker-compose.yml -f infraestructura/compose.avance2.yml logs -f monitor
```

Netdata requiere acceso de lectura al socket Docker; trate el panel como herramienta administrativa y no cambie el binding de loopback sin protegerlo con autenticación y TLS.
