# Fuentes

Empaquetadas en la app para que funcione sin internet (no se usa `google_fonts`).

| Archivo | Origen | Licencia |
|---|---|---|
| `Inter-Regular/Medium/SemiBold.ttf` (400/500/600, `opsz=14`) | `ofl/inter/Inter[opsz,wght].ttf` de <https://github.com/google/fonts> | `OFL-Inter.txt` |
| `PlusJakartaSans-SemiBold/Bold/ExtraBold.ttf` (600/700/800) | `ofl/plusjakartasans/PlusJakartaSans[wght].ttf` de <https://github.com/google/fonts> | `OFL-PlusJakartaSans.txt` |

Los archivos estáticos se generaron a partir de las fuentes variables oficiales con
`python -m fontTools.varLib.instancer <fuente> wght=<peso> [opsz=14] --static`, porque Flutter elige el peso
por archivo y no por eje variable.
