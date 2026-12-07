# scripts

## `package-dmg.sh`

Crea el DMG de distribución de kping a partir de una app macOS ya exportada, firmada con Developer ID y notarizada (Xcode → *Distribute App* → *Developer ID*).

### Requisitos

- App exportada en `~/Downloads/kpingApp.app` (o indicar `KPING_APP`).
- Identidad `Developer ID Application` en el llavero. Por defecto se usa `642A9BD5DBAEA0622E387D1C6620428C31E0E127`; se puede cambiar con `KPING_DMG_SIGN_IDENTITY`.
- Perfil de `notarytool` para notarizar el DMG. Por defecto se reutiliza `kancerbero-notary`; se puede cambiar con `NOTARY_PROFILE`.
- Herramientas: `swift`, `hdiutil`, `osascript`, `codesign`, `ditto`, `sips`, `shasum`, `security`, `xcrun`, `lipo`, `python3`.

### Uso

```sh
./scripts/package-dmg.sh
```

Con variables:

```sh
KPING_APP="$HOME/Downloads/kpingApp.app" \
NOTARY_PROFILE=kancerbero-notary \
./scripts/package-dmg.sh
```

Salida por defecto: `${TMPDIR:-/tmp}/kping-release-<version>/kpingApp-macOS-<version>.dmg`.

El script valida que la app sea Developer ID, que esté notarizada y stapled, crea el DMG con fondo y layout de Finder, lo firma, lo notariza con `notarytool`, lo grapa y verifica el resultado.

### Variables

| Variable | Efecto |
| --- | --- |
| `KPING_APP` | Ruta de la app notarizada (por defecto `~/Downloads/kpingApp.app`). |
| `KPING_VERSION` | Si se indica, exige que la versión de la app coincida. |
| `KPING_DMG_OUT_DIR` | Directorio de salida del DMG. |
| `KPING_DMG_BACKGROUND` | PNG de fondo. Si no existe, se genera con `lib/dmg-background.swift`. |
| `NOTARY_PROFILE` | Perfil de `notarytool` (por defecto `kancerbero-notary`). |
| `KPING_DMG_SIGN_IDENTITY` | Huella SHA-1 de la identidad Developer ID para firmar el DMG. |
| `KPING_DMG_DEV=1` | Firma sin notarizar ni grapar. Solo para pruebas; no distribuir. |
| `KPING_DMG_SKIP_LAYOUT=1` | No configura el layout de Finder. Útil si se deniega el permiso de Automatización. |

### Notas

- El layout de Finder requiere autorizar Terminal/IDE en *Ajustes del Sistema → Privacidad y seguridad → Automatización*.
- Para regenerar el fondo manualmente:

```sh
swift scripts/lib/dmg-background.swift scripts/background.png
```
