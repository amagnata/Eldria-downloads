#!/bin/bash
# Roda o Valdrya no console e troca de versão quando o jogador pede (docs/console-portatil.md).
# O save fica em conf/, que nenhuma atualização toca; antes de cada troca vai uma cópia para
# conf/copias/. As trocas são só mudanças de nome de pasta, com a versão anterior guardada em
# velho/ até a nova abrir bem: se faltar bateria no meio, a próxima abertura conserta.
# Tudo em funções, com a chamada na última linha: este arquivo também é trocado na atualização.

DIR="${VALDRYA_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)}"
PONTE="${TMPDIR:-/tmp}/valdrya"
PARTES=(jogo powerboat.aarch64 motor.txt run.sh atualizar.sh licenses)
# Uma versão que fecha com erro antes disto não abriu: volta a anterior.
ABRIU_S=15

# Uma troca que ficou pela metade: o que faltar volta de velho/.
consertar() {
  local p
  for p in "${PARTES[@]}"; do
    if [ ! -e "$DIR/$p" ] && [ -e "$DIR/velho/$p" ]; then mv "$DIR/velho/$p" "$DIR/$p"; echo "Consertado: $p"; fi
  done
}

# Põe no lugar o que atualizar.sh deixou pronto em novo/.
instalar() {
  local p
  [ -f "$DIR/novo/completo" ] || return 1
  if [ -f "$DIR/conf/save/webstorage.json" ]; then
    mkdir -p "$DIR/conf/copias"
    cp "$DIR/conf/save/webstorage.json" "$DIR/conf/copias/save-antes-da-$(cat "$DIR/novo/completo").json" || return 1
  fi
  rm -rf "$DIR/velho"; mkdir -p "$DIR/velho"
  for p in "${PARTES[@]}"; do
    [ -e "$DIR/novo/$p" ] || continue
    [ -e "$DIR/$p" ] && mv "$DIR/$p" "$DIR/velho/$p"
    mv "$DIR/novo/$p" "$DIR/$p" || { consertar; return 1; }
  done
  rm -rf "$DIR/novo"
  chmod +x "$DIR/powerboat.aarch64" 2>/dev/null
  sync
  echo "Versão nova no lugar: $(cat "$DIR/jogo/versao.txt")"
}

# A versão nova não abriu: a anterior volta.
desfazer() {
  local p
  for p in "${PARTES[@]}"; do
    [ -e "$DIR/velho/$p" ] || continue
    rm -rf "${DIR:?}/$p"; mv "$DIR/velho/$p" "$DIR/$p"
  done
  rm -rf "$DIR/velho"
  echo "A versão nova não abriu; voltou a $(cat "$DIR/jogo/versao.txt")"
}

# O processador, a placa de vídeo e a memória que os dois dividem (dmc) na velocidade máxima enquanto
# se joga; ao fechar, tudo volta ao que era. Onde o console não deixa mexer, segue como está.
REGULADORES=()
por_regulador() { echo "$2" 2>/dev/null > "$1" || echo "$2" | ${ESUDO:-sudo -n} tee "$1" > /dev/null; } 2>/dev/null
acelerar() {
  local f antes raiz="${VALDRYA_SYS:-/sys}"
  for f in "$raiz"/devices/system/cpu/cpufreq/policy*/scaling_governor "$raiz"/class/devfreq/{*gpu*,dmc*}/governor; do
    [ -r "$f" ] || continue
    antes=$(cat "$f")
    [ "$antes" = performance ] && continue
    por_regulador "$f" performance
    [ "$(cat "$f")" = performance ] && REGULADORES+=("$f=$antes")
  done
  trap desacelerar EXIT
  trap 'exit 1' INT TERM HUP
}
desacelerar() { local r; for r in "${REGULADORES[@]}"; do por_regulador "${r%=*}" "${r##*=}"; done; REGULADORES=(); }

jogar() {
  local ouvinte inicio saida trocou=0
  consertar
  # Baixada numa vez anterior, sem dar tempo de instalar.
  if instalar; then trocou=1; else rm -rf "$DIR/novo"; fi
  # Trocada ao fechar da outra vez: esta é a primeira abertura dela.
  [ -e "$DIR/velho/jogo" ] && trocou=1
  mkdir -p "$DIR/conf"
  export POWERBOAT_DATA_DIR="$DIR/conf" POWERBOAT_PRESENT_FILTER=nearest
  # O desenho anda num núcleo só dele: o jogo não espera a placa de vídeo.
  export POWERBOAT_GL_THREAD=1
  # Com um arquivo conf/medir, os quadros por segundo aparecem no canto de baixo e o log.txt diz a
  # cada poucos segundos quanto tempo cada quadro leva.
  [ -f "$DIR/conf/medir" ] && export POWERBOAT_FRAME_DEBUG=1 POWERBOAT_SHOW_FPS=br
  acelerar
  while :; do
    rm -rf "$PONTE"; mkdir -p "$PONTE"; echo 1 > "$PONTE/ligado"
    bash "$DIR/atualizar.sh" "$DIR" "$PONTE" &
    ouvinte=$!
    inicio=$SECONDS
    "$DIR/powerboat.aarch64" --game "$DIR/jogo"
    saida=$?
    echo 1 > "$PONTE/fim"; wait "$ouvinte"
    if [ "$saida" -ne 0 ] && [ "$trocou" = 1 ] && [ $((SECONDS - inicio)) -lt "$ABRIU_S" ]; then
      desfazer; trocou=0; continue
    fi
    # Fechou com erro logo ao abrir: pode ser a placa de vídeo que não aceita o núcleo separado.
    if [ "$saida" -ne 0 ] && [ -n "${POWERBOAT_GL_THREAD:-}" ] && [ $((SECONDS - inicio)) -lt "$ABRIU_S" ]; then
      echo "Não abriu; tentando sem o núcleo separado para o desenho"
      unset POWERBOAT_GL_THREAD; continue
    fi
    rm -rf "$DIR/velho"; trocou=0
    [ -f "$DIR/novo/completo" ] || break
    instalar || break
    trocou=1
    [ -f "$PONTE/instalar" ] || break   # "Depois (instala ao fechar)"
  done
  rm -rf "$PONTE"
}

jogar; exit
