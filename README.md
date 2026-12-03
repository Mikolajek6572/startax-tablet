# Startax OS (tablet)

Pulpit **Startax OS** dla Lenovo Tab M10 FHD Plus (TB-X606X) na bazie Ubuntu Touch (Halium 9).
Menu krzyzowe albo kafelki, kolory zielono-mietowo-czerwone, logowanie kontem Jajferkag.

- `shell/` - pulpit (QML), to idzie w aktualizacjach
- `bootstrap/` - ladowarka w systemie: laduje najnowsza wersje z `~/startax/shell/<wersja>/`, a jak sie nie da - wbudowana
- `updater/` - program aktualizacji (Python 3.5, tylko 127.0.0.1:8765): sprawdza wydania co 6 h, pobiera `startax-shell-<wersja>.tar.gz`, sprawdza sume SHA-256 z GitHuba i podmienia pulpit

Nowa wersja: zmien `version` w `shell/startax.qml`, potem `bash tools/wydanie.sh X.Y.Z "co nowego"`.

Gadajka: `shell/gadajka.qml` - komunikator Jajferkag (serwery, kanaly tekstowe, wiadomosci prywatne) przez `/gd/ws`
serwera jajferkag-api. Otwiera sie z kategorii Jajferkag. Glos i ekran tylko w Gadajce na PC.

System: `tools/patch-unity8.py` + `tools/patch-unity8-v2.py` wbudowuja pulpit w unity8 (`/usr/share/startax/`).
Tablety z obrazem sprzed zmiany nazwy maja jeszcze `/usr/share/sartax/` i `/etc/init/sartax-dev.conf`
(`~/sartax` to tam dowiazanie do `~/startax`).
