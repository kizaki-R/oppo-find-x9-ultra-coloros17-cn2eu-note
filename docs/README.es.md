**Idioma / Language**: [繁體中文（台灣）](../README.md) | [简体中文](README.zh-CN.md) | [English](README.en.md) | [日本語](README.ja.md) | **Español**

# OPPO Find X9 Ultra (PMA110 a CPH2841) ColorOS 17.0.1.200: Desbloquear Bootloader, Conversión CN2EU, Test ARB y Root tras OTA

Notas verificadas en dispositivo real para desbloquear el bootloader del **OPPO Find X9 Ultra chino (`PMA110`, ColorOS 17)**, convertirlo a ROM europea **`CPH2841_17.0.1.200`** (CN2EU) con OrangeFox R12 sin brick, comprobar el **índice ARB MBN v7 (`ARB=0`)**, instalar Root con **SukiSU Nova** y conservar Root + GBL tras actualizaciones **Full OTA**.

[![Release](https://img.shields.io/github/v/release/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note?label=Release)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest) ![Target](https://img.shields.io/badge/Target-PMA110%20%E2%86%92%20CPH2841-blue) ![ColorOS](https://img.shields.io/badge/ColorOS-17.0.0.106%20%E2%86%92%2017.0.1.200-brightgreen) ![KSU Module](https://img.shields.io/badge/KSU%20Module-Experimental%20%2F%20Sandbox--Verified-orange) [![License: MIT](https://img.shields.io/badge/License-MIT-lightgrey.svg)](../LICENSE)

> **Aviso**: Este documento recopila únicamente hechos, comprobaciones y riesgos verificados en una unidad real y en repositorios de código abierto auditados. No garantiza compatibilidad con otros modelos, Project IDs, kernels ni actualizaciones futuras. El flasheo de particiones críticas conlleva riesgo de hard-brick y pérdida total de datos; realiza copias de seguridad completas y verifica antes de flashear.

---

## 1. Entorno Verificado y Alcance

### 1.1 Estado del Dispositivo (Antes / Después)

| Elemento | Estado Inicial (CN) | Estado Tras Conversión (EU) |
|---|---|---|
| Modelo / Dispositivo | `PMA110` / `OP61BDL1` | `CPH2841` (`CPH2841EEA`) / `OP627CL1` |
| Project ID (`ro.boot.prjname`) | `25021` | `25021` (hardware sin cambios) |
| Firmware | `PMA110_17.0.0.106(CN01)` | `CPH2841_17.0.1.200(EX01)` |
| Compilación OTA | `PMA110_11.C.20_1200_202610051630` | `CPH2841_11.C.12_1120_202611051006` |
| Parche de Seguridad | `2026-09-01` | `2026-11-01` |
| Kernel | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` |
| Slot Activo | `_b` | `_a` (cambiado por el instalador CN2EU) |
| Partición física `super` | `19,671,285,760` bytes (`0x494800000`) | `20,451,426,304` bytes (redimensionada) |
| Índice ARB MBN v7 (`xbl_config`/`xbl`/`abl`) | `0` (ARB 0) | `0` (ARB 0) |
| Estado Bootloader | `locked` / `green` → `unlocked` / `orange` | `unlocked` / `orange` (`16.0.6 ABL` + `gbl-chainload 2.3.4` conservados) |
| Root | SukiSU Nova `v3.0.0` (LKM en `init_boot_b`) | SukiSU Nova `v3.0.0` (LKM en `init_boot_a`) |

### 1.2 Niveles de Verificación

- **Verificado en hardware real**:
  - Root temporal con `x9u-gbl-chainload-app v0.3.4` (Shizuku + `CVE-2026-98260`) e instalación en doble slot de `abl` + `efisp`.
  - Desbloqueo persistente mediante `gbl-chainload 2.3.4` (`fastboot flashing unlock`, comprobado tras reinicio como `unlocked: yes` y `ro.boot.flash.locked=0`).
  - Flasheo en ambos slots de `OrangeFox-R12.0-Unofficial-lighthouse.img` (`v1.1`) y `adb sideload` de `Recovery Flasher F9U CN2EU 17.0.1.200.zip` (manteniendo `abl`, ampliando `super`, reiniciando a Recovery, haciendo Format Data y arrancando `CPH2841_17.0.1.200`).
  - Parcheo y flasheo LKM en `init_boot_a` de la ROM EU.
- **Probado solo en código / sandbox (sin prueba real de Full OTA en el teléfono)**:
  - Módulo KSU `X9U OTA Keep ABL (GBL Guard) v1.0`: superó 10 pruebas en host y pruebas de casos límite y fallos en sandbox Android `mksh` + `Toybox`.
- **Solo investigado (no aplicado en el dispositivo)**:
  - Reconstrucción de `efisp` `mode-2` para `17.0.1.200` / configuración PIF + Tricky Store y rebloqueo limpio del bootloader.

### 1.3 Matriz de Kernels Soportados por `x9u-gbl-chainload-app` (Incluye CN `17.0.1.200`)

Según el `README.md` oficial de `koaaN/x9u-gbl-chainload-app` (`v0.4.2`, 2026-12-05) y XDA `4812001` #17 (Project IDs soportados: `25021`, `25022`, `25211`):

| Versión ColorOS | Kernel Exacto Requerido (`uname -r`) | Backend Root Temporal | App Mínima | Fuente |
|---|---|---|---|---|
| ColorOS 16 (`PRE 16.0.10.600`) | `6.12.58-android16-6-g7704a1ae279b-ab15213644-4k` | `preload` clásico (sin Shizuku) | `v0.2.1+` | Docs / XDA |
| ColorOS 17 (`17.0.0.106`) | `6.12.69-android16-6-g242e1a07f878-ab15865446-4k` | Shizuku + `CVE-2026-98260` | `v0.3.4+` | **Verificado en esta unidad** |
| ColorOS 17 (`17.0.1.200`) | `6.12.69-android16-6-g5fd39602326e-ab16372235-4k` | Shizuku + `Shark-en` | **`v0.4.2`** | Docs / XDA `4812001` #17 |

> Si tu unidad CN ya está en `17.0.1.200`, debes usar `v0.4.2` (`v0.3.4` devolverá `Kernel mismatch`).

---

## 2. Riesgos Críticos y Fallos Reales Detectados

1. **Flashear paquete CN2EU de ColorOS 16 sobre ColorOS 17 → Hard-brick / Pantalla negra en Paso 7**: Desde ColorOS 17 usa siempre un paquete de **ColorOS 17** (`CN2EU 17.0.1.200`) y compara antes los índices ARB.
2. **Error en el Paso 5 ("Flash ABL?") → Pérdida de GBL / Fastboot**: La pantalla de sideload de OrangeFox puede no desplazarse automáticamente; tras pulsar `Vol+` una vez en el Paso 4 espera 1–2 s y en el Paso 5 pulsa **`Vol- (NO)`** para ver `Keeping the current ABL`.
3. **Nunca omitir el Paso 7 (Reboot Recovery) tras redimensionar GPT**: Reinicia a Recovery para recargar la tabla GPT antes de ejecutar **Format Data** y arrancar Android.
4. **Nunca ejecutar `fastboot flashing lock` sin restaurar todo a stock**: Dejar OrangeFox, `init_boot` parcheado o GBL en `efisp` impedirá el arranque.
5. **Otros detalles prácticos**: `gbl-chainload 2.3.4` omite el diálogo de confirmación al desbloquear (`WARNING: data wipe skipped`); verifica con `fastboot oem device-info` y reinicia a bootloader (`fastboot reboot bootloader`). En OrangeFox desmarca `Reflash OrangeFox after flashing a ROM` y nunca flashees el ZIP CN2EU desde `/sdcard` (usa `adb sideload` o USB OTG).

---

## 3. Lista de Verificación Previa al Flasheo ("Cero Suposiciones")

1. Comprobar `ro.boot.prjname`, `uname -r` exacto, `ro.boot.slot_suffix` y estado de bloqueo vía ADB.
2. Verificar `SHA256SUMS` y permisos del código fuente antes de instalar herramientas.
3. Hacer copia de seguridad de solo lectura de `xbl_a/b`, `xbl_config_a/b`, `abl_a/b`, `efisp`, `recovery_a/b`, `persist`, `modemst1/2`, `fsg`, `fsc` y `oplusreserve1` con `SHA256SUMS.txt`.
4. Comparar el índice ARB MBN v7 en los segmentos Hash ELF (`((p_flags >> 24) & 7) == 2`, Metadata v2/v3 `+8` = `anti_rollback_version`, `+136` = `oem_id == 0x51`) asegurando `ARB destino >= ARB dispositivo`.
5. Revisar `update-binary`, confirmar que `super.img` esté guardado como `STORED` (`compress_type == 0`), magic Sparse `0xed26ff3a` y tamaño expandido de `20,451,426,304` bytes.
6. Verificar `init_boot.img` (`8 MiB`, `ANDROID!` Header v4, `kernel_size == 0`, `kernelsu.ko` + `vermagic` correcto) y comprobar en Fastboot `unlocked == yes`, `current-slot` y `partition-size:init_boot_<slot> == 0x800000`.

---

## 4. Rutas Tras Conversión y Guía para Futuras OTA

- **Ruta A (Mantener Desbloqueado + Root — Usada en esta unidad)**: Confirmar slot activo (`_a` tras CN2EU), parchear `init_boot.img` stock EU `17.0.1.200`, flashear en `init_boot_a` y guardar el `init_boot.img` stock en PC. Para Play Integrity: reconstruir `efisp` `mode-2` para `17.0.1.200` o usar pila de software (SukiSU Umount + Zygisk + `PlayIntegrityFork` + `Tricky Store`).
- **Ruta B (Rebloqueo Limpio — Reportado en XDA `4812001` #17, no probado por el autor)**: Restaurar `init_boot`, `recovery_a/b` y `abl_a/b` stock de la misma versión EU → `fastboot erase efisp` → `fastboot flashing lock` → Format Data en Recovery stock. *(Omitir cualquier paso impide el arranque; actualizar luego a un kernel sin exploit puede impedir volver a desbloquear).*
- **Orden Seguro para Full OTA (Manteniendo Root + GBL)**: Desactivar actualizaciones automáticas y usar solo **OTA completa (Full OTA) EU** (nunca OTAs incrementales). Al llegar al 100% (**sin reiniciar aún**): 1) En SukiSU/KSU: **Instalar → Instalar en slot inactivo** → 2) Ejecutar Action del módulo **X9U OTA Keep ABL** y verificar `ABL_VERIFY_OK` + `EFISP_PE_HEADER_OK` → 3) Reiniciar. Si el nuevo slot falla, A/B vuelve al slot anterior o usa `fastboot set_active <slot_anterior> && fastboot reboot` en GBL.
- **Grandes actualizaciones (ej. futuro ColorOS 18)**: Esperar reportes de la comunidad sobre ARB y compatibilidad `xbl ↔ abl` antes de reutilizar `abl 16.0.6`.

---

## Preguntas Frecuentes (FAQ)

### Q1: ¿Se puede flashear el antiguo paquete CN2EU de ColorOS 16 sobre ColorOS 17 (`PMA110`)?
**No — provoca hard-brick o pantalla negra en el Paso 7.** Desde ColorOS 17 debes usar un paquete de ColorOS 17 (`CN2EU 17.0.1.200`) y verificar los índices ARB antes de flashear.

### Q2: ¿Qué hago si `x9u-gbl-chainload-app` muestra `Kernel mismatch` en CN `17.0.1.200`?
**Usa `v0.4.2`.** La versión `v0.3.4` solo soporta `17.0.0.106` (`ab15865446`); CN `17.0.1.200` (`ab16372235`) requiere `v0.4.2` (Shizuku + `Shark-en`).

### Q3: ¿Convertir `PMA110_17.0.0.106` a EU `CPH2841_17.0.1.200` activa el anti-rollback (ARB)?
**En ambos firmwares se verificó `ARB=0` (MBN v7, OEM ID `0x51`) en `xbl_config`, `xbl` y `abl`**, sin activar rollback ni quemar fusibles.

### Q4: ¿Por qué no se puede usar Fastboot EU directo y por qué son críticos el Paso 5 y Paso 7?
La partición física `super` CN (`19,671,285,760` B) es menor que la EU (`20,451,426,304` B) y debe redimensionarse primero. En el Paso 5 ("Flash ABL?") elige **`Vol- (NO)`** para conservar GBL/Fastboot; en el Paso 7 haz **Reboot Recovery** para recargar la GPT antes de **Format Data**.

### Q5: ¿Cómo actualizar con Full OTA EU manteniendo Root y GBL?
Desactiva las actualizaciones automáticas y usa solo **Full OTA EU**. Al terminar (**sin reiniciar**), ejecuta **Instalar en slot inactivo** en SukiSU/KSU y restaura `16.0.6 abl` en el slot inactivo antes de reiniciar. (`x9u-ota-keep-abl v1.0` está verificado en sandbox, aún no probado en una Full OTA real.)

### Q6: ¿Se puede volver a bloquear el bootloader (`fastboot flashing lock`) tras CN2EU?
Reportado como funcional en XDA `4812001` #17 (**no probado por el autor**). Antes debes restaurar `init_boot`, `recovery_a/b` y `abl_a/b` stock de la misma versión EU y ejecutar `fastboot erase efisp`.

---

## 5. Créditos y Referencias

- `koaaN/x9u-gbl-chainload-app`: https://github.com/koaaN/x9u-gbl-chainload-app
- `1vivy/gbl-chainload`: https://github.com/1vivy/gbl-chainload
- `Dere3046/arb_inspector`: https://github.com/Dere3046/arb_inspector
- `RikkaApps/Shizuku`: https://github.com/RikkaApps/Shizuku
- `SukiSU-Ultra/SukiSU-Ultra`: https://github.com/SukiSU-Ultra/SukiSU-Ultra
- Foro XDA OPPO Find X9 Ultra: https://xdaforums.com/f/oppo-find-x9-ultra.13022/

---

## 6. Descarga del Módulo y Compilación Propia

> **Estado: `Experimental / Sandbox-Verified`**
> `x9u-ota-keep-abl` superó 10 pruebas en host y pruebas de casos límite y fallos en sandbox Android `mksh` + `Toybox` (desbordamiento de enteros 32-bit, bloqueo ARB=1, protección contra ejecución simultánea y lectura sin caché), pero **aún no se ha ejecutado en una Full OTA real en el dispositivo**.

- **Descarga Directa**: Obtén `x9u-ota-keep-abl-v1.0.zip` y verifica `SHA256SUMS.txt` (`3d79c8b25d16cd2c1c7d28e420f345e61e5d0f0de8968346ba917b94bf1efde7`) en [GitHub Releases (`v1.0`)](https://github.com/kizaki-R/oppo-find-x9-ultra-coloros17-cn2eu-note/releases/latest).
- **Compilar desde código**: Con `16.0.6 abl.img` verificado (`278328` bytes, SHA-256 `4ad7f1db0c92f0a358e28bf18170a20533011299827d8d9a25cffd2218f1415d`), ejecuta:

```bash
python scripts/build-module.py /path/to/abl.img
```
