local _, ns = ...

-- Keys are the English UI strings. Never translate player input, names, messages
-- or stable saved option values. Locale modules can add dictionaries here.
ns.locales = {}
local locale = GetLocale and GetLocale() or "enUS"
function ns.L(key)
    local strings = ns.locales[locale]
    return strings and strings[key] or key
end

-- Both Spanish clients share the same navigation, conversation and history
-- copy. Untranslated options and game-provided terms keep the English fallback.
if locale == "esES" or locale == "esMX" then
    ns.locales[locale] = {
        ["Alerts"]="Avisos", ["Appearance"]="Aspecto", ["Chat"]="Chat", ["History"]="Historial",
        ["Window"]="Ventana", ["Colors"]="Colores", ["Privacy"]="Privacidad", ["Messages"]="Mensajes",
        ["Time"]="Hora", ["Notifications"]="Notificaciones", ["Toasts"]="Avisos breves",
        ["Contacts"]="Contactos", ["Details"]="Detalles", ["Integration"]="Integración",
        ["Layout"]="Diseño", ["Shortcuts"]="Atajos", ["Focus"]="Silencio", ["Toast layout"]="Avisos",
        ["Replies"]="Respuestas", ["Fonts"]="Fuentes", ["Styling"]="Estilo", ["Background"]="Fondo",
        ["On"]="Sí", ["Off"]="No", ["Default"]="Por defecto", ["Always"]="Siempre",
        ["Never"]="Nunca", ["Hidden"]="Oculto", ["Settings"]="Ajustes", ["Options"]="Opciones",
        ["Previous"]="Anterior", ["Next"]="Siguiente", ["Back"]="Volver", ["Close"]="Cerrar",
        ["Changelog"]="Registro de cambios", ["What's New"]="Novedades", ["What's new in iTell"]="Novedades de iTell",
        ["Older"]="Anterior", ["Newer"]="Siguiente",
        ["1 update since v%s"]="1 actualización desde v%s", ["%d updates since v%s"]="%d actualizaciones desde v%s",
        ["1 change in this release"]="1 cambio en esta versión", ["%d changes in this release"]="%d cambios en esta versión",
        ["Cancel"]="Cancelar", ["Save"]="Guardar", ["Delete"]="Borrar", ["Confirm"]="Confirmar",
        ["Minimize"]="Minimizar", ["Reset"]="Restaurar", ["New whisper"]="Susurrar",
        ["Reply"]="Responder", ["Send whisper"]="Enviar susurro", ["Whisper"]="Susurro",
        ["Invite to group"]="Invitar al grupo", ["Show group invite option"]="Mostrar «Invitar al grupo»",
        ["Friend and ignore actions"]="Añadir amigos e ignorar jugadores",
        ["Add friend"]="Añadir amigo", ["Ignore player"]="Ignorar jugador",
        ["Mark read"]="Leído", ["Mark all read"]="Leer todo", ["Accept"]="Aceptar",
        ["Mute"]="Silenciar", ["Unmute"]="Activar", ["Mute for"]="Silenciar durante",
        ["Pin"]="Fijar", ["Unpin"]="Desfijar", ["Pinned"]="Fijadas", ["Favorite"]="Favorito",
        ["Favorites"]="Favoritos", ["Add favorite"]="Añadir a favoritos", ["Remove favorite"]="Quitar de favoritos",
        ["Nickname"]="Apodo", ["Friends"]="Amigos", ["Recent"]="Recientes", ["Frequent"]="Frecuentes",
        ["Group"]="Grupo", ["Guild"]="Hermandad", ["Online"]="En línea", ["Offline"]="Sin conexión",
        ["Away"]="Ausente", ["Busy"]="Ocupado", ["Level"]="Nivel", ["Contact"]="Contacto",
        ["Search chats"]="Buscar chats", ["Search history"]="Ver historial", ["Find contact"]="Buscar contacto",
        ["Search names and messages"]="Buscar nombres y mensajes", ["Use current target"]="Usar objetivo",
        ["Open chat"]="Abrir chat", ["Find in conversation"]="Buscar aquí", ["Quick replies"]="Respuestas rápidas",
        ["Link gear or insert a quick reply"]="Enlazar equipo o insertar una respuesta rápida",
        ["Link equipped gear"]="Enlazar objetos equipados", ["Shift-click to insert links"]="Mayús + clic para insertar enlaces",
        ["Quote message"]="Citar mensaje", ["Copy message"]="Copiar mensaje", ["Delete message"]="Borrar mensaje",
        ["Copy link"]="Copiar enlace", ["Link %d"]="Enlace %d", ["Ctrl+C to copy"]="Ctrl+C (copiar)",
        ["Saved messages"]="Mensajes guardados", ["View contact"]="Ver contacto", ["View history"]="Ver historial",
        ["Edit notes"]="Editar notas", ["No personal notes"]="Sin notas", ["Assign group"]="Asignar grupo",
        ["Name color"]="Color del nombre", ["More actions"]="Más acciones", ["Clean up"]="Limpiar",
        ["Storage and privacy"]="Datos y privacidad", ["Unfinished drafts"]="Borradores", ["Draft"]="Borrador",
        ["Remind me later"]="Recordármelo después", ["After combat"]="Tras el combate", ["Drafts"]="Borradores",
        ["Tabs"]="Pestañas", ["Sidebar"]="Lista lateral", ["Show sidebar"]="Mostrar lista lateral",
        ["Show tabs"]="Mostrar pestañas", ["Close tab"]="Cerrar pestaña", ["Mark as read"]="Marcar como leído",
        ["Right-click for options • Middle-click to close"]="Clic derecho para ver opciones • Clic central para cerrar",
        ["Left-click to toggle • Drag to move\nRight-click for settings"]="Clic izquierdo para abrir o cerrar • Arrastra para mover\nClic derecho para ver ajustes",
        ["Switch conversation"]="Cambiar de chat", ["Return to previous conversation"]="Volver al chat anterior",
        ["Latest"]="Último", ["Today"]="Hoy", ["Yesterday"]="Ayer", ["Now"]="Ahora",
        ["%d messages"]="%d mensajes", ["%d new"]="%d nuevos", ["%d minutes"]="%d minutos",
        ["—  New messages  —"]="—  Mensajes nuevos  —", ["%d matches"]="%d resultados", ["%d match"]="%d resultado",
        ["Threads"]="Conversaciones", ["Filters"]="Filtros", ["Clear filters"]="Limpiar filtros", ["Done"]="Listo",
        ["Closed"]="Cerradas", ["Muted"]="Silenciadas", ["Requests"]="Solicitudes", ["Item links"]="Objetos",
        ["Source"]="Origen", ["Direction"]="Dirección", ["Last"]="Último", ["Character"]="Personaje",
        ["Incoming"]="Recibidos", ["Outgoing"]="Enviados", ["Unread"]="Sin leer", ["Saved"]="Guardados",
        ["Sent"]="Enviado", ["Received"]="Recibido", ["No results found"]="Sin resultados",
        ["No contacts found"]="Sin contactos", ["No matches"]="Sin resultados", ["Jump to date"]="Ir a fecha",
        ["24 hours"]="24 horas", ["7 days"]="7 días", ["30 days"]="30 días", ["90 days"]="90 días",
        ["Open tab"]="Pestaña abierta", ["Closed tab"]="Pestaña cerrada", ["Private"]="Privado",
        ["Streamer mode"]="Modo streamer", ["Do Not Disturb"]="No molestar", ["Do not disturb"]="No molestar",
        ["Message request"]="Solicitud de mensaje", ["Test notification"]="Probar aviso",
        ["Search settings"]="Buscar ajustes", ["Changed"]="Cambios", ["Tools"]="Utilidades",
        ["%d setting"]="%d ajuste", ["%d settings"]="%d ajustes", ["Page %d of %d"]="Página %d de %d",
        ["No matching settings"]="Sin ajustes coincidentes",
        ["Clear filters to return to categories."]="Limpia los filtros para volver a las categorías.",
        ["Preview"]="Vista", ["Browse"]="Examinar", ["Font"]="Fuente", ["Color theme"]="Tema",
        ["Message size"]="Tamaño del texto", ["Window size"]="Tamaño de ventana", ["Background opacity"]="Opacidad",
        ["Whisper sound"]="Sonido de susurro", ["Floating button"]="Botón flotante", ["Show minimap icon"]="Icono del minimapa",
        ["Alert frequency"]="Frecuencia de avisos", ["Show availability"]="Mostrar estado",
        ["Hide captured whispers in chat"]="Ocultar susurros en el chat",
        ["Start whispers in iTell"]="Iniciar susurros en iTell",
        ["Conversation list"]="Lista de chats", ["Sidebar width"]="Ancho de la lista", ["Split"]="Dividir", ["Join"]="Unir",
        ["Send %d/%d"]="Enviar %d/%d", ["Send failed"]="Error al enviar", ["Reveal conversation"]="Mostrar conversación",
    }
end
