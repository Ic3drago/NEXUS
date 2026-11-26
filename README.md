# NEXUS — Full-Stack App (Backend Modular + Cliente Flutter)

NEXUS conserva la arquitectura multi-tenant existente: comunidades independientes con perfiles aislados, blogs `[B][C][I][U][S]`, Wikis Doradas con exportación `.md`, economía ACID (Monedas & Props), chats en tiempo real con Salas de Proyección y Panel ACM.

---

## Arquitectura del Proyecto

```text
amino/
├── specs/architecture.md         # Especificación técnica, contratos REST y WebSocket
├── backend/                      # Monolito Modular en Dart 3 (shelf + WebSockets)
│   ├── bin/server.dart           # Servidor REST (:8080/api/v1) + WebSocket (:8080/ws)
│   ├── docker-compose.yml        # Stack de producción: PostgreSQL 16 + Redis 7 + MinIO
│   ├── db/001_postgres_schema.sql# Esquema multi-tenant con índices compuestos para cursor
│   ├── lib/modules/
│   │   ├── auth/                 # Cuenta global, JWT Access/Refresh, bloqueos, borrado UGC
│   │   ├── communities/          # Multi-tenant, perfiles aislados, muro, títulos, follows
│   │   ├── content/              # Feeds por cursor (sin OFFSET), Blogs [BCUIS], Wikis .md, Polls
│   │   ├── gamification/         # Check-In diario idempotente (REP/Niveles 1-20) + Billetera ACID
│   │   ├── realtime/             # Hub WebSocket (públicos, privados/invitaciones, voz, Screening Room)
│   │   ├── moderation/           # Panel ACM (reportes, acciones, mod_logs, tema, Broadcasts)
│   │   ├── quizzes/              # Quizzes contrarreloj anti-trampa y ranking
│   │   ├── shared_folder/        # Carpeta compartida con álbumes y galería por cursor
│   │   └── store/                # Tienda de cosméticos (marcos, burbujas, stickers) y Clubes VIP
│   └── test/                     # Suite de integración end-to-end
└── lib/                          # App Flutter 3.50 (Material 3, Android-First + Web/Desktop/iOS)
```

---

## Cómo Ejecutar en Local (2 Pasos)

### 1. Iniciar el Backend (Local o Conectado a Supabase)
```powershell
cd backend
dart pub get
# Opcional: copia .env.example a .env y pega tu DATABASE_URL y SUPABASE_SERVICE_ROLE_KEY
# del proyecto "re-amino" (https://afzscnuqtkhdrpuutbtm.supabase.co) para persistir
# directamente en Supabase PostgreSQL 17 + Supabase Storage CDN.
dart run bin/server.dart
```
Servidor disponible en `http://localhost:8080` (`GET /health` reporta `databaseMode` y `storageMode`).

### 2. Iniciar la App Flutter
En otra terminal desde la raíz `amino/`:
```powershell
flutter pub get
# En Chrome (Web)
flutter run -d chrome
# En Windows Desktop
flutter run -d windows
# En Android (emulador o dispositivo conectado)
flutter run -d android
```

> **Nota para Android físico (solo en tu Wi-Fi local):** Si pruebas sin servidor en la nube, compila pasando la IP Wi-Fi de tu PC:
> `flutter build apk --release --dart-define=API_BASE_URL=http://192.168.X.X:8080`

---

## Cómo Lanzar la APK para Otras Personas (Sin pedir IP ni depender de tu PC)

Si otras personas descargan la APK en sus celulares, **NO** deben conectarse a la IP de tu PC (porque tu PC solo es visible en tu Wi-Fi y se apaga). El flujo profesional en 2 pasos es:

### Paso 1 — Subir el Backend Dart a la nube con HTTPS (Gratis en Render o Railway)
Este repo ya incluye `backend/Dockerfile` y `render.yaml`:
1. Entra a [render.com](https://render.com) → **New +** → **Blueprint** → selecciona este repo **`Ic3drago/NEXUS`**.
2. Pega tus variables de Supabase (`DATABASE_URL`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`) y dale **Apply**.
3. Render te dará una URL pública fija con HTTPS, por ejemplo: `https://nexus-backend.onrender.com`.

### Paso 2 — Compilar la APK apuntando a esa URL pública
```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://nexus-backend.onrender.com
```
La APK resultante (`build/app/outputs/flutter-apk/app-release.apk`) ya viene preconfigurada con ese servidor HTTPS: **cualquier persona la instala con Wi-Fi o 4G/5G y entra directo sin escribir ninguna IP**.

### Persistencia y despliegue seguro

- `GET /health` informa `databaseMode`: `local_atomic_json` significa que los datos se guardan en disco local; `supabase_postgres_17` confirma una conexión PostgreSQL activa. La base actual de desarrollo está en modo local.
- En producción define `REAMINO_ENV=production`, una `REAMINO_JWT_SECRET` aleatoria de al menos 64 caracteres, `DATABASE_URL` y `CORS_ALLOWED_ORIGINS` con los dominios exactos de la aplicación. El servidor rechazará configuración incompleta y no cargará cuentas demo.
- Usa HTTPS/WSS en producción. `TRUSTED_PROXY_IPS` solo debe incluir proxies inversos administrados por ti; el rate limiter ignora `X-Forwarded-For` de clientes no confiables.
- Las promociones del tab **Beneficios** son demostraciones, dependen de la ubicación configurada y no son canjeables hasta que haya comercios y acuerdos verificados.

---

## Cuentas Demo Sembradas
* **Líder Agente (con acceso completo al Panel ACM en *Anime & Manga ES* y perfil aislado distinto en *Arte Digital & OCs*):**
  * Correo: `lider@reamino.app`
  * Contraseña: `ReAmino2026!`
* **Miembro Regular:**
  * Correo: `usuario@reamino.app`
  * Contraseña: `ReAmino2026!`

---

## Pruebas Automatizadas
```powershell
# Backend (Auth, Aislamiento Multi-Tenant, Cursor, Anti-XSS [BCUIS], Check-In, Wallet ACID, WebSockets, ACM)
cd backend
dart test

# Frontend Flutter
cd ..
flutter test
```
"# NEXUS" 
