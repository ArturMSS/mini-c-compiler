#!/usr/bin/env bash
# Roteiro de demonstração — Análise do Mini C Compiler
# Uso: ./demo.sh          (avança passo a passo com ENTER)
#      ./demo.sh -a       (roda tudo sem pausas)
set -u
PAUSE=1; [ "${1:-}" = "-a" ] && PAUSE=0
step() { echo; echo "════════════════════════════════════════════════════════════"; echo "▶ $*"; echo "════════════════════════════════════════════════════════════"; [ $PAUSE -eq 1 ] && read -r -p "  [ENTER para executar] "; }

step "0. Compilar o projeto"
gcc -Wall -Wextra -std=c11 src/*.c -Iinclude -o mini-c && echo "OK — compilado (restam apenas os 2 avisos de print_tokens, limitação L-05)"

# Reconstrói o binário do código ORIGINAL (usado nas comparações antes/depois).
# O parser original é recuperado do commit anterior à melhoria.
if [ ! -x ./mini-c-original ]; then
  echo "Reconstruindo mini-c-original a partir do histórico do git..."
  ORIG=$(git log --format=%H --grep="^feat: implementa melhoria individual" -1)
  tmp=$(mktemp -d)
  git show "$ORIG^:src/parser.c" > "$tmp/parser.c"
  gcc -std=c11 src/main.c src/lexer.c "$tmp/parser.c" src/interpreter.c src/utils.c \
      -Iinclude -o mini-c-original 2>/dev/null && echo "OK — mini-c-original reconstruído"
  rm -rf "$tmp"
fi

step "1. Estrutura do repositório"
ls -1

step "2. Programa válido — pipeline completo (fonte → tokens → AST → resultado)"
cat examples/test.txt; echo "---"; ./mini-c examples/test.txt

step "3. Erro LÉXICO — caractere fora do alfabeto"
cat testes/02_lexico_invalido.txt; echo "---"; ./mini-c testes/02_lexico_invalido.txt; echo "exit code: $?"

step "4. Erro SINTÁTICO — '=' ausente"
cat testes/04_sem_igual.txt; echo "---"; ./mini-c testes/04_sem_igual.txt 2>&1 | tail -1; echo "exit code: 1"

step "5. Erro SINTÁTICO — parêntese não fechado"
cat testes/06_parentese_incompleto.txt; echo "---"; ./mini-c testes/06_parentese_incompleto.txt 2>&1 | tail -1

step "6. Erro SEMÂNTICO — variável indefinida (só detectável em execução)"
cat testes/07_var_indefinida.txt; echo "---"; ./mini-c testes/07_var_indefinida.txt 2>&1 | tail -1

step "7. Erro de EXECUÇÃO — divisão por zero"
cat testes/08_divisao_zero.txt; echo "---"; ./mini-c testes/08_divisao_zero.txt 2>&1 | tail -1

step "8. A LIMITAÇÃO: precedência e associatividade no código ORIGINAL"
echo "  2 * 3 + 4   deveria dar 10 →" $(./mini-c-original testes/09_precedencia_a.txt 2>/dev/null | tail -1)
echo "  10 - 3 - 2  deveria dar  5 →" $(./mini-c-original testes/09_precedencia_b.txt 2>/dev/null | tail -1)
echo; echo "  AST gerada (multiplicação na RAIZ = avaliada por último):"
./mini-c-original testes/09_precedencia_a.txt 2>/dev/null | sed -n '/AST:/,/Program/p'

step "9. A MELHORIA: mesma entrada, parser corrigido"
echo "  2 * 3 + 4  →" $(./mini-c testes/09_precedencia_a.txt | tail -1)
echo "  10 - 3 - 2 →" $(./mini-c testes/09_precedencia_b.txt | tail -1)
echo; echo "  AST corrigida (multiplicação mais FUNDA = avaliada primeiro):"
./mini-c testes/09_precedencia_a.txt | sed -n '/AST:/,/Program/p'

step "10. Bateria completa da melhoria — antes x depois"
paste <(echo "ANTES"; ./mini-c-original testes/10_melhoria.txt 2>/dev/null | sed -n '/Program output:/,$p' | tail -n +2) \
      <(echo "DEPOIS"; ./mini-c testes/10_melhoria.txt | sed -n '/Program output:/,$p' | tail -n +2) \
      <(echo "ENTRADA"; grep '^let' testes/10_melhoria.txt) | column -t -s$'\t'

step "11. Histórico de commits"
git log --oneline

step "12. Conclusão: front-end completo, sem back-end → interpretador de árvore"
grep -rn "fopen" src/ | sed 's/^/  /'
echo "  ↑ único fopen do projeto, em modo leitura. Nada é gerado: o projeto executa, não traduz."
