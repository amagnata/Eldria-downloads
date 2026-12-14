#!/usr/bin/env bash
# Posta um anúncio no Discord da comunidade pelo webhook em DISCORD_WEBHOOK_URL.
#
#   anunciar.sh versao <tag>                  anuncia a release <tag> deste repositório
#   anunciar.sh novidade <titulo> <texto> [link]   anuncia uma novidade avulsa (ex.: só o site mudou)
#
# DISCORD_CARGO_ID (opcional, variável do repositório): id do cargo a marcar, ex. "Avisos de atualização".
# Sem DISCORD_WEBHOOK_URL o script só avisa e sai sem erro, para não quebrar a publicação.
set -euo pipefail

SITE="https://eldriarpg.netlify.app"
SITE_OFICIAL="https://eldoriaoficial.netlify.app/"
COR=15105570          # dourado
NOME="Eldria"

if [ -z "${DISCORD_WEBHOOK_URL:-}" ]; then
  echo "::warning::Segredo DISCORD_WEBHOOK_URL não configurado; nada foi postado no Discord."
  exit 0
fi

# Marca o cargo de avisos só se ele foi configurado; nunca marca @everyone.
cargo="${DISCORD_CARGO_ID:-}"
if [[ "$cargo" =~ ^[0-9]+$ ]]; then
  mencao="<@&$cargo> "; permitidas=$(jq -nc --arg r "$cargo" '{parse: [], roles: [$r]}')
else
  mencao=""; permitidas='{"parse": []}'
fi

tipo="${1:-}"; shift || true

case "$tipo" in
  versao)
    tag="$1"
    rel=$(gh api "repos/$GITHUB_REPOSITORY/releases/tags/$tag")
    versao="${tag#v}"
    notas=$(jq -r '.body // ""' <<<"$rel")
    url=$(jq -r '.html_url' <<<"$rel")
    exe=$(jq -r '[.assets[] | select(.name|endswith(".exe"))][0].browser_download_url // empty' <<<"$rel")
    apk=$(jq -r '[.assets[] | select(.name|endswith(".apk"))][0].browser_download_url // empty' <<<"$rel")
    ipa=$(jq -r '[.assets[] | select(.name|endswith(".ipa"))][0].browser_download_url // empty' <<<"$rel")
    [ -n "$notas" ] || notas="Versão nova no ar."
    links="🌐 **Navegador:** [jogar agora]($SITE)"
    [ -n "$exe" ] && links="$links"$'\n'"🖥️ **Windows:** [baixar o instalador]($exe)"
    [ -n "$apk" ] && links="$links"$'\n'"📱 **Android:** [baixar o APK]($apk)"
    [ -n "$ipa" ] && links="$links"$'\n'"🍎 **iPhone:** [baixar o .ipa]($ipa) (instale com Sideloadly/AltStore) ou abra o site no Safari e adicione à Tela de Início"
    links="$links"$'\n'"🌟 **Site oficial:** [tudo sobre o jogo]($SITE_OFICIAL)"
    links="$links"$'\n'"Quem já tem o app recebe o aviso de atualização ao abrir o jogo."
    payload=$(jq -n --arg t "⚔️ Eldria $versao chegou!" --arg d "$notas" --arg u "$url" \
      --arg l "$links" --arg n "$NOME" --argjson c "$COR" --arg m "$mencao" --argjson a "$permitidas" '{
        username: $n,
        content: ($m + "Nova versão do **Eldria** no ar! 🎉"),
        allowed_mentions: $a,
        embeds: [{
          title: $t, url: $u, color: $c,
          description: ($d | .[0:3500]),
          fields: [{name: "Onde jogar", value: $l}],
          footer: {text: "Eldria • atualizações"},
          timestamp: (now | todate)
        }]
      }')
    ;;
  novidade)
    titulo="$1"; texto="$2"; link="${3:-}"
    [ -n "$link" ] || link="$SITE"
    payload=$(jq -n --arg t "$titulo" --arg d "$texto" --arg u "$link" --arg n "$NOME" \
      --argjson c "$COR" --arg m "$mencao" --argjson a "$permitidas" '{
        username: $n,
        allowed_mentions: $a,
        embeds: [{
          title: $t, url: $u, color: $c,
          description: ($d | .[0:3500]),
          footer: {text: "Eldria • novidades"},
          timestamp: (now | todate)
        }]
      } + (if $m == "" then {} else {content: ($m + "Novidade no **Eldria**!")} end)')
    ;;
  *)
    echo "uso: anunciar.sh versao <tag> | novidade <titulo> <texto> [link]" >&2
    exit 2
    ;;
esac

# Confere o formato sem mostrar o token: https://discord.com/api/webhooks/<número>/<token>.
url="$(printf '%s' "$DISCORD_WEBHOOK_URL" | tr -d '[:space:]')"
if ! [[ "$url" =~ ^https://(canary\.|ptb\.)?discord(app)?\.com/api/(v[0-9]+/)?webhooks/[0-9]+/[A-Za-z0-9_-]+$ ]]; then
  host=$(sed -E 's#^[a-z]+://([^/]*).*#\1#' <<<"$url")
  partes=$(tr -cd '/' <<<"$url" | wc -c)
  echo "::error::DISCORD_WEBHOOK_URL não parece um webhook do Discord (host: ${host:-?}, barras: $partes, tamanho: ${#url}). Copie de novo em Canal > Integrações > Webhooks > Copiar URL do webhook."
  exit 1
fi

# Webhook com ?wait=true devolve a mensagem criada; erro HTTP faz o passo falhar.
curl -fsS -H "Content-Type: application/json" -d "$payload" "${url}?wait=true" >/dev/null
echo "Anúncio postado no Discord."
