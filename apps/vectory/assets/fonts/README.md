# Fuentes del editor

`InterVariable.ttf` mantiene el asset original del Lab. `InterTextBold.ttf`
es su instancia estática a peso 700 y tamaño óptico por defecto (14), generada
con `tools/generate_text_font.py` y fontTools 4.66.1. Ambas conservan la licencia
[SIL OFL](LICENSE-Inter.txt) de los autores de Inter.

La interfaz usa Inter variable. El texto del documento usa `VectoryText`, alias
de la instancia estática, para que letras y contornos derivados compartan la
misma geometría. El núcleo recibe los bytes desde un adaptador de assets; no
lee archivos ni depende de Flutter.
