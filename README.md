# Projeto Mind

Ação 3D em terceira pessoa, feita em **Godot 4.8**: hordas de goblins e orks saem de portões abertos nos cantos de uma praça gótica, à noite e sob chuva.
Duas classes, seis armas, quatro dificuldades. É a evolução de um protótipo em Three.js: as regras de movimento e de espada são as mesmas; todo o resto foi feito de novo.

![O Guerreiro no meio de uma horda](docs/hordas.jpg)

| | |
|---|---|
| ![Missa do Eclipse, o especial do Mago](docs/eclipse.jpg) | ![Réquiem Carmesim, o especial do Guerreiro](docs/requiem.jpg) |
| ![Senhor da Guerra, o chefe ork](docs/chefe.jpg) | ![Escolha dos quatro portões de dificuldade](docs/portoes.jpg) |
| ![Arsenal com as classes Guerreiro e Mago](docs/arsenal.jpg) | ![Menu principal em uma janela ogival](docs/menu.jpg) |

## Jogar

Baixe na página de [**Releases**](https://github.com/dynasmon/projeto-mind/releases/latest), extraia e abra o executável:

| Sistema | Arquivo | O que abrir |
|---|---|---|
| Linux (x86_64) | `ProjetoMind-1.2.0-linux-x86_64.tar.gz` | `ProjetoMind.x86_64` |
| Windows 10/11 (x86_64) | `ProjetoMind-1.2.0-windows-x86_64.zip` | `ProjetoMind.exe` |

Mantenha o arquivo `.pck` na mesma pasta do executável. Nada precisa ser instalado.
O executável do Windows não tem assinatura digital: se o SmartScreen avisar, escolha **Mais informações → Executar assim mesmo**.

**Requisitos mínimos do Godot 4.8:** Windows 10 ou Linux lançado depois de 2018, processador x86_64 com SSE4.2 e placa com Vulkan 1.0
(integradas a partir da Intel HD 510). Sem Vulkan, o jogo cai sozinho para OpenGL 3.3; para forçar, use `ProjetoMind --rendering-method gl_compatibility`.
A documentação do Godot recomenda uma GTX 1050, RX 460 ou melhor para o renderizador usado aqui.
Sem placa de vídeo (em uma máquina virtual, por exemplo) o jogo abre, mas roda a poucos quadros por segundo.

Na primeira execução o jogo mede a placa de vídeo e escolhe a qualidade; durante a partida, a resolução dinâmica reduz os pixels 3D sempre que o desempenho cai abaixo de 60 FPS. Tudo pode ser mudado em **Opções**.

## Hordas

**Jogar** abre a escolha do portão. A classe e a arma podem ser trocadas no arsenal a qualquer momento, até no meio da luta.

| Portão | Hordas | Inimigos ao mesmo tempo | Atacam juntos | Força dos inimigos |
|---|---|---|---|---|
| **E · Vigília** | 5 | até 6 | 1, mais 1 à distância | golpes e vida reduzidos |
| **C · Penitência** | 6 | até 9 | 2, mais 1 à distância | normal |
| **A · Martírio** | 7 | até 13 | 3, mais 2 à distância | mais vida, mais dano, mais rápidos |
| **S · Apocalipse** | 8 | até 18 | 4, mais 2 à distância | o dobro de monstros e golpes brutais |

Cada classe de inimigo tem corpo, ritmo e golpes próprios. Todo ataque é avisado: a arma sobe, brilha, e as pancadas no chão marcam antes o círculo que vão atingir.

| Inimigo | Papel |
|---|---|
| **Goblin Ladino** | rápido e frágil; duas adagas, bote de longe, recua quando é atacado |
| **Goblin Lanceiro** | alcance maior, estocada e varrida de lança |
| **Goblin Xamã** | mantém distância; orbes que perseguem e pragas no chão (um golpe seu desfaz o orbe) |
| **Ork Bruto** | presas à mostra e clava de pregos; lento, resistente, derruba com a pancada |
| **Ork Berserker** | dois machados, salta sobre você e entra em fúria com pouca vida |
| **Senhor da Guerra** | o chefe da última horda; terremoto, salto com onda de choque e um rugido que chama reforços |

Inimigos mortos soltam essência, que devolve vida. No fim, uma nota de D a SSS resume estilo, combo, tempo e golpes sofridos.
O **Treino** continua separado: bonecos que não revidam e uma lista de lições para cada classe.

## Classes

**Guerreiro** (130 de vida): três espadas, da mais rápida à mais pesada, e duas pistolas.

**Mago** (115 de vida): três focos, cada um com tema, combo, quatro magias e um disparo contínuo próprios.

| Foco | Tema | Como luta | Magias |
|---|---|---|---|
| **Cajado do Eclipse** | lua | longe, acerta grupos; as luas em órbita seguram parte do dano | Colunas de Luar, Órbita Lunar, Chuva de Vitrais, Sol Negro |
| **Anel da Rosa** | sangue | meia distância, muitos golpes, devolve parte do dano em vida | Empalar, Valsa Carmesim, Correntes do Penitente, Lança Escarlate |
| **Manopla da Tempestade** | trovão | de perto; a descarga salta entre inimigos e o aço absorve parte do dano | Queda do Raio, Passo do Trovão, Gaiola de Raios, Mão do Abismo |

**Especial (R):** cada golpe junta pontos, e quanto maior a classificação de estilo, mais pontos vale. Com 100, a classe libera o seu:
o **Réquiem Carmesim** do Guerreiro apaga as cores do mundo e corta tudo o que está em volta; a **Missa do Eclipse** do Mago ergue uma catedral de luz, puxa a horda para o centro e derruba o sol negro sobre ela.

## Controles

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Mover / olhar | WASD / mouse | analógicos |
| Correr | Shift | LT |
| Pular, pulo duplo, saltar da parede | Espaço | A |
| Agachar | Ctrl (segurar) ou C (alternar) | R3 |
| Esquiva | E | B |
| Combo | botão esquerdo | X |
| Iniciador | E, depois botão esquerdo | B, depois X |
| Pistolas ou disparo contínuo do foco (segurar) | botão direito | RT |
| Habilidades ou magias | 1 / 2 / 3 / Q | RB / LB / ↑ / Y |
| **Especial** (100 pontos) | R | L3 |
| Trocar de arma | roda do mouse | ← → |
| Arsenal, classe e aparência | I ou Tab | Back |
| Pausa | Esc | Start |

Extras: `F2` esconde a interface, `F3` mostra o desempenho, `F11` alterna tela cheia, `K` mostra o esqueleto e `L` liga ou desliga o apoio dos pés.
Teclas e botões do mouse podem ser trocados em **Opções → Controles**.

## A música acompanha o combo

O tema das lutas foi gravado em oito arranjos que tocam juntos, no mesmo compasso. Fora de combate só se ouve o lento, com piano, violoncelo, órgão e coro.
Conforme a classificação de estilo (D a SSS) ou a sequência de golpes sobe, entram guitarra limpa, bateria, distorção, bumbo duplo e, no topo, metal rápido com solos e coro.
Cada subida cai exatamente na batida, com um impacto; quando o combo esfria, a música desce um nível por compasso até voltar ao lento.

| Nível | Estilo | ou golpes seguidos | O que se ouve |
|---|---|---|---|
| 0 | sem classificação | 0 | piano, violoncelo, órgão e coro |
| 1 | D | 6 | guitarra limpa e tambores |
| 2 | C | 14 | rock lento |
| 3 | B | 24 | rock com distorção |
| 4 | A | 36 | galope com bumbo duplo |
| 5 | S | 50 | riffs pesados, órgão e coro |
| 6 | SS | 70 | bumbo contínuo e guitarras dobradas |
| 7 | SSS | 95 | metal rápido, solos e coro completo |

## O que veio do original e o que é novo

- **Mantido número por número:** velocidades, pulo, esquiva, janela do Iniciador, combo de três golpes com fila, dano, alcance, arcos, recargas, cadência das pistolas, tempo de queda e reaparição dos bonecos, câmera sobre o ombro, três espadas, coldre e trocas de roupa.
- **Planejado no original e agora implementado:** pulo duplo, agarrar a parede e saltar dela.
- **Novo:** hordas com seis classes de inimigos, classe Mago com três focos, ataques especiais, quatro dificuldades, guardas próprias por arma (duas mãos na espada de 2 m, apoio no ombro na pesada), medidor de estilo (D a SSS), lições de treino para cada classe, golpes no ar, ajuda de mira opcional, sobretudo com física de tecido, interface gótica com ornamentos modelados em 3D, controle com vibração, opções de acessibilidade, trilha própria que acompanha o combo e ajuste automático de qualidade.

## Abrir o projeto

1. Baixe o Godot 4.8 (versão padrão, sem .NET) em https://godotengine.org/download.
2. No gerenciador de projetos, escolha **Importar** e aponte para o `project.godot` deste repositório.
3. A primeira abertura leva alguns minutos importando texturas. Depois, `F5` roda o jogo.

### Onde mexer

| Quero mudar… | Arquivo |
|---|---|
| Dano, alcance, velocidade e golpes de uma arma | `data/weapons/*.tres` (abre no Inspetor) |
| Movimento, pulo, esquiva | propriedades exportadas em `scripts/player/player.gd` |
| Vida, velocidade, ataques e avisos de um inimigo | `data/enemies/*.tres` (ou `tools/build_enemies.gd`, que gera todos) |
| Dificuldades: hordas, quantidade, dano | `RANKS` em `scripts/horde/horde.gd` |
| Recargas das habilidades do Guerreiro | `SKILLS` em `scripts/combat/warrior.gd` |
| Dano, área e recarga das magias | `data/weapons/staff.tres`, `ring.tres` e `glove.tres` |
| Quantos pontos o especial pede | `scripts/combat/combat.gd` |
| Câmera | `scripts/player/camera_rig.gd` |
| Vida e modelo dos bonecos | metadados `hp` e `modelo` em `scenes/world.tscn` → `Marcadores` |
| Luz, névoa e céu | `scenes/env_night.tres` e `scenes/world.tscn` |
| Som de cada ação | `BANK` em `scripts/core/sfx.gd` e `assets/audio/sfx/` |
| Quantos golpes cada nível da música pede | `HITS_FOR` em `scripts/core/game.gd` |
| Ritmo das trocas de música | `scripts/core/conductor.gd` |
| Cores, fontes e molduras da interface | `scripts/ui/ui_kit.gd` e `assets/ui/gothic/` |

### Organização

```
scenes/          cena principal, praça, jogador e boneco
scripts/core/    configurações, estado do jogo, som, regência da música e ligação entre regras e efeitos
scripts/player/  movimento, câmera, animação, IK e roupas
scripts/combat/  regras de combate, Guerreiro, Mago, especiais e bonecos
scripts/enemies/ inimigos: decisões, ataques, reação aos golpes e maldições do xamã
scripts/horde/   hordas, portões e revezamento dos ataques
scripts/fx/      efeitos reutilizáveis e rastro da lâmina
scripts/world/   clima, relâmpagos e níveis de qualidade
scripts/ui/      menus, HUD, inventário e opções
shaders/         chão molhado, chuva, vitrais, tecidos, pele, armas e efeitos
data/            armas, golpes e inimigos editáveis
tests/           testes automáticos de jogabilidade
tools/           geradores (materiais, praça, dados, ícones) e os robôs de equilíbrio e de caça a erros
```

Os modelos em `assets/` são glTF e abrem direto no Blender.

As regras (`Combat`, `Player`) só emitem sinais. Som, efeitos, tremor e pausa de impacto reagem em `scripts/core/presentation.gd`,
então dá para trocar a apresentação sem tocar na jogabilidade.

## Testes

```
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```

O comando sai com código 1 se algo falhar. Para rodar só um grupo: `-- --so=combo`.

Para comparar armas e dificuldades com números, um robô joga as hordas em tempo acelerado e imprime dano por segundo, vida perdida e nota:

```
godot --headless --fixed-fps 60 --path . -s res://tools/balance.gd -- sword_2m,staff,ring,glove 1 2 0.6
```

Para caçar o que os testes não preveem, outro robô aperta teclas ao acaso, troca de classe, pausa e volta ao menu no meio dos golpes, e confere a cada quadro se o jogo continua são (o número é a semente):

```
godot --headless --fixed-fps 60 --path . -s res://tools/monkey.gd -- 1 120
```

## Exportar

Instale os modelos de exportação da versão 4.8 (**Editor → Gerenciar Modelos de Exportação**) e use:

```
mkdir -p ../builds/linux ../builds/windows
godot --path . --export-release "Linux"
godot --path . --export-release "Windows"
```

Sem `--headless` os shaders já saem compilados no pacote, o que encurta o primeiro carregamento.

## Licenças

O código e os recursos criados para este projeto (catedral, prédios, armas, armaduras dos inimigos, bonecos, efeitos, interface e composição musical) estão sob a licença [MIT](LICENSE).

Os recursos de terceiros **não** são cobertos por ela: cada um mantém a licença listada em [CREDITOS.md](CREDITOS.md).
Alguns cabelos, o sobretudo, as botas e as gravações de bateria e guitarra são CC BY e exigem que a atribuição acompanhe o jogo.
