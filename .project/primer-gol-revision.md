# Revisión del esquema de Fácil

[Plan de jerarquía y flujos](ux-spec.md#primer-gol) · [Esquema renderizado](primer-gol.svg)

Alcance de esta revisión según `Skills-Mati/skills/ui-composition-criteria/SKILL.md`. Los resultados corresponden al dibujo estático de ataque, renderizado con AppKit a 1080 × 640. En la revisión del partido armado habrá que repetirlos con capturas del simulador. ❌ indica una comprobación que el esquema aún no permite cerrar.

| Criterio | Estado | Observación |
|---|---|---|
| Grupos distinguibles de lejos | ✅ | Aro y flecha al centro, palanca y acciones separadas en las esquinas. |
| Foco y tres primeras referencias | ✅ | Jugador y pelota, tiro, sentido del ataque. |
| Tipografía | ✅ | Un nivel en el marcador del esquema. Tres en el plan de la previa. |
| Títulos de sección autónomos | N/A | No hay secciones en la cancha. |
| Énfasis reservado | ✅ | La marca de jugador, su equipo y la acción principal comparten el acento. |
| Sin textos de ayuda | ✅ | Las acciones se muestran con dibujos. |
| Espacios por escala | ❌ | El SVG expresa posiciones relativas. Falta medir la vista SwiftUI con la escala de la especificación. |
| Agrupación por proximidad | ✅ | Los botones a la derecha están juntos, lejos del radar. |
| Contenedores necesarios | ✅ | El radar tiene fondo para que se lean los puntos sobre el césped. |
| Alineación | ✅ | Eje central de radar y cancha. Marcador y pausa en la misma franja. |
| Ancho compacto | ❌ | Pendiente la comprobación del tamaño mínimo en ventana y simulador. |
| Componentes conocidos y nuevos | ✅ | Palanca y radar se conservan. Se justifican los pictogramas y el selector en el plan. |
| Variantes del sistema sin sobrescribir | ❌ | Verificar al construir los componentes. |
| Una acción dominante por área | ✅ | Tiro tiene el diámetro mayor entre las acciones de la derecha. |
| Acciones destructivas separadas | N/A | En cancha no se descarta. Conservar confirmación en pausa. |
| Controles reconocibles y accesibles | ❌ | Contorno, relleno e iconos visibles. Faltan las etiquetas de VoiceOver en ejecución. |
| Acciones junto al objeto y salida visible | ✅ | Flecha junto al portador, pausa en el extremo superior. |
| Estructura consistente | ✅ | Se conservan las posiciones de Libre y el radar. |
| Nombres, comportamiento y patrones | ❌ | Verificar en los cambios de fase y con ambos pulgares. |
| Idioma | ✅ | Solo datos del partido y símbolos. |
| Estados | ✅ | Plan documentado para cada fase, suspensión y fin. |
| Vacío y carga | N/A | El partido opera localmente con equipos ya definidos. |
| Errores de campo | N/A | No hay ingreso de datos. |
| Respuesta visible en 100 ms | ❌ | Se debe comprobar el momento de contacto en la vista. |
| Textos largos y listas | N/A | El marcador usa abreviaturas. En la previa probar nombres largos. |
| Finalidad del movimiento | ✅ | Transiciones solo para contacto y festejo. La posición del jugador sigue al motor. |
| Duración y aceleración | ❌ | Comprobar los 100–300 ms y curvas en la implementación. |
| Movimiento reducido | ❌ | Probar con el ajuste activado. |
| Tamaño y separación | ✅ | Diámetros dibujados de 120 y 164, con más de 16 unidades libres entre bordes. Verificar en puntos de pantalla al implementar. |
| Contraste y forma | ✅ | Silueta del tiro 15,65 a 1 y del pase 12,49 a 1. Marcador 18,35 a 1. Flecha y subrayado señalan dirección y equipo sin depender del color. |
| Etiquetas de campo persistentes | N/A | Sin formularios. |
