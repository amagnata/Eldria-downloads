# Eldria: downloads

Baixe a versão mais nova em **[Releases](https://github.com/amagnata/eldria-downloads/releases/latest)**:

- **Windows:** `Eldria-Setup-<versão>.exe`. Abra e instale. Se o Windows avisar "O Windows protegeu o computador", clique em *Mais informações* e *Executar assim mesmo*.
- **Android:** `Eldria-<versão>.apk`. Baixe no celular, abra o arquivo e toque em *Instalar* (o Android pede para permitir instalar apps desta fonte).
- **iPhone:** abra https://eldriarpg.netlify.app no Safari e toque em *Compartilhar > Adicionar à Tela de Início*. Ou `Eldria-<versão>-iphone-sem-assinatura.ipa`, para instalar com Sideloadly/AltStore.

O jogo avisa sozinho quando sai uma versão nova, e você escolhe quando atualizar. Seu jogo salvo continua.

Este repositório só guarda os arquivos para baixar; o código do jogo fica em outro repositório, privado.
`kit/` tem o que monta cada versão: o jogo já compilado (`kit/dist-app/`) e os projetos dos apps
(Windows, Android, iPhone). Ele chega sozinho a cada atualização do jogo, e o workflow "Publicar
versão" monta os três apps e cria a release.
