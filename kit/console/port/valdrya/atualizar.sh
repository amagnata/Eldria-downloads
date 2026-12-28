#!/bin/bash
# Procura versão nova do Valdrya e a baixa quando o jogador pede, enquanto o jogo roda.
#   atualizar.sh <pasta do port> <pasta de recados>
# Fala com o jogo pelos arquivos de src/console/bridge.ts. Só escreve em novo/: quem põe a versão
# no lugar é o run.sh, com o jogo fechado.

DIR="$1"; PONTE="$2"
SITE="${VALDRYA_SITE:-https://github.com/amagnata/eldria-downloads/releases}"
# O Wi-Fi do console demora a ligar: tenta algumas vezes, sem pressa.
TENTATIVAS=8; ESPERA_S=6

fim() { [ -f "$PONTE/fim" ]; }

# baixar <endereço> <arquivo> [segundos no máximo]
baixar() {
  if command -v curl >/dev/null; then curl -fsSL --connect-timeout 10 ${3:+--max-time "$3"} -o "$2" "$1"
  else wget -q -T 20 -O "$2" "$1"; fi
}

# valor <chave>: uma linha "chave=valor" da ficha da versão
valor() { sed -n "s/^$1=//p" "$PONTE/ficha.txt" | head -1; }

# Escreve um recado de uma vez só, para o jogo nunca ler pela metade.
recado() { printf '%s' "$2" > "$PONTE/$1.tmp" && mv "$PONTE/$1.tmp" "$PONTE/$1"; }

procurar() {
  local i s
  for ((i = 0; i < TENTATIVAS; i++)); do
    fim && return 1
    if baixar "$SITE/latest/download/valdrya-console.txt" "$PONTE/ficha.txt" 25 2>/dev/null && [ -n "$(valor versao)" ]; then
      recado versao.json "$(valor json)"
      echo "Versão publicada: $(valor versao); aqui: $(cat "$DIR/jogo/versao.txt")"
      return 0
    fi
    for ((s = 0; s < ESPERA_S; s++)); do fim && return 1; sleep 1; done
  done
  echo "Sem internet: não deu para procurar versão nova"
  return 1
}

# pacote <arquivo> <tamanho> <sha256> <de %> <até %>: baixa, confere e abre em novo/
pacote() {
  local f="$DIR/novo/$1" pid tem
  : > "$f"
  baixar "$SITE/download/v$(valor versao)/$1" "$f" &
  pid=$!
  while kill -0 "$pid" 2>/dev/null; do
    if fim; then kill "$pid"; wait "$pid" 2>/dev/null; return 1; fi
    tem=$(wc -c < "$f" 2>/dev/null || echo 0)
    recado progresso $(($4 + ($5 - $4) * tem / $2))
    sleep 0.5
  done
  wait "$pid" || { echo "Download falhou: $1"; return 1; }
  [ "$(sha256sum "$f" | cut -d' ' -f1)" = "$3" ] || { echo "Arquivo diferente do publicado: $1"; return 1; }
  tar -xzf "$f" -C "$DIR/novo" || { echo "Não deu para abrir: $1 (cartão cheio?)"; return 1; }
  rm -f "$f"
}

atender() {
  rm -rf "$DIR/novo"; mkdir -p "$DIR/novo"
  # O motor só quando mudou: é a parte maior.
  if [ "$(valor motor)" != "$(cat "$DIR/motor.txt")" ]; then
    pacote valdrya-console-motor.tar.gz "$(valor motor_tamanho)" "$(valor motor_sha256)" 0 70 &&
    pacote valdrya-console-jogo.tar.gz "$(valor jogo_tamanho)" "$(valor jogo_sha256)" 70 98
  else
    pacote valdrya-console-jogo.tar.gz "$(valor jogo_tamanho)" "$(valor jogo_sha256)" 0 98
  fi || return 1
  [ -f "$DIR/novo/jogo/index.html" ] && [ -f "$DIR/novo/run.sh" ] || return 1
  sync
  valor versao > "$DIR/novo/completo"
}

# Espera sem abrir um programa a cada vez: com o jogo aberto, cada um tira processador dele.
# (Lê de onde nunca vem nada; se o console não deixar, sleep.)
{ exec 9<> <(:); } 2>/dev/null
pausa() { read -rt "$1" -u 9; [ $? -gt 128 ] || sleep "$1"; } 2>/dev/null

procurar || exit 0
while ! fim; do
  if [ -f "$PONTE/baixar" ]; then
    rm -f "$PONTE/baixar"
    if atender; then recado progresso pronto; else rm -rf "$DIR/novo"; recado progresso erro; fi
  fi
  pausa 0.5
done
