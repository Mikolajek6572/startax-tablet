# SartaX OS (tablet)

Pulpit **SartaX OS** dla Lenovo Tab M10 FHD Plus (TB-X606X) na bazie Ubuntu Touch (Halium 9).
Menu krzyzowe albo kafelki, kolory zielono-mietowo-czerwone, logowanie kontem Jajferkag.

- `shell/` - pulpit (QML), to idzie w aktualizacjach
- `bootstrap/` - ladowarka w systemie: laduje najnowsza wersje z `~/sartax/shell/<wersja>/`, a jak sie nie da - wbudowana
- `updater/` - program aktualizacji (Python 3.5, tylko 127.0.0.1:8765): sprawdza wydania co 6 h, pobiera `sartax-shell-<wersja>.tar.gz`, sprawdza sume SHA-256 z GitHuba i podmienia pulpit

Nowa wersja: zmien `version` w `shell/sartax.qml`, potem `bash tools/wydanie.sh X.Y.Z "co nowego"`.
