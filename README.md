# Crônicas do Labirinto — Capítulo I: O Selo das Ruínas

**Protótipo original de RPG 2D para Android, desenvolvido em Godot 4.x (GDScript).** O capítulo demonstra combate, narrativa ramificada e estado persistente do mundo. Não é uma adaptação de nenhuma novel.

## O que pode ser jogado

- Cinco andares com salas, inimigos, armadilhas, magia automática, runas e um chefe final.
- Cinco encontros narrativos: o vigia, Lyra, o necromante, a vila e o selo do Curador.
- Duas ou três ações possíveis por encontro, com efeitos concretos em atributos, reputação e corrupção.
- Reações de personagens a decisões anteriores e um epílogo condicionado às escolhas.
- **Consequências tardias:** se o necromante for ignorado, pode escapar no terceiro dia; se Lyra for abandonada, pode entrar para uma guilda rival; se a vila não for avisada, pode ser atacada no quarto dia.
- O dia avança **quando uma nova expedição é iniciada** (não em tempo real e não com o aplicativo fechado).
- Progresso permanente do herói (nível e experiência), melhorias com fragmentos, marcos dos andares 3 e 5, histórico de acontecimentos e decisões que sobrevivem à derrota.
- Opção de rever o histórico no menu **DIÁRIO DO MUNDO**.

## Como abrir

1. Instale o editor Godot 4.x com GDScript (não é necessário .NET ou assets adicionais).
2. No Godot, escolha **Importar**, abra este diretório e selecione `project.godot`.
3. Clique em **Executar projeto** (`F5`).
4. Selecione **EXPLORAR DESDE O PORTÃO**, leia o encontro e escolha uma ação.
5. Ande com WASD ou setas; no celular, arraste o analógico à esquerda. Ataque automático ao inimigo mais próximo; `E` ou **RUNA** para colocar runas; espaço ou **PULSO** para usar a magia de área.
6. Ao vencer o segundo e o quarto andar, libere marcos de retomada. Entre em **DIÁRIO DO MUNDO** para ver as consequências.

## Organização do código

| Caminho | Função |
|---|---|
| `project.godot` | Configuração da aplicação, janela vertical 540×960, compatibilidade com Android. |
| `scenes/main.tscn` | Cena principal. |
| `scripts/main.gd` | Combate, controles, UI, salas, encontros e aplicação de bônus temporários. |
| `scripts/world_state.gd` | Decisões, reputações, simulação de dias, consequências tardias, checkpoints, níveis e histórico permanente. |
| `tests/test_world_state.gd` | Testes de regras narrativas sem escrever no arquivo do jogador. |

## Onde o jogo salva

O Godot salva no diretório `user://` da instalação:

- `labirinto.cfg`: fragmentos e melhorias permanentes do protótipo original.
- `labirinto_mundo.cfg`: decisões, estado do mundo, reputação, progressão do herói, marcos e histórico.

A primeira versão de salvamento foi mantida para preservar os fragmentos e melhorias de quem jogou o protótipo anterior.

## Teste automatizado de regras

Com o executável do Godot instalado e este diretório como pasta do projeto:

```bash
godot --headless --path . --script res://tests/test_world_state.gd
```

O teste cobre decisões únicas, persistência lógica, consequências nos dias seguintes, checkpoint, final e catálogo de encontros. Não substitui testes de interface ou testes no Android.

## Exportar para Android

**O ZIP contém um projeto Godot, não contém APK compilado.** Para gerar o APK, instale os modelos de exportação do Godot correspondentes à sua versão, configure OpenJDK e Android SDK conforme o editor, e em **Projeto > Exportar** adicione Android. Configure um identificador de pacote exclusivo, o arquivo de assinatura e exporte um APK de depuração para testar no aparelho.

Documentação oficial: https://docs.godotengine.org/pt-br/4.x/tutorials/export/exporting_for_android.html

## Limites desta entrega

É um **recorte jogável do primeiro capítulo**, não um RPG completo. Os cinco andares ainda usam o sistema de combate do protótipo inicial; a morte encerra a expedição atual, mas o mundo, o nível e os marcos permanecem. Não há cidades exploráveis, inventário completo, economia simulada, mundo aberto, NPCs caminhando, IA generativa nem mundo rodando com o aplicativo fechado. Esses sistemas são previstos para etapas posteriores.

O novo código foi inspecionado e inclui testes automatizados de regras, mas **não foi executado em um editor Godot ou em dispositivo Android neste ambiente**; é necessária a validação de importação, runtime e exportação no Godot antes de considerá-lo testado.
