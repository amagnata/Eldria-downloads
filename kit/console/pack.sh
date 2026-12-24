#!/usr/bin/env bash
# Monta os arquivos do console portátil de uma versão:
#   pack.sh <dist-console> <pasta port> <pasta do motor> <versão> <notas.md ou -> <saída>
# A pasta do motor tem powerboat.aarch64.xz, motor.txt (o nome da versão dele) e licenses/.
# Saem: Valdrya-<v>-portmaster.zip (instalação), e o que o console baixa para se atualizar:
# valdrya-console.txt (a ficha), valdrya-console-jogo.tar.gz e valdrya-console-motor.tar.gz.
set -euo pipefail
dist=$(realpath "$1"); port=$(realpath "$2"); motor=$(realpath "$3"); v="$4"; notas="$5"; mkdir -p "$6"; out=$(realpath "$6")
[ "$notas" = - ] || notas=$(realpath "$notas")
[ -f "$dist/index.html" ] || { echo "Falta $dist/index.html: rode npm run build:console"; exit 1; }
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
g="$t/valdrya"
mkdir -p "$g/conf"
cp -r "$dist" "$g/jogo"; printf '%s\n' "$v" > "$g/jogo/versao.txt"
cp "$port"/valdrya/* "$g/"
xz -dc "$motor/powerboat.aarch64.xz" > "$g/powerboat.aarch64"; chmod +x "$g/powerboat.aarch64"
cp "$motor/motor.txt" "$g/"; cp -r "$motor/licenses" "$g/licenses"
# Guarda a pasta do save no zip, que não leva pasta vazia em todo descompactador.
echo "O jogo salvo fica nesta pasta. Não apague." > "$g/conf/LEIA-ME.txt"
tgz() { tar --owner=0 --group=0 --sort=name -C "$g" -czf "$out/$1" "${@:2}"; }
tgz valdrya-console-jogo.tar.gz jogo run.sh atualizar.sh
tgz valdrya-console-motor.tar.gz powerboat.aarch64 motor.txt licenses
cp "$port/Valdrya.sh" "$port/port.json" "$port/gameinfo.xml" "$port/README.md" "$t/"
chmod +x "$t/Valdrya.sh"
rm -f "$out/Valdrya-$v-portmaster.zip"
(cd "$t" && zip -qr "$out/Valdrya-$v-portmaster.zip" Valdrya.sh valdrya port.json gameinfo.xml README.md)
{
  echo "versao=$v"
  for p in jogo motor; do
    f="$out/valdrya-console-$p.tar.gz"
    echo "${p}_tamanho=$(wc -c < "$f")"; echo "${p}_sha256=$(sha256sum "$f" | cut -d' ' -f1)"
  done
  echo "motor=$(cat "$motor/motor.txt")"
  # Notas curtas, sem a marcação que a letra do jogo não desenha.
  NOTAS=$([ "$notas" = - ] || cat "$notas") V="$v" node -e '
    const notes = (process.env.NOTAS || "").replace(/[*#`_]/g, "").replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").trim().slice(0, 600);
    console.log("json=" + JSON.stringify({ version: process.env.V, notes }));'
} > "$out/valdrya-console.txt"
ls -la "$out"
