# Valdrya: downloads

> Valdrya é o novo nome do jogo que antes se chamava Eldria. Versões até a 0.1.26 saíram com o nome antigo.

Baixe a versão mais nova em **[Releases](https://github.com/amagnata/eldria-downloads/releases/latest)**:

- **Windows:** `Valdrya-Setup-<versão>.exe`. Abra e instale. Se o Windows avisar "O Windows protegeu o computador", clique em *Mais informações* e *Executar assim mesmo*.
- **Android:** `Valdrya-<versão>.apk`. Baixe no celular, abra o arquivo e toque em *Instalar* (o Android pede para permitir instalar apps desta fonte).
- **iPhone:** abra https://valdrya-rpg.pages.dev no Safari e toque em *Compartilhar > Adicionar à Tela de Início*. Ou `Valdrya-<versão>-iphone-sem-assinatura.ipa`, para instalar com Sideloadly/AltStore.
- **Console portátil (R36S, XF35H e parecidos, com PortMaster):** `Valdrya-<versão>-portmaster.zip`. Abra o zip e copie `Valdrya.sh` e a pasta `valdrya` para a pasta `ports` do console.

O jogo avisa sozinho quando sai uma versão nova, e você escolhe quando atualizar. Seu jogo salvo continua.

Este repositório só guarda os arquivos para baixar; o código do jogo fica em outro repositório, privado.
`kit/` tem o que monta cada versão: o jogo já compilado (`kit/dist-app/`) e os projetos dos apps
(Windows, Android, iPhone). Ele chega sozinho a cada atualização do jogo, e o workflow "Publicar
versão" monta os três apps e o pacote do console e cria a release. `console/motor/` guarda o motor do
console portátil ([Powerboat](https://github.com/Knifethrower/powerboat), licença MIT) já compilado, com as licenças.
