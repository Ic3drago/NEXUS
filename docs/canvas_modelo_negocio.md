# ReAmino (NEXUS) — Modelo Canvas / Plan de Negocios

**Versión:** 1.0  
**Fecha:** 2026-11-25  
**Proyecto:** ReAmino / NEXUS (`amino/`)  
**Basado en:** app Flutter 3.50 + backend modular Dart 3 (`specs/architecture.md`, `README.md` y código fuente).

---

## 1. Segmentos de clientes

| Segmento | Necesidad que cubre |
| :--- | :--- |
| **Jóvenes y adultos jóvenes (13–29 años)** de Bolivia y LATAM | Encontrar su "lugar" digital alrededor de anime, tecnología, arte, cine, música y videojuegos sin dispersarse entre varias apps. |
| **Fans de comunidades (Anime & Manga, Arte Digital & OC, Tech, Cine, Lo-Fi, Roleplay, Videojuegos, Cosplay)** | Identidad propia dentro de cada comunidad, contenido, chats y eventos en un solo sitio. |
| **Creadores, líderes y curadores de comunidades** | Herramientas para crear su comunidad, personalizar tema/banner/lema, otorgar títulos y moderar con roles (RBAC). |
| **Organizadores de eventos, salas de cine y sponsors locales (Cochabamba)** | Visibilidad y conexión directa con un público segmentado mediante agenda, RSVP y alianzas oficiales. |
| **Usuarios que valoran la privacidad y el control** | Perfiles aislados por comunidad, bloqueo de usuarios, borrado de cuenta y auditoría de moderación. |

> Foco inicial geográfico: **Cochabamba, Bolivia** (agenda local, cines y eventos), con expansión global vía eventos internacionales y multiplataforma.

---

## 2. Propuesta de valor

| Valor | Cómo se entrega en el producto |
| :--- | :--- |
| **Una sola app para todo el fandom** | Comunidades + contenido + chat en tiempo real + eventos + tienda en el mismo lugar. |
| **Identidad múltiple y aislada** | Una cuenta global, pero un perfil distinto por comunidad (apodo, personaje, muro, nivel y títulos). |
| **Contenido que permanece** | Blogs con formato `[B][C][I][U][S]`, Wikis Doradas exportables a `.md` y encuestas. |
| **Experiencias en vivo** | Salas de chat públicas/privadas, Salas de Proyección sincronizadas (`play/pause/seek`) y voz con relay WebRTC. |
| **Diversión con mérito** | Quizzes contrarreloj con validación anti-trampa y ranking; check-in diario, rachas, REP y niveles 1–20. |
| **Personalización y estatus** | Marcos, burbujas, stickers, Clubes VIP y membresía Nexus Plus sin anuncios ni límites. |
| **Confianza y seguridad UGC** | Sanitizador Anti-XSS, roles `owner/leader/curator/member`, `mod_logs` inmutables, reportes y borrado de cuenta. |
| **Agenda local + global** | Eventos de Cochabamba, estrenos de cine y convenciones internacionales con sponsors oficiales. |

**Frase de posicionamiento:**  
> *"ReAmino es el hogar digital de tu comunidad: identidad, contenido, chat y eventos en un solo lugar."*

---

## 3. Canales

- **App Flutter multiplataforma:** Android (principal), iOS, Web y Windows; preparada para publicación en Google Play / App Store.
- **Web / PWA:** `web/manifest.json` y `flutter run -d chrome` como canal de acceso rápido y demo.
- **Redes sociales:** TikTok, Instagram, X y Discord para difundir comunidades, clips de eventos y actualizaciones.
- **Alianzas presenciales:** salas de cine, universidades, meetups Tech y convenciones en Cochabamba.
- **Canales in-app:** `broadcasts` del Panel ACM, notificaciones de eventos, onboarding por intereses y recomendación de comunidades.
- **Recomendación orgánica:** invitaciones a chats privados, clubes VIP y muros de perfil.

---

## 4. Relaciones con clientes

- **Onboarding guiado:** elección de personaje, intereses y ciudad para recomendar comunidades y eventos.
- **Retención gamificada:** check-in diario idempotente, rachas, REP, niveles 1–20 y títulos personalizados.
- **Pertenencia:** Clubes VIP con título dorado, cosméticos y beneficios para miembros Plus.
- **Soporte y confianza:** asistente *Nexus Helper*, panel de reportes, moderación visible y registro de auditoría.
- **Comunicación bidireccional:** broadcasts de líderes, encuestas y comentarios en publicaciones.

---

## 5. Fuentes de ingresos

| Fuente | Detalle implementado / previsto |
| :--- | :--- |
| **Suscripción Nexus Plus** | Mensual **29 Bs / 3.99 USD**, trimestral **75 Bs / 9.99 USD**, anual **240 Bs / 29.99 USD**. Incluye cosméticos, 200/500/1500 monedas, insignia Premium y prioridad en salas. Pagos con **QR Bolivia (Simple), tarjeta Visa/Mastercard y PayPal**. |
| **Clubes VIP** | Suscripción de fans con monedas mensuales y título exclusivo (modelo de ingreso/recirculación de economía interna; conversión a pago real prevista). |
| **Tienda digital** | Marcos, burbujas y packs de stickers por monedas; mercancía física y descuentos de socios **pendientes de acuerdos verificados** (demo en el README). |
| **Sponsors y alianzas de eventos** | Espacios de "Aliado oficial" en la agenda de Cochabamba, cines y convenciones. |
| **Preventas y entradas (futuro)** | Acceso anticipado para planes Plus y comisión por ventas de eventos aliados. |

> Los precios y planes están definidos en `backend/lib/modules/billing/billing_routes.dart`.

---

## 6. Recursos clave

- **Backend modular Dart 3:** autenticación JWT, comunidades multi-tenant, contenido, gamificación/economía ACID, WebSocket, moderación ACM, quizzes, carpeta compartida, tienda, facturación y eventos.
- **App Flutter 3.50:** Material 3, temas dinámicos por comunidad, editor `[BCUIS]`, reproductor/sala de proyección y panel ACM.
- **Datos e infraestructura:** Supabase PostgreSQL 17 con RLS en 27 tablas, Supabase Storage CDN (`reamino-media`) y fallback local atómico para desarrollo/offline.
- **Tiempo real:** hub WebSocket con ACK, heartbeat, reconexión automática y sincronización autoritativa de salas.
- **Calidad:** suite de integración backend y tests E2E Flutter (`test/e2e/`) + documentación técnica (`specs/architecture.md`).
- **Marca y comunidad inicial:** identidad ReAmino/NEXUS, cuentas demo y comunidades sembradas para piloto.

---

## 7. Actividades clave

1. Desarrollo y mantenimiento de los módulos del backend y de la app Flutter.
2. Ejecución y ampliación de pruebas automatizadas (integración + E2E) y control de calidad multiplataforma.
3. Moderación de contenido UGC y aplicación de políticas (ACM, reportes, logs, borrado de cuenta).
4. Curación de Wikis Doradas, blogs, quizzes y agenda de eventos.
5. Gestión de alianzas con cines, sponsors y organizadores de eventos.
6. Operación de infraestructura, seguridad (rate limiting, CORS, JWT) y despliegue (Docker / Cloud Run / Fly.io / Railway).
7. Diseño de temas, cosméticos y experiencias por comunidad.

---

## 8. Socios clave

- **Supabase:** PostgreSQL y Storage/CDN.
- **Pasarelas de pago:** QR Simple Bolivia (BNB, Unión, Mercantil, BISA, Tigo Money), Visa/Mastercard y PayPal.
- **Salas de cine y organizadores de eventos** de Cochabamba y convenciones internacionales.
- **Creadores y líderes de comunidades** que producen contenido y moderan.
- **Tiendas de aplicaciones** (Google Play, App Store) y plataformas sociales para adquisición.

---

## 9. Estructura de costos

- Infraestructura cloud (base de datos, storage/CDN, cómputo del backend y WebSockets).
- Comisiones de pasarelas de pago y procesos de cobro.
- Desarrollo, QA y mantenimiento multiplataforma (Dart/Flutter).
- Moderación, soporte y seguridad operativa.
- Marketing y adquisición (contenido en redes, eventos presenciales).
- Cumplimiento de políticas de tiendas, privacidad y protección de datos.
- Logística de merch y acuerdos con comercios (fase futura).

---

## Métricas sugeridas para medir el modelo

- Usuarios activos mensuales (MAU) y retención D7/D30.
- Comunidades activas y miembros por comunidad.
- Mensajes/salas en vivo por semana y quizzes jugados.
- Tasa de conversión a Nexus Plus y ARPU.
- RSVP confirmados y asistencia a eventos aliados.
- Reportes resueltos y tiempo medio de moderación.

---

## Resumen de una línea

**ReAmino** monetiza la pertenencia: comunidades con identidad propia, contenido y experiencias en vivo, con ingresos por suscripción Plus, VIP, tienda y alianzas con eventos.
