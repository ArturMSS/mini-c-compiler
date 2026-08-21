# Mini C Compiler — Análise e Melhoria Individual

Trabalho individual da disciplina de **Compiladores** (6º semestre, IDP).
Consiste na análise completa de um interpretador de árvore escrito em C, na
execução de uma bateria de testes de erro léxico/sintático/semântico e na
implementação de uma melhoria individual no analisador sintático.

> **Projeto original:** [ironrinox/mini-c-compiler](https://github.com/ironrinox/mini-c-compiler)
> © 2025 **Rino Di Paola** — licenciado sob **MIT** (veja [LICENSE](LICENSE), preservada sem alterações).
> Este repositório é um trabalho derivado com fins didáticos. O README original do
> autor foi preservado em [README_ORIGINAL.md](README_ORIGINAL.md) e a documentação
> original em [docs/](docs/).

---

## O que é este projeto

Uma linguagem de brinquedo com dois comandos (`let` e `print`), inteiros e as
quatro operações. O pipeline é: **leitura do arquivo → análise léxica → análise
sintática (AST) → interpretação**. Não há geração de código: o projeto é um
**interpretador de árvore** (*tree-walking interpreter*), e não um compilador.
A justificativa técnica está na seção 14 do [RELATORIO.md](RELATORIO.md).

## Compilação

```bash
gcc src/main.c src/lexer.c src/parser.c src/interpreter.c src/utils.c -Iinclude -o mini-c
```

Com avisos ligados (recomendado, expõe limitações do código original):

```bash
gcc -Wall -Wextra -std=c11 src/*.c -Iinclude -o mini-c
```

## Execução

```bash
./mini-c examples/test.txt
```

A saída mostra, em ordem: código-fonte lido, lista de tokens, AST e o resultado
da execução.

## Estrutura do repositório

| Caminho | Conteúdo |
|---------|----------|
| `src/`, `include/` | Código-fonte do interpretador (original + melhoria) |
| `examples/` | Programa de exemplo do autor original |
| `docs/` | Documentação original do autor |
| `testes/` | Casos de teste criados para a atividade |
| `evidencias/` | Saídas reais de terminal capturadas em cada execução |
| `RELATORIO.md` | **Entregável principal** — análise completa em 20 seções |
| `demo.sh` | Roteiro de demonstração para a apresentação |

## Melhoria individual implementada

**Correção da precedência e da associatividade dos operadores** (opções 9 + 10 do
enunciado). O `parse_expression` original tratava todos os operadores no mesmo
nível e recursava à direita, produzindo associatividade à direita e ignorando a
precedência de `*` e `/`.

| Entrada | Antes | Depois | Correto |
|---------|-------|--------|---------|
| `print(2 * 3 + 4);` | 14 | **10** | 10 |
| `print(10 - 3 - 2);` | 9 | **5** | 5 |
| `print(100 / 5 / 2);` | 40 | **10** | 10 |
| `print(2 + 3 * 4);` | 14 | **14** | 14 |

Detalhes de implementação, AST antes/depois e testes na seção 17 do
[RELATORIO.md](RELATORIO.md).

## Como reproduzir os testes

```bash
for f in testes/*.txt; do
  echo "===== $f ====="
  ./mini-c "$f"
  echo "exit code: $?"
done
```

> `testes/99_estresse_tokens.txt` **aborta com SIGABRT por projeto**: ele demonstra o
> estouro do vetor fixo de 128 tokens (limitação L-02 do relatório), que não foi
> corrigido nesta entrega.

## Demonstração

```bash
./demo.sh        # passo a passo, com pausas — roteiro dos 12 passos da apresentação
./demo.sh -a     # sem pausas
```

O script recompila o projeto, reconstrói o binário do código original a partir do
histórico do git e exibe o comportamento antes/depois lado a lado.

## Licença

MIT, herdada do projeto original. Consulte [LICENSE](LICENSE).
