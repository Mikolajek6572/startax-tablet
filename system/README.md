# Startax OS - system (TB-X606X)

Baza: port UBports `lenovo-x606` (Halium 9, Ubuntu Touch 16.04, unity8).

- `jadro/` - defconfig wariantu A (`achilles6_row_call_halium_defconfig`: modem LTE przez CONFIG_MTK_CONN_MD + ECCCI),
  `sartax-kernel.patch` (zmiany w zrodlach jadra halium-9.0), `build.sh` (budowanie w WSL: gcc 4.9 + clang-r353983c)
- `obraz/mod-system3.sh` - sklada `system-startax.img` z obrazu portu: modem (ofono binder slot1), uslugi Startax,
  pulpit + ladowarki, patche unity8 v1-v3 (`../tools/patch-unity8*.py`)
- `obraz/migracja-startax.sh` - przenosi dzialajacy tablet (stary obraz z nazwa SartaX) na Startax bez flashowania
- `obraz/test-unity8-patches.sh` - sprawdza patche na kopii unity8 z obrazu
- `logo/logo-startax.bin` - partycja logo: Startax zamiast Lenovo / Powered by Android (ekrany ladowania bez zmian)
- `tapeta.png` - tlo ekranu startowego

Wgrywanie logo (fastboot: wylaczony tablet, POWER + VOL DOWN):

    fastboot flash logo logo-startax.bin

Nie ruszac nvram / nvdata / proinfo / persist ani preloadera. Powrot: Android 9 (S100109).
