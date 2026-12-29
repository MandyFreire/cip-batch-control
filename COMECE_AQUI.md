# Comece aqui

Primeira vez por aqui? Calma, você não precisa entender o projeto inteiro para ver ele funcionando. São três níveis. Cada um funciona sozinho, e você para no que quiser. Os outros documentos do projeto estão em inglês.

| Nível | Tempo | Precisa de | O que você vê |
|---|---|---|---|
| 1. Entender pela tela | 5 min | Só o navegador | O que a receita faz e por que ela para quando algo falha |
| 2. Rodar os testes | 5 min | Só Python | 169 verificações passando no seu computador |
| 3. Abrir no CODESYS | 30 min ou mais | Windows e CODESYS, que é gratuito | A tela de operação funcionando em simulação |

## Nível 1. Entender pela tela

CIP é a limpeza de um equipamento sem desmontar. Este skid faz cinco fases: pré-enxágue, lavagem com soda, enxágue intermediário, lavagem com ácido e enxágue final.

![Tela de operação durante a lavagem com soda](docs/images/operator-screen-wash.jpg)

A tela é quase toda cinza de propósito. A cor só aparece no que pede atenção, como nesta falha:

![Tela de operação durante uma falha](docs/images/operator-screen-fault.jpg)

Três ideias explicam quase tudo:

- **O relógio da lavagem só anda com tudo na faixa.** Se faltar vapor, o tempo para de contar.
- **Uma falha segura a batelada, mas não a perde.** O operador corrige, rearma e continua da mesma etapa.
- **Soda e ácido nunca se encontram.** Um fica bloqueado até o tanque ser drenado.

## Nível 2. Rodar os testes

1. Instale o Python 3.10 ou mais novo em [python.org](https://www.python.org/downloads/). No Windows, marque a opção "Add python.exe to PATH" na instalação.
2. Baixe o projeto. Quem usa Git faz `git clone https://github.com/MandyFreire/cip-batch-control.git`. Quem não usa clica em **Code** e depois em **Download ZIP** aqui no GitHub, e descompacta.
3. Abra um terminal dentro da pasta do projeto e rode:

   ```
   python tools/run_tests.py
   ```

Em menos de um minuto aparece uma linha `PASS` por verificação e, no fim, `169 passed, 0 failed`. Não precisa instalar nenhuma biblioteca.

**O que acabou de acontecer.** Um pequeno interpretador em Python leu o código do CLP, em Texto Estruturado, e executou a lógica contra um processo simulado. Os testes provocam falhas, dão comandos fora de hora e conferem se os intertravamentos seguram.

**Quer ver um teste falhar?** Rode `python tools/mutation_check.py`. Ele coloca defeitos de propósito no código, um de cada vez, e confere se os testes percebem. Leva alguns minutos, porque repete os testes para cada defeito.

## Nível 3. Abrir no CODESYS

1. Instale o CODESYS 3.5 pelo [site oficial](https://www.codesys.com/). O projeto foi montado no 3.5 SP22 Patch 6.
2. Siga a linha de comando que está no topo de [`tools/codesys_import.py`](tools/codesys_import.py), trocando o nome do perfil e o caminho da pasta pelos seus. O script cria o projeto a partir de `src/`, desenha a tela e compila.
3. Abra o projeto criado na pasta `build/`, ligue **Online > Simulation**, abra `OperatorScreen`, faça o login e inicie.

## Deu ruim?

| Sintoma | O que fazer |
|---|---|
| `python` não é reconhecido | No Windows, use `py` no lugar de `python`, ou reinstale marcando "Add python.exe to PATH". No Mac e no Linux, use `python3` |
| "can't open file 'tools/run_tests.py'" | O terminal não está na pasta do projeto. Entre nela com `cd` e tente de novo |
| O CODESYS reclama do perfil | O nome em `--profile` precisa ser igual ao da sua instalação, incluindo a versão |

## Por onde seguir

- [README.md](README.md), a visão geral e os blocos que formam o programa
- [Especificação](docs/specification.md), com equipamentos, receita, intertravamentos e estados
- [Relatório de testes](docs/test-report.md), com o que foi testado, onde, e o que ficou de fora
- [`src/control/FB_PhaseWash.st`](src/control/FB_PhaseWash.st), a fase de lavagem, uma boa porta de entrada no código
