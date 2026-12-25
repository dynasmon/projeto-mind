# Projeto Mind

Demo de ação 3D em terceira pessoa, feita em **Godot 4.8**: combate com espada e pistolas em uma praça gótica, à noite e sob chuva.
É a reconstrução de um protótipo em Three.js. As regras e os números de combate são os mesmos; cenário, personagem, armas, animação, efeitos, som e interface são novos.

![O personagem na praça, diante da catedral](docs/praca.jpg)

| | |
|---|---|
| ![Combo de espada](docs/combate.jpg) | ![Onda Carmesim](docs/onda.jpg) |
| ![Boneco de treino e postes acesos](docs/treino.jpg) | ![Inventário](docs/inventario.jpg) |

## Jogar

Baixe na página de [**Releases**](https://github.com/dynasmon/projeto-mind/releases/latest), extraia e abra o executável:

| Sistema | Arquivo | O que abrir |
|---|---|---|
| Linux (x86_64) | `ProjetoMind-1.0.0-linux-x86_64.tar.gz` | `ProjetoMind.x86_64` |
| Windows 10/11 (x86_64) | `ProjetoMind-1.0.0-windows-x86_64.zip` | `ProjetoMind.exe` |

Mantenha o arquivo `.pck` na mesma pasta do executável. Nada precisa ser instalado.
O executável do Windows não tem assinatura digital: se o SmartScreen avisar, escolha **Mais informações → Executar assim mesmo**.

**Requisitos mínimos do Godot 4.8:** Windows 10 ou Linux lançado depois de 2018, processador x86_64 com SSE4.2 e placa com Vulkan 1.0
(integradas a partir da Intel HD 510). Sem Vulkan, o jogo cai sozinho para OpenGL 3.3; para forçar, use `ProjetoMind --rendering-method gl_compatibility`.
A documentação do Godot recomenda uma GTX 1050, RX 460 ou melhor para o renderizador usado aqui.
Sem placa de vídeo (em uma máquina virtual, por exemplo) o jogo abre, mas roda a poucos quadros por segundo.

Na primeira execução o jogo mede a placa de vídeo e escolhe a qualidade; durante a partida, a resolução dinâmica reduz os pixels 3D sempre que o desempenho cai abaixo de 60 FPS. Tudo pode ser mudado em **Opções**.

## Controles

| Ação | Teclado e mouse | Controle |
|---|---|---|
| Mover / olhar | WASD / mouse | analógicos |
| Correr | Shift | LT |
| Pular, pulo duplo, saltar da parede | Espaço | A |
| Agachar | Ctrl (segurar) ou C (alternar) | R3 |
| Esquiva | E | B |
| Combo de espada | botão esquerdo | X |
| Iniciador | E, depois botão esquerdo | B, depois X |
| Pistolas (segurar) | botão direito | RT |
| Ascensão / Ciclone / Rajada / Onda Carmesim | 1 / 2 / 3 / Q | RB / LB / ↑ / Y |
| Trocar de arma | roda do mouse | ← → |
| Inventário e aparência | I ou Tab | Back |
| Pausa | Esc | Start |

Extras: `F2` esconde a interface, `F3` mostra o desempenho, `F11` alterna tela cheia, `K` mostra o esqueleto e `L` liga ou desliga o apoio dos pés.
Teclas e botões do mouse podem ser trocados em **Opções → Controles**.

## O que veio do original e o que é novo

- **Mantido número por número:** velocidades, pulo, esquiva, janela do Iniciador, combo de três golpes com fila, dano, alcance, arcos, recargas, cadência das pistolas, tempo de queda e reaparição dos bonecos, câmera sobre o ombro, três espadas, coldre e trocas de roupa.
- **Planejado no original e agora implementado:** pulo duplo, agarrar a parede e saltar dela.
- **Novo:** guardas próprias por arma (duas mãos na espada de 2 m, apoio no ombro na pesada), medidor de estilo (D a SSS), lista de treino com 12 lições, golpes no ar, ajuda de mira opcional, sobretudo com física de tecido, menus completos, controle com vibração, opções de acessibilidade, música que acompanha a luta e ajuste automático de qualidade.

## Abrir o projeto

1. Baixe o Godot 4.8 (versão padrão, sem .NET) em https://godotengine.org/download.
2. No gerenciador de projetos, escolha **Importar** e aponte para o `project.godot` deste repositório.
3. A primeira abertura leva alguns minutos importando texturas. Depois, `F5` roda o jogo.

### Onde mexer

| Quero mudar… | Arquivo |
|---|---|
| Dano, alcance, velocidade e golpes de uma arma | `data/weapons/*.tres` (abre no Inspetor) |
| Movimento, pulo, esquiva | propriedades exportadas em `scripts/player/player.gd` |
| Recargas das habilidades | `SKILLS` em `scripts/combat/combat.gd` |
| Câmera | `scripts/player/camera_rig.gd` |
| Vida e modelo dos bonecos | metadados `hp` e `modelo` em `scenes/world.tscn` → `Marcadores` |
| Luz, névoa e céu | `scenes/env_night.tres` e `scenes/world.tscn` |
| Som de cada ação | `BANK` em `scripts/core/sfx.gd` e `assets/audio/sfx/` |
| Cores e fontes da interface | `scripts/ui/ui_kit.gd` |

### Organização

```
scenes/          cena principal, praça, jogador e boneco
scripts/core/    configurações, estado do jogo, som e ligação entre regras e efeitos
scripts/player/  movimento, câmera, animação, IK e roupas
scripts/combat/  regras de combate, armas e bonecos
scripts/fx/      efeitos reutilizáveis e rastro da lâmina
scripts/world/   clima, relâmpagos e níveis de qualidade
scripts/ui/      menus, HUD, inventário e opções
shaders/         chão molhado, chuva, vitrais, tecidos, pele, armas e efeitos
data/            armas e golpes editáveis
tests/           testes automáticos de jogabilidade
tools/           geradores (materiais, praça, dados, ícones) e utilitários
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

## Exportar

Instale os modelos de exportação da versão 4.8 (**Editor → Gerenciar Modelos de Exportação**) e use:

```
mkdir -p ../builds/linux ../builds/windows
godot --path . --export-release "Linux"
godot --path . --export-release "Windows"
```

Sem `--headless` os shaders já saem compilados no pacote, o que encurta o primeiro carregamento.

## Licenças

O código e os recursos criados para este projeto (catedral, prédios, armas, bonecos, efeitos e interface) estão sob a licença [MIT](LICENSE).

Os recursos de terceiros **não** são cobertos por ela: cada um mantém a licença listada em [CREDITOS.md](CREDITOS.md).
Alguns cabelos, o sobretudo e as botas são CC BY e exigem que a atribuição acompanhe o jogo.
