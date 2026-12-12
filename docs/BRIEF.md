# Hypomnix product brief

The original project prompt from the owner, kept verbatim (Spanish). It is the source of truth for product rules, security constraints and the phase plan. Decisions taken later are recorded in `PRODUCT.md`, `design/proposal.html`, `docs/ROADMAP.md` and `odd/tasks/`.

---

# Hypomnix — Initial Project Prompt

Quiero desarrollar desde cero **Hypomnix**, una aplicación nativa para macOS que funciona como gestor inteligente de portapapeles.

**Tagline:** Your memory, within reach.

El objetivo es construir una aplicación minimalista, sofisticada, segura y verdaderamente nativa de macOS, con una identidad visual propia inspirada sutilmente en la mitología griega.

No quiero una aplicación genérica ni una interfaz que parezca generada automáticamente con IA. Quiero un producto con personalidad, decisiones de diseño intencionales y una experiencia de usuario coherente.

## 1. Antes de comenzar: preparación del entorno

Antes de escribir código:

1. Inspecciona el entorno de desarrollo y la estructura del proyecto.
2. Ejecuta mi skill `/letsgotonew` para preparar las skills de diseño y revisión.
3. Instala o actualiza las siguientes skills:
   - Impeccable: metodología de diseño, dirección visual y calidad de interfaces.
   - Emil: apoyo para decisiones de diseño y experiencia de usuario.
   - Security Audit: revisión de seguridad y buenas prácticas.
4. Lee las instrucciones completas de las skills instaladas y comprende cómo deben utilizarse.
5. Verifica que las herramientas estén disponibles antes de continuar. No asumas que una skill está instalada simplemente porque existe una referencia a ella.

Si `/letsgotonew` ya está disponible, respeta su flujo de ejecución y sus restricciones. No inventes resultados de auditorías ni puntuaciones de interfaces que todavía no existen.

**Importante:** Hypomnix es un proyecto nuevo. Quiero aplicar Impeccable desde el inicio para definir correctamente la identidad visual, no utilizarlo únicamente cuando la interfaz ya esté construida.

## 2. Entiende el producto

Hypomnix es un gestor de portapapeles que vive principalmente en la barra de menú de macOS.

Su característica principal es que todo lo que se copia es temporal por defecto.

Existen dos tipos de elementos:

**Memoria temporal**
- Se almacena exclusivamente en RAM.
- Nunca se escribe en almacenamiento persistente.
- Desaparece al cerrar o terminar la aplicación, o al reiniciar el equipo.
- No requiere intervención del usuario.

**Memoria guardada**
- El usuario puede marcar explícitamente un elemento para conservarlo mediante un icono especial.
- Permanece disponible después de cerrar la aplicación o reiniciar el equipo.
- Se almacena localmente y cifrado.
- Nunca se sincroniza con servicios externos.

La filosofía del producto es sencilla: recordar debe ser una decisión del usuario, no un comportamiento predeterminado.

## 3. Principios fundamentales

- Privacidad desde el diseño.
- Funcionamiento completamente local.
- Sin cuentas de usuario.
- Sin sincronización en la nube.
- Sin analíticas ni telemetría por defecto.
- Nunca transmitir contenido del portapapeles por Internet.
- Nunca registrar contenido copiado en logs.
- Interfaz nativa de macOS.
- Bajo consumo de memoria y CPU.
- Experiencia rápida, intuitiva y discreta.

No debes implementar mecanismos que evadan los controles de privacidad de macOS. Respeta los permisos y las notificaciones del sistema.

## 4. Stack tecnológico

La aplicación debe construirse utilizando tecnologías nativas:

- Swift.
- SwiftUI.
- AppKit.
- NSPasteboard para gestionar el portapapeles.
- MenuBarExtra para la experiencia de barra de menú.
- CryptoKit para cifrado AES-GCM.
- Keychain Services para proteger las claves.
- SQLite o una alternativa ligera para almacenar exclusivamente los elementos guardados.
- SMAppService para iniciar con macOS.
- Swift Concurrency para concurrencia y aislamiento.

No utilizar Electron, Tauri, React, aplicaciones web embebidas ni tecnologías híbridas.

La arquitectura debe ser modular, mantenible y testeable, con separación clara entre dominio, persistencia, infraestructura y presentación. Puedes aplicar principios de Clean Architecture y MVVM cuando aporten valor, evitando sobreingeniería.

## 5. Reglas del historial

El historial tendrá una capacidad predeterminada de 25 elementos.

Los elementos guardados cuentan dentro del límite visual y de capacidad, pero nunca se eliminan automáticamente.

Ejemplo:
- 5 elementos guardados.
- 20 espacios disponibles para elementos temporales.

Cuando se alcance el límite:
- Eliminar primero el elemento temporal más antiguo.
- Nunca eliminar automáticamente un elemento guardado.
- Si los elementos guardados superan el límite configurado, conservarlos todos y eliminar los temporales.
- Informar al usuario cuando no exista capacidad para nuevos elementos temporales.

El usuario podrá modificar el límite desde la configuración.

## 6. Compatibilidad con contenido

Evaluar y soportar las representaciones nativas del portapapeles para:

- Texto plano.
- Texto enriquecido.
- HTML.
- Imágenes PNG, JPEG y TIFF.
- Referencias a archivos de Finder.
- Otros formatos nativos cuando sea razonable.

Los elementos temporales deben permanecer en memoria. Los elementos guardados deben persistirse cifrados.

Para archivos, definir cuidadosamente cómo se conserva una referencia, cómo se manejan los permisos y qué sucede si el archivo original cambia de ubicación o desaparece. No persistir contenido de archivos accidentalmente.

## 7. Dirección visual e identidad de marca

Antes de implementar la interfaz, quiero que utilices Impeccable para definir una dirección visual completa.

La inspiración conceptual viene de la mitología griega:

- Mnemosine: memoria.
- Atenea: sabiduría y estrategia.
- Hipomnemata: registros y recuerdos.
- Tesoros, pergaminos, mármol y elementos arquitectónicos clásicos.

Sin embargo, no quiero una aplicación que parezca un videojuego de fantasía ni una representación literal de la mitología.

La referencia debe ser sutil y traducirse en una identidad moderna, elegante y funcional.

### Dirección estética inicial

Explora una combinación de:
- Azul noche o azul profundo.
- Marfil y tonos inspirados en mármol.
- Dorado antiguo o bronce.
- Tonos terracota y violeta utilizados con moderación.

La identidad debe funcionar tanto en modo claro como oscuro.

Utiliza SF Symbols cuando corresponda, pero desarrolla un lenguaje visual propio para los elementos distintivos de Hypomnix.

No utilices el icono genérico de portapapeles como identidad principal.

## 8. Propuesta de diseño obligatoria

Antes de desarrollar la interfaz definitiva, presenta una propuesta visual completa que incluya:

### Identidad de marca
- Concepto y justificación del nombre Hypomnix.
- Dirección artística.
- Propuesta de logotipo.
- Isotipo e icono de aplicación para macOS.
- Paleta de colores con valores HEX.
- Tipografía y jerarquías.
- Sistema de iconografía.
- Tratamiento de superficies, bordes, sombras y transparencias.

### Experiencia principal

Diseña la experiencia de la barra de menú:

- Encabezado con identidad de Hypomnix y acceso a configuración.
- Vista inicial con los últimos seis elementos.
- Lista desplazable para consultar el resto del historial.
- Vista previa de cada elemento.
- Indicador de tipo de contenido.
- Fecha u hora de copia.
- Indicador visual para elementos guardados.
- Acciones contextuales para copiar nuevamente, guardar, quitar de guardados o eliminar.
- Estados vacíos y estados de interacción.

El estado vacío debe transmitir la identidad del producto. Como referencia inicial, considera el mensaje:

"Your memory is waiting."

### Ventana de configuración

Debe ser una ventana independiente y nativa de macOS, no otra vista dentro del menú emergente.

Propón las siguientes secciones:

**General**
- Iniciar con macOS.
- Apariencia: sistema, claro u oscuro.
- Notificaciones.

**Historial**
- Capacidad máxima.
- Cantidad de elementos temporales y guardados.
- Limpiar historial temporal.
- Administrar elementos guardados.

**Contenido**
- Activar o desactivar captura de texto.
- Activar o desactivar captura de imágenes.
- Activar o desactivar captura de archivos.

**Privacidad y seguridad**
- Explicación del funcionamiento temporal.
- Explicación del almacenamiento cifrado.
- Estado de permisos.
- Información sobre el almacenamiento local.
- Eliminar permanentemente todos los elementos guardados.

**Acerca de**
- Identidad de Hypomnix.
- Versión y número de compilación.
- Tagline.
- Enlaces al repositorio y licencia.

### Sistema de componentes

Define componentes reutilizables y sus estados:

- Item de historial.
- Preview de texto.
- Preview de imagen.
- Preview de archivo.
- Indicador de elemento guardado.
- Acciones contextuales.
- Estados vacíos.
- Controles de configuración.
- Alertas y confirmaciones.

Incluye estados hover, pressed, focused, disabled y selected cuando correspondan.

Considera accesibilidad, navegación por teclado, VoiceOver, contraste y reducción de movimiento.

## 9. Gate de aprobación del diseño

**No implementes todavía la interfaz definitiva.**

Primero quiero revisar y aprobar la propuesta visual.

Entrega:
1. Concepto de identidad visual.
2. Propuesta de logotipo e icono.
3. Design tokens completos.
4. Diseño conceptual del menú de barra de macOS.
5. Diseño conceptual de la ventana de configuración.
6. Componentes principales.
7. Justificación de las decisiones de diseño.
8. Recomendaciones de Impeccable adaptadas a SwiftUI y AppKit.

Puedes utilizar imágenes de referencia o mockups visuales para comunicar la propuesta cuando sea posible, pero distingue claramente los conceptos visuales de los componentes que realmente se implementarán.

No avances a la implementación completa de la presentación hasta que apruebe la dirección visual.

## 10. Arquitectura y planificación en paralelo

Mientras se prepara la propuesta visual, puedes avanzar con el análisis técnico.

Quiero que definas:

- Estructura de carpetas.
- Módulos y responsabilidades.
- Modelo de dominio.
- Gestión del ciclo de vida de la aplicación.
- Servicio de monitoreo del portapapeles.
- Repositorio temporal en memoria.
- Repositorio persistente cifrado.
- Servicio de cifrado y gestión de claves.
- Estrategia de almacenamiento de imágenes y archivos.
- Gestión de capacidad y eliminación de elementos.
- Estrategia de pruebas.
- Manejo de errores y permisos.

No implementes todavía componentes visuales definitivos.

Entrega una propuesta de arquitectura con sus decisiones técnicas y justificaciones.

## 11. Distribución e instalación

El objetivo es distribuir Hypomnix mediante Homebrew Cask.

Considera desde el inicio:

- Aplicación `.app` nativa.
- Firma Developer ID.
- Hardened Runtime.
- Notarización de Apple.
- Releases versionados en GitHub.
- Checksums SHA-256.
- Homebrew Tap propio.
- Automatización mediante GitHub Actions.

Comandos esperados:

```bash
brew tap YOUR_GITHUB_USERNAME/tap
brew install --cask hypomnix
brew upgrade --cask hypomnix
brew uninstall --cask hypomnix
```

No inventes credenciales, firmas, checksums ni resultados de notarización. Identifica qué configuraciones y secretos serán necesarios para la distribución real.

## 12. Calidad y seguridad

Desde el comienzo:

- Aplica buenas prácticas de Swift y SwiftUI.
- Utiliza concurrencia segura y aislamiento adecuado.
- Evita retener innecesariamente elementos grandes en memoria.
- Evita duplicados en el historial.
- Evita capturar cambios originados por la propia aplicación.
- Maneja correctamente los cambios de formato del portapapeles.
- Protege las claves con Keychain.
- Cifra los datos persistentes.
- Nunca persistas elementos temporales.
- No registres contenido sensible.
- Implementa pruebas unitarias y de integración.

Utiliza Security Audit para revisar el diseño de seguridad y las decisiones de almacenamiento.

## 13. Plan de trabajo esperado

Divide el desarrollo en fases:

1. Preparación del entorno, instalación de skills y análisis.
2. Propuesta de identidad visual y experiencia de usuario.
3. Aprobación de diseño.
4. Arquitectura y fundamentos de la aplicación.
5. Gestión del portapapeles y memoria temporal.
6. Persistencia cifrada de elementos guardados.
7. Implementación de la interfaz nativa.
8. Configuración e integración con macOS.
9. Pruebas, seguridad y optimización.
10. Firma, notarización y distribución mediante Homebrew.

Cada fase debe tener objetivos, entregables y criterios de aceptación.

## 14. Qué espero como primera respuesta

No comiences a programar toda la aplicación inmediatamente.

Tu primera entrega debe contener:

1. Resultado de la preparación del entorno y las skills.
2. Resumen de lo que entendiste del producto.
3. Propuesta de arquitectura técnica.
4. Dirección visual propuesta para Hypomnix.
5. Propuesta de identidad de marca.
6. Mockups o referencias visuales para el menú y configuración, si puedes generarlos.
7. Design tokens iniciales.
8. Plan de implementación por fases.
9. Riesgos técnicos y decisiones que requieren mi aprobación.

Quiero participar en las decisiones importantes antes de que se conviertan en código.

**La prioridad es construir un producto bien diseñado desde sus fundamentos, no simplemente conseguir que compile.**

Hypomnix debe sentirse como una aplicación que siempre debió formar parte de macOS.
