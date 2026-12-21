# Droidspaces auf dem Galaxy S24 Ultra

Dieses Beispiel gilt für das **SM-S928B, EZK1, Android 14 GKI 6.1.162**.
Es bereitet unprivilegierte Container mit IPv4-NAT und einem ext4-Image vor.
Die [Droidspaces-Anleitung für GKI](https://github.com/ravindu644/Droidspaces-OSS/blob/dev/Documentation/Kernel-Configuration.md#gki-kernels-54-and-newer)
beschreibt die Kernel-Optionen und die ABI-Anforderungen.

## Wenn der Patch schon im Kernel steckt

Im Samsung-Branch `kernel_patches` sind die Änderungen bereits enthalten.
Überspringe dort `apply`. Der Prüfworkflow liest die erzeugte Konfiguration
und prüft ausgewählte ARM64-Objekte. Im späteren vollständigen Build sollte
`verify-image` zusätzlich genau das unkomprimierte `Image` prüfen, das danach
ins Flash-Paket kommt. [AnyKernel3](https://github.com/osm0sis/AnyKernel3)
kommt erst beim Verpacken ins Spiel.

## Auf einen frischen Samsung-Quellbaum anwenden

Der Ordner `kernel_platform` muss unterhalb von `SRC` liegen. Für `apply`
einen eigenen Entwicklungsbranch oder einen frischen CI-Checkout verwenden.
Die folgenden Pfade gehen vom Root der Patchsammlung aus.

```bash
SRC=/pfad/zum/samsung-repo
DS="$PWD/samsung/SM-S928B-EZK1/droidspaces/droidspaces.sh"
"$DS" check "$SRC"
"$DS" apply "$SRC"
git -C "$SRC" diff --stat
```

`check` führt einen Probelauf aus. `apply` prüft ebenfalls zuerst beide
Quellbäume. Ein Konflikt oder ein bereits angewandter Patch bricht diese
Vorprüfung ab. Änderungen werden ausschließlich in `kernel_platform/common`
und `kernel_platform/msm-kernel` vorgenommen.

| Datei in beiden Kopien | Zweck |
| --- | --- |
| `include/linux/sched.h` | Der [vorhandene SYSVIPC-Patch von nullptr-t-oss](../../../common/droidspaces/fix_sysvipc_kabi_6_7_8.patch) nutzt die reservierten Plätze 6, 7 und 8 in `task_struct`. |
| `arch/arm64/configs/gki_defconfig` | Der [EZK1-Patch](0001-enable-droidspaces-gki.patch) aktiviert SYSVIPC, User-Namespaces, devtmpfs und xt_addrtype und entfernt die explizite Abschaltung der PID-Namespaces. |

Beide Patches gehören zusammen. Auf diesem Quellstand sind `PID_NS` und
`IPC_NS` standardmäßig aktiv, wenn ihre Voraussetzungen erfüllt sind.
Darum kontrolliert das Skript die von Kconfig aufgelösten Werte.
Ein fehlendes `CONFIG_USER_NS=y` führt zum Fehler, selbst wenn der
Netzwerkcheck erfolgreich war.

## In einem Workflow verwenden

Das Beispiel setzt einen vorhandenen Samsung-Checkout im Arbeitsverzeichnis
voraus. In einem ungepatchten Branch kann die Option `droidspaces` beide
Patches vor dem Konfigurieren zuschalten. Der folgende Ausschnitt zeigt
die Schritte für diesen Fall.

```yaml
- uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803 # v6
  if: inputs.droidspaces
  with:
    repository: kriz84/kernel_patches
    ref: 49c2ac352fbc9e14257db99e0654dab103b368ca
    path: ds-patches
    persist-credentials: false
- name: Droidspaces für EZK1 vorbereiten
  if: inputs.droidspaces
  run: ds-patches/samsung/SM-S928B-EZK1/droidspaces/droidspaces.sh apply "$GITHUB_WORKSPACE"
```

Lege `droidspaces` unter `on.workflow_dispatch.inputs` als `boolean` mit
`default: false` an. Nach dem eigenen Build werden die Pfade zum erzeugten
`.config` und zum unkomprimierten ARM64-Image benötigt.

```bash
DS="$GITHUB_WORKSPACE/ds-patches/samsung/SM-S928B-EZK1/droidspaces/droidspaces.sh"
"$DS" verify-config "$KERNEL_OUT/.config"
"$DS" verify-image "$GITHUB_WORKSPACE" "$KERNEL_OUT/arch/arm64/boot/Image"
```

Bei optionalen Builds diese Prüfungen ebenfalls mit `if: inputs.droidspaces`
ausführen. Für `verify-image` muss der Kernel seine Konfiguration einbetten
(`CONFIG_IKCONFIG=y`).

## Bisher geprüft

Mit Clang 19 auf ARM64 blieben auf dem untersuchten EZK1-Stand die Größe
von `task_struct` (4.800 Byte), die Ausrichtung (64 Byte) und die Positionen
der Felder außerhalb der Reserve in beiden Kopien gleich. Auch die 14
Symbolversionen aus `kernel/fork.o` stimmten jeweils vor und nach dem Patch
überein. Das ist eine Stichprobe. Die vollständige KMI-Prüfung mit den
Herstellermodulen, der Geräteboot und der Start eines Containers stehen
separat an.
