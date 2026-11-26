# Nexus — Arquitectura Full-Stack Senior (Clean-Room)

## 1. Decisiones Arquitectónicas

| Capa | Decisión | Justificación Senior |
| :--- | :--- | :--- |
| **Backend** | Monolito Modular en **Dart 3 (`shelf` + `shelf_router` + `shelf_web_socket`)** | Cero fricción de runtime (mismo toolchain que Flutter), tipado estático fuerte, concurrencia nativa para WebSockets y compilable a binario nativo (`dart compile exe`). Dividido en 6 dominios independientes listos para escalar. |
| **Persistencia** | **Supabase PostgreSQL 17** (`postgres` pool SSL + RLS en 27 tablas) + **Supabase Storage CDN** (`reamino-media`) con fallback local atómico | Escala a producción real en la nube (`re-amino` / `afzscnuqtkhdrpuutbtm`) con aislamiento zero-trust, mientras permite desarrollo y tests offline sin fricción. |
| **Seguridad Operativa** | Rate-Limiting deslizante por IP (`429` + `X-RateLimit-*`), rotación/revocación de Refresh Tokens (`user_sessions`, `/logout-all`) y `Dockerfile` AOT nativo | Protección anti-fuerza bruta en `/auth/*`, cierre de sesión multidispositivo y despliegue ligero en Cloud Run / Fly.io / Railway. |
| **Aislamiento Multi-Tenant** | `community_id = 0` (Global) vs `community_id = N` (Sub-Comunidad) | Middleware dedicado valida membresía `(community_id, global_user_id)` en cada endpoint. Nunca expone `email` ni pertenencia a otras comunidades en respuestas públicas. |
| **Paginación** | Keyset / Cursor Base64URL `(created_at, id)` | **Cero `OFFSET`**. Rendimiento O(log N) constante en feeds y chats de millones de registros. |
| **Tiempo Real** | WebSocket Nativo (`/ws`) con salas por `thread_id`, `ACK`, heartbeat y estado autoritativo de **Screening Rooms** + relay WebRTC | Reconexión automática en cliente, sincronización precisa por timestamp de servidor (`play`/`pause`/`seek`) y barra de asientos de voz. |
| **Seguridad UGC** | Sanitizador Anti-XSS `[B][C][I][U][S]`, RBAC (`owner`/`leader`/`curator`/`member`), auditoría `mod_logs`, bloqueo de usuarios y eliminación de cuenta | Cumple requisitos obligatorios de Google Play y App Store para apps con contenido generado por usuarios desde el MVP. |
| **Frontend** | **Flutter 3.50 (Material 3, Android-First)** adaptable a iOS/Web/Windows | Motor de temas dinámico por comunidad, Drawer clásico modernizado, lector/editor `[BCUIS]`, Wikis con exportación `.md`, Chat/Screening Room y Panel ACM. |

## 2. Diagrama de Dominios

```mermaid
flowchart LR
    Client["Flutter App (Android / iOS / Web / Desktop)"]
    Client -->|"REST /api/v1 (JWT Bearer)"| API["Dart Modular Backend (:8080)"]
    Client -->|"WS /ws (Rooms, ACK, Screening Sync)"| WS["WebSocket Hub"]

    subgraph Domains["6 Dominios Modulares"]
        Auth["auth-global"]
        Comm["communities (Multi-Tenant)"]
        Content["content (Blogs, Wikis, Polls, .md)"]
        Econ["gamification & ACID wallet"]
        RT["realtime (Chats & Screening)"]
        ACM["acm-moderation (RBAC & Logs)"]
    end

    API --> Domains
    WS --> RT
    Domains --> Store["Atomic Persistence / PostgreSQL 16"]
```

## 3. Contrato de Endpoints REST (`/api/v1`)

### Auth Global & Seguridad UGC
- `POST /api/v1/auth/register` — Registro cuenta global (`email`, `password`, `globalName`).
- `POST /api/v1/auth/login` — Login (`accessToken`, `refreshToken`, `user`).
- `POST /api/v1/auth/refresh` — Renovación de tokens.
- `GET /api/v1/auth/me` — Cuenta actual + saldo de billetera + lista de bloqueados.
- `DELETE /api/v1/auth/me` — Eliminación de cuenta (cumplimiento UGC).
- `POST /api/v1/users/:uid/block` & `DELETE /api/v1/users/:uid/block` — Bloquear/desbloquear usuario.

### Comunidades y Perfiles Aislados (`community_id = N`)
- `GET /api/v1/communities` — Explorar/buscar comunidades (`?q=...`).
- `GET /api/v1/communities/mine` — Mis comunidades + perfil aislado resumido.
- `POST /api/v1/communities` — Crear nueva comunidad (el creador es `owner`).
- `GET /api/v1/communities/:cid` — Detalle, tema y membresía actual.
- `POST /api/v1/communities/:cid/join` & `POST /leave` — Unirse/salir (crea/desactiva `community_member` aislado).
- `GET /api/v1/communities/:cid/members` — Directorio de miembros aislados.
- `GET/PATCH /api/v1/communities/:cid/members/me` — Editar perfil aislado en esa comunidad.
- `GET /api/v1/communities/:cid/members/:mid` — Perfil público aislado (muro, posts, wikis, títulos, nivel).
- `POST /api/v1/communities/:cid/members/:mid/follow` — Toggle seguir dentro de la comunidad.
- `POST /api/v1/communities/:cid/members/:mid/wall` — Comentar en el muro del perfil.
- `POST /api/v1/communities/:cid/members/:mid/titles` — Otorgar/actualizar títulos personalizados (Líder).

### Contenido (`Blogs`, `Wikis`, `Polls`, `.md` y Media)
- `GET /api/v1/communities/:cid/feed?tab=featured|latest|following|wikis|polls&cursor=...&limit=20`
- `POST /api/v1/communities/:cid/posts` — Crear Blog, Wiki (con atributos clave-valor) o Encuesta.
- `GET /api/v1/communities/:cid/posts/:pid` — Detalle completo.
- `DELETE /api/v1/communities/:cid/posts/:pid` — Eliminar publicación (autor o staff).
- `POST /api/v1/communities/:cid/posts/:pid/like` — Toggle Me Gusta (+REP al autor).
- `GET/POST /api/v1/communities/:cid/posts/:pid/comments` — Comentarios paginados por cursor.
- `POST /api/v1/communities/:cid/posts/:pid/vote` — Votar en encuesta.
- `POST /api/v1/communities/:cid/posts/:pid/submit-wiki` — Enviar Wiki al Catálogo Dorado.
- `GET /api/v1/communities/:cid/posts/:pid/export.md` — Exportar Blog o Wiki en Markdown `.md`.
- `POST /api/v1/media/upload` — Subida de media ligera (Base64/Binario -> URL `/media/:id`).

### Gamificación & Economía ACID
- `POST /api/v1/communities/:cid/checkin` — Check-In diario idempotente (racha + REP + cálculo de nivel 1–20).
- `GET /api/v1/wallet` — Saldo global de Monedas + historial ACID.
- `POST /api/v1/communities/:cid/posts/:pid/props` — Enviar propina (Bonos/Monedas) con transacción atómica.

### Chats & Screening Rooms (REST + WebSocket `/ws`)
- `GET /api/v1/chats/global` — Chats globales (`community_id = '0'`).
- `GET/POST /api/v1/communities/:cid/chats` — Chats públicos/privados de la comunidad.
- `GET/POST /api/v1/chats/:tid/messages?cursor=...&limit=30` — Historial por cursor y envío REST fallback.
- Eventos WS (`/ws?token=<JWT>`):
  - Cliente -> Servidor: `ping`, `room.join`, `room.leave`, `chat.send`, `chat.typing`, `screening.control`, `voice.join`, `voice.leave`, `voice.mute`, `rtc.signal`.
  - Servidor -> Cliente: `connected`, `pong`, `room.joined`, `chat.ack`, `chat.message`, `chat.typing`, `screening.state`, `voice.roster`, `rtc.signal`, `community.broadcast`, `error`.

### ACM & Moderación
- `POST /api/v1/communities/:cid/reports` — Reportar post, mensaje o miembro.
- `GET /api/v1/communities/:cid/acm/reports` — Cola de reportes (Líder/Curador).
- `POST /api/v1/communities/:cid/acm/actions` — Destacar post, aprobar Wiki, ocultar perfil, advertir/strike/expulsar.
- `GET /api/v1/communities/:cid/acm/logs` — Historial de auditoría inmutable (`mod_logs`).
- `PATCH /api/v1/communities/:cid/acm/theme` — Personalizar colores, banner y lema de la comunidad.
- `POST /api/v1/communities/:cid/acm/broadcasts` & `GET /broadcasts` — Enviar y listar Broadcasts.

### Módulos Extendidos (Quizzes, Carpeta Compartida, Chats Privados, Tienda & Club VIP)
- `GET/POST /api/v1/communities/:cid/quizzes` — Listar y crear Quizzes contrarreloj.
- `GET /api/v1/communities/:cid/quizzes/:qid` — Proyección anti-trampa (sin `correctIndex`).
- `POST /api/v1/communities/:cid/quizzes/:qid/submit` & `GET /leaderboard` — Puntaje validado en servidor + ranking.
- `GET /api/v1/communities/:cid/shared-folder` — Álbumes y galería paginada por cursor.
- `POST /api/v1/communities/:cid/shared-folder/albums|items` & `POST /items/:id/like` — Crear álbum, subir fotos desde galería y dar likes.
- `POST /api/v1/communities/:cid/chats/private`, `GET /invitations`, `POST /chats/:tid/invitation/respond` — Chats privados 1-a-1/grupales con invitaciones, imágenes y notas de voz (`voice_note`).
- `GET /api/v1/store/catalog`, `POST /store/purchase`, `POST /store/equip` — Tienda ACID de Marcos de Perfil, Burbujas de Chat y Packs de Stickers.
- `GET /api/v1/communities/:cid/vip` & `POST /vip/subscribe` — Clubes de Fans VIP con título dorado exclusivo.
- `GET/POST /api/v1/events`, `POST /api/v1/events/:id/rsvp`, `GET /api/v1/sponsors` — Agenda local de Cochabamba (Tech, Cultura, Salas de Cine con horarios y Sponsors oficiales).
