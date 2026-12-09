# Courier Tracking — interfaz web

Frontend y backend sencillos para el repositorio `grupo3-courier-bdd`. La aplicación consulta el procedimiento real `dbo.sp_ConsultarTrazabilidad` de SQL Server; no utiliza datos simulados.

## Requisitos
- Node.js 18 o superior.
- El laboratorio Docker del repositorio original levantado.
- Los tres nodos activos para que la consulta global pueda recuperar eventos de todos ellos.
- Haber ejecutado en Quito la parte del script que crea las vistas globales y `dbo.sp_ConsultarTrazabilidad`.

## Instalación
1. Descomprime esta carpeta.
2. Abre una terminal dentro de ella.
3. Ejecuta `npm install`.
4. Copia `.env.example` como `.env`.
5. Abre `.env` y configura usuario, contraseña y puerto de SQL Server. Para el contenedor Quito del laboratorio, el puerto publicado es `14331`.
6. Ejecuta `npm start`.
7. Abre `http://localhost:3000`.

En Windows PowerShell puedes copiar el archivo así:
```powershell
Copy-Item .env.example .env
```

## Pruebas
Prueba los números de guía que vienen en los scripts SQL, por ejemplo:
- `UIO-000001`
- `GYE-000001`
- `MAN-000001`

La aplicación invoca:
```sql
EXEC dbo.sp_ConsultarTrazabilidad @NumeroGuia = 'UIO-000001';
```

El backend usa un parámetro SQL (`VarChar(20)`) y no concatena el número de guía dentro de una consulta SQL.

## Importante
- Esta aplicación se conecta al nodo Quito (`localhost:14331`), donde el repositorio configura las vistas globales y el procedimiento.
- Si un nodo remoto está detenido, la consulta distribuida puede devolver el error controlado definido en el procedimiento.
- No subas `.env` a GitHub. Contiene credenciales. El repositorio SQL original publica credenciales de laboratorio en su archivo LEEME; si son credenciales reales o siguen activas, cámbialas antes de compartir el laboratorio.
- Esta es una interfaz académica de consulta. No incluye autenticación de usuarios ni funciones para crear o modificar envíos.
