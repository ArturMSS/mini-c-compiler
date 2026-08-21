# Relatório — Análise do Mini C Compiler

## 1. Identificação do estudante

| Campo | Valor |
|-------|-------|
| Nome | *(preencher)* |
| Matrícula | *(preencher)* |
| Disciplina | Compiladores — 6º semestre |
| Repositório da entrega | *(preencher com a URL do GitHub)* |
| Data | 21 de agosto de 2026 |

---

## 2. Identificação do projeto original

| Campo | Valor |
|-------|-------|
| Nome | Mini C Compiler |
| Autor | Rino Di Paola (`ironrinox`) |
| Repositório | https://github.com/ironrinox/mini-c-compiler |
| Licença | MIT (preservada integralmente em `LICENSE`) |
| Commits no histórico original | 23 |
| Linguagem | C (sem bibliotecas externas) |

O README do próprio autor declara o estado do projeto:

> ⚠️ Note: Currently, the project functions as an interpreter. Future versions aim to
> evolve it into a full compiler capable of generating machine code or bytecode.

Essa declaração é relevante para a seção 14 (classificação do projeto) e foi
confirmada por análise do código, não apenas aceita como verdade.

---

## 3. Objetivo da atividade

Analisar um projeto real de compilador/interpretador em C, compreendendo:

1. o pipeline completo — leitura do arquivo, análise léxica, análise sintática e execução;
2. as estruturas de dados que sustentam esse pipeline (tokens, AST, tabela de símbolos);
3. como e onde cada categoria de erro (léxico, sintático, semântico, de execução) é detectada;
4. as limitações do projeto, comprovadas por teste e não apenas por leitura;
5. e, por fim, implementar e validar uma melhoria individual no código.

---

## 4. Preparação do ambiente

| Item | Versão |
|------|--------|
| Sistema operacional | Fedora Linux, kernel `7.1.8-200.fc44.x86_64` |
| Compilador | `gcc (GCC) 16.1.1 20260515 (Red Hat 16.1.1-2)` |
| Git | `git version 2.55.0` |
| Python (geração de testes de estresse) | `3.14.7` |

Obtenção do projeto:

```bash
git clone https://github.com/ironrinox/mini-c-compiler.git mini-c-compiler-samuel
cd mini-c-compiler-samuel
rm -rf .git          # histórico próprio, progressivo
git init -b main
```

O arquivo `LICENSE` (MIT, © 2025 Rino Di Paola) foi preservado sem qualquer
alteração e o README original foi mantido em `README_ORIGINAL.md`, com crédito
explícito ao autor no novo `README.md`.

---

## 5. Procedimento de compilação e execução

### 5.1 Compilação

```bash
gcc src/main.c src/lexer.c src/parser.c src/interpreter.c src/utils.c -Iinclude -o mini-c
```

Compila sem erros. Com avisos ligados, porém, o quadro muda:

```bash
gcc -Wall -Wextra -std=c11 src/*.c -Iinclude -o mini-c 2> evidencias/warnings_build.txt
```

Saída real (`evidencias/warnings_build.txt`):

```
src/lexer.c:130:9: warning: enumeration value 'T_LPAREN' not handled in switch [-Wswitch]
src/lexer.c:130:9: warning: enumeration value 'T_RPAREN' not handled in switch [-Wswitch]
src/parser.c:154:9: warning: enumeration value 'T_NUMBER' not handled in switch [-Wswitch]
src/parser.c:154:9: warning: enumeration value 'T_LET' not handled in switch [-Wswitch]
... (mais 7 avisos equivalentes)
```

Os dois primeiros avisos **não são cosméticos**: `print_tokens` realmente não
imprime os tokens `(` e `)`, o que esconde informação durante a depuração —
comprovado na seção 9.3.

### 5.2 Execução

```bash
./mini-c examples/test.txt
```

Saída real:

```
Source code:
let x = 5 + 3;
let y = 1 + 1;
print(x + y);

Tokens:
LET
IDENT(x)
EQUAL
NUMBER(5)
PLUS
NUMBER(3)
SEMICOLON
LET
IDENT(y)
EQUAL
NUMBER(1)
PLUS
NUMBER(1)
SEMICOLON
PRINT
IDENT(x)
PLUS
IDENT(y)
SEMICOLON
EOF

AST:
AST_ASSIGN(x)
  AST_BINARY_OP(+)
    AST_NUMBER(5)
    AST_NUMBER(3)

Program output:
10
```

O resultado `10` está correto. Note, entretanto, que a AST impressa mostra
**apenas o primeiro comando** do programa — os outros dois existem na árvore, mas
`print_ast` não os percorre. É a limitação L-06 da seção 18.

---

## 6. Arquitetura e responsabilidades dos arquivos

| Arquivo | Responsabilidade principal | Principais funções / tipos |
|---------|---------------------------|----------------------------|
| `src/main.c` | Coordena o pipeline inteiro e trata o argumento de linha de comando | `main` |
| `src/utils.c` | Lê o arquivo-fonte para um buffer em memória | `read_file` |
| `include/utils.h` | Protótipo da leitura de arquivo | `read_file` |
| `include/lexer.h` | Tipos dos tokens | enum `TokenType`, struct `Token`, struct `TokenList` |
| `src/lexer.c` | Transforma caracteres em tokens | `create_token`, `lex`, `print_tokens` |
| `include/parser.h` | Tipos dos nós da AST | enum `ASTNodeType`, struct `ASTNode` |
| `src/parser.c` | Constrói e imprime a AST | `create_node`, `parse_statement`, `parse_expression`, `parse`, `print_ast` |
| `include/interpreter.h` | Tabela de símbolos e protótipos do interpretador | struct `Symbol`, struct `SymbolTable` |
| `src/interpreter.c` | Percorre a AST e executa o programa | `init_symbol_table`, `lookup_symbol`, `set_symbol`, `eval_expression`, `exec_statement`, `interpret` |
| `examples/test.txt` | Programa de exemplo do autor original | — |
| `docs/` | Documentação passo a passo do autor original | — |

### Fluxo de dados entre os módulos

```mermaid
graph LR
    A["argv[1]<br/>caminho do arquivo"] --> B["read_file()<br/>utils.c"]
    B -->|"char* (texto)"| C["lex()<br/>lexer.c"]
    C -->|"TokenList"| D["parse()<br/>parser.c"]
    D -->|"ASTNode*"| E["interpret()<br/>interpreter.c"]
    E -->|"printf"| F["saída no terminal"]
```

Cada seta é uma **mudança de representação**: texto → tokens → árvore → efeitos.
Não há nenhuma seta saindo para um arquivo — ponto central da seção 14.

---

## 7. Análise do ponto de entrada (`src/main.c`)

Trecho essencial (`src/main.c:16-43`, comentários removidos por brevidade):

```c
int main(int argc, char* argv[]) {
    if (argc < 2) {
        fprintf(stderr, "Error: No source file specified.\n");
        return EXIT_FAILURE;
    }
    char* source_code = read_file(argv[1]);        // Etapa 0: leitura
    TokenList tokens  = lex(source_code);          // Etapa 1: análise léxica
    ASTNode*  ast     = parse(&tokens);            // Etapa 2: análise sintática
    interpret(ast);                                // Etapa 3: execução
    free(source_code);
    return 0;
}
```

**Respostas às perguntas obrigatórias:**

1. **Como o caminho do arquivo é recebido?** Pelo segundo argumento de linha de comando, `argv[1]`, repassado diretamente a `read_file`.
2. **O que acontece se nenhum arquivo for informado?** `argc < 2` é verificado. O programa imprime três linhas de ajuda em `stderr` e retorna `EXIT_FAILURE`. Comprovado:
   ```
   $ ./mini-c
   Error: No source file specified.
   Please provide the path to the source code file when running the program.
   Example usage: ./mini-c examples/test.txt
   exit code: 1
   ```
   Este é um dos poucos pontos do projeto com tratamento de erro correto: mensagem em `stderr` e código de saída diferente de zero.
3. **Qual função lê o arquivo?** `read_file`, em `src/utils.c`.
4. **Qual função faz a análise léxica?** `lex`, em `src/lexer.c`.
5. **Qual função constrói a AST?** `parse`, em `src/parser.c`.
6. **Qual função executa a AST?** `interpret`, em `src/interpreter.c`.
7. **Em que ordem são chamadas?** Estritamente sequencial e sem retorno: `read_file` → `lex` → `parse` → `interpret`. Não há laço, não há reentrada, e nenhuma fase pode se recuperar de um erro da anterior — qualquer falha encerra o processo via `exit()`.

**Observação crítica.** `main` não verifica valores de retorno intermediários porque, no
projeto, *não existem* retornos de erro: todas as funções chamam `exit()` diretamente.
A consequência prática é que o programa nunca reporta mais de um erro por execução.

---

## 8. Análise da leitura do arquivo (`src/utils.c`)

```c
char* read_file(const char* filename) {
    FILE* file = fopen(filename, "r");
    if (!file) { perror("Error opening file"); exit(EXIT_FAILURE); }

    fseek(file, 0, SEEK_END);
    long length = ftell(file);     // tamanho em bytes
    rewind(file);                  // volta ao início

    char* buffer = malloc(length + 1);   // +1 para o '\0'
    if (!buffer) { perror("Memory allocation failed"); fclose(file); exit(EXIT_FAILURE); }

    size_t read_size = fread(buffer, 1, length, file);
    buffer[read_size] = '\0';
    fclose(file);
    return buffer;
}
```

**Por que `malloc` é necessário.** O tamanho do arquivo só é conhecido em tempo de
execução (`ftell`). Um vetor de tamanho fixo teria de assumir um limite arbitrário;
a alocação dinâmica dimensiona o buffer exatamente para o arquivo lido. Além disso,
o buffer precisa **sobreviver ao retorno da função** — memória local (stack) seria
destruída ao sair de `read_file`, devolvendo um ponteiro inválido.

**O papel do `\0`.** Em C, uma string não carrega seu comprimento; ela termina no
primeiro byte zero. `fread` copia apenas os bytes do arquivo, sem terminador. Sem
`buffer[read_size] = '\0'`, o laço `while (source[i] != '\0')` do lexer leria memória
além do buffer até encontrar um zero por acaso. O `+1` no `malloc` é justamente a
reserva desse byte.

**Se o arquivo não existir.** `fopen` retorna `NULL`, `perror` imprime a causa e o
programa encerra com `EXIT_FAILURE`. Comprovado:

```
$ ./mini-c testes/nao_existe.txt
Error opening file: No such file or directory
exit code: 1
```

**Quem libera a memória.** O comentário da função diz *"The caller is responsible for
freeing the returned buffer"*, e o contrato **é cumprido**: `main.c:42` executa
`free(source_code)`. Ou seja, ao contrário do que se poderia supor, o buffer do
arquivo **não** vaza.

O vazamento está em outro lugar, e é real: **nem a lista de tokens
(`malloc` em `lexer.c:28`) nem os nós da AST (`malloc` em `parser.c:10`) são
liberados**. Como o processo termina logo em seguida, o sistema operacional recupera
tudo — mas em um compilador usado como biblioteca, ou processando vários arquivos em
laço, isso seria um vazamento progressivo. Registrado como L-07 na seção 18.

**Detalhe adicional:** o arquivo é aberto em modo texto (`"r"`). Em Windows, `ftell`
pode devolver um valor maior que o número de bytes efetivamente lidos por `fread`
(conversão CRLF → LF). O código lida com isso corretamente ao usar `read_size` — e
não `length` — como índice do terminador. É uma sutileza acertada pelo autor.

---

## 9. Análise léxica (`src/lexer.c`)

### 9.1 Tokens reconhecidos

Definidos no enum `TokenType` (`include/lexer.h:8-22`):

| Token | Lexema | Categoria |
|-------|--------|-----------|
| `T_NUMBER` | `0`–`9`… | literal inteiro |
| `T_PLUS` `T_MINUS` `T_MULT` `T_DIV` | `+` `-` `*` `/` | operadores aritméticos |
| `T_EQUAL` | `=` | atribuição |
| `T_LET` `T_PRINT` | `let` `print` | palavras reservadas |
| `T_IDENTIFIER` | `x`, `valor1`, … | identificador |
| `T_SEMICOLON` | `;` | terminador de comando |
| `T_LPAREN` `T_RPAREN` | `(` `)` | agrupamento |
| `T_EOF` | — | fim da entrada |

A struct `Token` guarda `type`, `value` (usado só por números) e `name[32]` (usado só
por identificadores). **Não há campo de linha nem de coluna** — origem da limitação L-04.

### 9.2 Funcionamento de `lex`

A função varre a string caractere a caractere com um índice `i` e um laço `while`:

- **Espaços em branco** (`isspace`) são descartados (`lexer.c:36`).
- **Números** (`isdigit`): um laço interno acumula os dígitos com `value = value * 10 + (c - '0')`, construindo o inteiro completo. Por isso `123` vira um único `T_NUMBER(123)`, e não três tokens.
- **Palavras** (`isalpha` para o primeiro caractere, `isalnum` para os seguintes): copiadas para um buffer local de 32 bytes. Em seguida, `strcmp` compara com `"let"` e `"print"`; se coincidir, gera-se a palavra reservada, senão um `T_IDENTIFIER`.
- **Operadores e pontuação**: um `switch` de caso único por símbolo.
- **Caractere desconhecido**: cai no `default` do `switch`, imprime `Unknown character: %c` e chama `exit(1)`.
- Ao final do laço, um `T_EOF` é acrescentado (`lexer.c:121`) — é ele que permite ao parser saber onde parar.

### 9.3 Testes executados

**`testes/01_lexico_valido.txt`** — entrada válida:

```
let valor1 = 123 + 4;
print(valor1);
```

Tokens produzidos (saída real):

```
LET / IDENT(valor1) / EQUAL / NUMBER(123) / PLUS / NUMBER(4) / SEMICOLON
PRINT / IDENT(valor1) / SEMICOLON / EOF
```

Confirma duas coisas: `123` foi reconhecido como **um** token, e `valor1` (letra
seguida de dígito) é um identificador válido. **Porém**, os parênteses de
`print(valor1)` não aparecem na listagem: eles *foram* tokenizados, mas
`print_tokens` não tem `case` para `T_LPAREN`/`T_RPAREN` — exatamente o aviso do
compilador na seção 5.1. A listagem de tokens é, portanto, **incompleta e
enganosa** para qualquer programa com parênteses.

**`testes/02_lexico_invalido.txt`** — entrada inválida:

```
let valor = 10 @ 2;
```

Saída real:

```
Unknown character: @
exit code: 1
```

| Aspecto | Constatação |
|---------|-------------|
| Caractere causador | `@` |
| Arquivo/função que detecta | `src/lexer.c`, função `lex`, `default` do `switch` (`lexer.c:113-115`) |
| Classificação | **Erro léxico** — o símbolo não pertence ao alfabeto da linguagem |
| Mensagem | `Unknown character: @` |
| Posição informada | **nenhuma** — sem linha, coluna ou índice |
| Destino da mensagem | `stdout` (via `printf`), quando o correto seria `stderr` |

### 9.4 Perguntas obrigatórias

1. **Como o lexer diferencia `let` de um identificador comum?** Não diferencia durante a leitura: lê a palavra inteira e só então compara com `strcmp(buffer, "let")`. É a estratégia clássica de *palavras reservadas reconhecidas a posteriori*. Consequência: `let` não pode ser usado como nome de variável, mas `Let` ou `LET` podem (a comparação diferencia maiúsculas).
2. **Como um número de vários dígitos é construído?** Pelo acumulador `value = value * 10 + (source[i] - '0')` dentro de `while (isdigit(...))`. Para `"123"`: 0→1→12→123.
3. **Identificadores como `nota1` são aceitos?** Sim. O primeiro caractere exige `isalpha`, os seguintes aceitam `isalnum`. Comprovado com `valor1` no teste 01.
4. **Identificadores iniciados por número são aceitos?** Não — e o motivo é sutil. `1x` não gera um erro: o ramo `isdigit` consome o `1` como `T_NUMBER(1)`, e depois `x` vira `T_IDENTIFIER`. O erro só aparece **no parser**, como erro sintático, e com uma mensagem que não menciona o problema real. Além disso, `_` não é aceito em lugar nenhum: `meu_valor` produz `Unknown character: _`.
5. **O lexer registra linha e coluna?** Não. A struct `Token` só tem `type`, `value` e `name`. Todas as mensagens de erro do parser usam o **índice do token** (`pos=N`), que é inútil para localizar o erro em um arquivo real.
6. **Existe limite para a quantidade de tokens?** Sim: `list.tokens = malloc(128 * sizeof(Token))` (`lexer.c:28`). O comentário ao lado diz *"initial size, can grow"*, mas **nenhum `realloc` existe no arquivo** — a lista jamais cresce.
7. **O que ocorre com mais de 128 tokens?** **Escrita fora dos limites do buffer (heap buffer overflow)**, porque `list.tokens[list.count++]` nunca verifica `list.count < 128`. Testado na prática com `testes/99_estresse_tokens.txt` (100 comandos `let`, 501 tokens):

   ```
   ...
   IDENT(v64)
   EQUAL
   NUMBmalloc(): corrupted top size
   exit code: 134   (SIGABRT)
   ```

   O detalhamento por faixa (`evidencias/overflow_tokens.txt`) mostra o comportamento mais perigoso desse tipo de bug:

   | Comandos | Tokens gerados | Resultado |
   |----------|----------------|-----------|
   | 24 | 121 | executa normalmente |
   | 25 | 126 | executa normalmente |
   | 26 | **131** | **executa normalmente — apesar de já ter estourado o buffer** |
   | 30 | 151 | `malloc(): corrupted top size`, SIGABRT |
   | 100 | 501 | `malloc(): corrupted top size`, SIGABRT |

   Ou seja: entre 129 e ~131 tokens o programa **corrompe a heap silenciosamente e
   entrega um resultado aparentemente correto**. É o caso clássico em que o
   comportamento indefinido só se manifesta muito depois da causa — e a mensagem de
   erro (`malloc(): corrupted top size`, emitida pela glibc dentro de um `printf`)
   aponta para um lugar totalmente diferente do bug real.

---

## 10. Análise sintática (`src/parser.c`)

### 10.1 Funções

> As referências de linha desta seção apontam para os arquivos **como entregues neste
> repositório**. `parse_expression` foi reescrita na seção 17; sua versão original está
> reproduzida na íntegra na seção 16.2 e recuperável por `git show 7f4ca73:src/parser.c`.

| Função | Papel |
|--------|-------|
| `create_node` (`parser.c:9`) | Aloca e inicializa um `ASTNode` |
| `parse_statement` (`parser.c:48`) | Reconhece um comando: `let`, `print`, expressão entre parênteses ou expressão solta |
| `parse_expression` (`parser.c:198`) | Reconhece uma expressão aritmética |
| `parse` (`parser.c:215`) | Laço principal: consome comandos até `T_EOF` e os encadeia |
| `print_ast` (`parser.c:261`) | Impressão recursiva e indentada da árvore |

É um analisador **descendente recursivo** que opera sobre o vetor de tokens usando um
único índice `pos`, passado por ponteiro (`int* pos`) para que o avanço seja visível
entre chamadas recursivas.

### 10.2 Gramática efetivamente reconhecida

```
programa    →  comando*
comando     →  'let' IDENT '=' expressao ';'
             |  'print' expressao ';'
             |  '(' expressao ')'
             |  expressao [';']
expressao   →  NUMERO
             |  IDENT
             |  '(' expressao ')'
             |  expressao OPERADOR expressao        ← ambígua
```

A última produção é o problema central: **uma única regra para todos os operadores**,
sem distinguir termo de fator. Uma gramática livre de ambiguidade para a mesma
linguagem seria:

```ebnf
expressao = termo , { ( "+" | "-" ) , termo } ;
termo     = fator , { ( "*" | "/" ) , fator } ;
fator     = NUMERO | IDENT | "(" , expressao , ")" ;
```

A hierarquia `expressao → termo → fator` codifica a precedência na **estrutura** da
gramática, e o `{ ... }` (repetição, não recursão à direita) garante associatividade à
esquerda. Essa é exatamente a forma implementada na melhoria da seção 17.

### 10.3 Resultados dos testes sintáticos

**Teste 03 — sintaticamente válido** (`let resultado = (10 + 5) * 2; print(resultado);`):

```
AST:
AST_ASSIGN(resultado)
  AST_BINARY_OP(*)
    AST_BINARY_OP(+)
      AST_NUMBER(10)
      AST_NUMBER(5)
    AST_NUMBER(2)

Program output:
30
```

Aprovado. Os parênteses **explícitos** funcionam corretamente — o que revela que o
problema da seção 16 não está no agrupamento, e sim exclusivamente na ausência de
precedência implícita.

**Teste 04 — falta o `=`** (`let resultado 10 + 5;`):

| Aspecto | Constatação |
|---------|-------------|
| Esperado | Erro de sintaxe indicando `=` ausente |
| Obtido | `Syntax error: expected '=' at pos=2` |
| Função detectora | `parse_statement`, `parser.c:56-59` |
| Posição informada | `pos=2` — índice do token, não linha/coluna |
| Código de saída | 1 |
| Situação | **Aprovado** (erro detectado corretamente) |

**Teste 05 — falta o `;`** (`let resultado = 10 + 5`):

| Aspecto | Constatação |
|---------|-------------|
| Obtido | `Syntax error: expected ';' at pos=6` |
| Função detectora | `parse_statement`, `parser.c:68-71` |
| Observação | `pos=6` é o índice do `T_EOF`. O parser acerta a detecção, mas aponta para o fim do arquivo |
| Situação | **Aprovado** |

**Teste 06 — parêntese não fechado** (`print((10 + 5);`):

| Aspecto | Constatação |
|---------|-------------|
| Obtido | `Syntax error: expected ')' at pos=7` |
| Função detectora | `parse_expression` no código original; após a melhoria, `parse_factor` (`parser.c:153-156`) — mesma mensagem e mesma posição |
| Situação | **Aprovado** |

Nos três casos a detecção está correta. O que falha é a **qualidade do diagnóstico**:
mensagem em `stdout`, sem linha, sem coluna, sem trecho do código, e o programa
aborta no primeiro erro sem tentar recuperação.

### 10.4 Um defeito estrutural em `parse`

Comandos consecutivos são encadeados assim (`parser.c:243-252`):

```c
if (root == NULL) root = stmt;
else {
    ASTNode* temp = root;
    while (temp->right != NULL) temp = temp->right;   // desce até o último "right"
    temp->right = stmt;
}
```

O ponteiro `right` acumula **dois significados incompatíveis**: em um `AST_BINARY_OP`
ele é o operando direito; aqui, ele vira "próximo comando". Enquanto todo comando for
`let` ou `print` (cujo `right` nasce `NULL`), o encadeamento funciona. Mas uma
expressão solta como comando quebra a invariante — testado em
`testes/97_expressao_solta.txt`:

```
5 + 3;
let x = 1;
print(x);
```

O laço desce por `root->right` até `AST_NUMBER(3)` e **pendura o comando `let` como
filho direito de um literal numérico**. O programa ainda imprime `1`, por sorte
(`eval_expression` ignora os filhos de um `AST_NUMBER`), mas a árvore resultante é
malformada. Registrado como L-08.

---

## 11. Análise da AST (`include/parser.h`)

```c
typedef enum {
    AST_NUMBER, AST_BINARY_OP, AST_VAR, AST_ASSIGN, AST_PRINT
} ASTNodeType;

typedef struct ASTNode {
    ASTNodeType type;
    int value;               // número, ou o caractere do operador
    char name[32];           // nome da variável
    struct ASTNode* left;
    struct ASTNode* right;
} ASTNode;
```

É um nó **uniforme**: a mesma struct serve a todos os tipos, e cada campo só tem
sentido para alguns deles. Simplifica o código e desperdiça memória (todo nó carrega
32 bytes de nome, mesmo um literal `5`), mas dispensa union e cast.

### AST de `testes/05b_ast_exemplo.txt`

Entrada:

```
let x = 5 + 3;
print(x);
```

Saída real do programa:

```
AST:
AST_ASSIGN(x)
  AST_BINARY_OP(+)
    AST_NUMBER(5)
    AST_NUMBER(3)

Program output:
8
```

Representação gráfica da árvore **completa** (incluindo o que `print_ast` omite):

```mermaid
graph TD
    A["AST_ASSIGN<br/>name = x"] -->|left| B["AST_BINARY_OP<br/>value = '+'"]
    B -->|left| C["AST_NUMBER<br/>value = 5"]
    B -->|right| D["AST_NUMBER<br/>value = 3"]
    A -.->|"right<br/>(próximo comando)"| E["AST_PRINT"]
    E -->|left| F["AST_VAR<br/>name = x"]
    style E stroke-dasharray: 5 5
    style F stroke-dasharray: 5 5
```

**Respostas:**

- **Qual nó representa a atribuição?** `AST_ASSIGN`, a raiz do primeiro comando.
- **Onde o nome `x` é guardado?** No campo `name[32]` do nó `AST_ASSIGN`, copiado do token identificador em `create_node(AST_ASSIGN, 0, var.name, expr, NULL)` (`parser.c:85`).
- **Quais nós representam os números?** Os dois `AST_NUMBER`, folhas com `value = 5` e `value = 3` e ambos os ponteiros `NULL`.
- **Qual nó representa a soma?** O `AST_BINARY_OP`. Detalhe de implementação notável: o operador é guardado no campo `value` (um `int`) como o **código do caractere** `'+'` (43). Por isso `print_ast` o imprime com `%c` e `eval_expression` faz `switch (node->value) { case '+': ... }`.
- **Como `left` e `right` são usados?** Em `AST_BINARY_OP`, são os dois operandos. Em `AST_ASSIGN` e `AST_PRINT`, `left` é a expressão e `right` fica livre — e é justamente esse `right` livre que `parse` reaproveita como lista encadeada de comandos (seção 10.4).

**Limitação evidenciada aqui (L-06):** os nós desenhados tracejados **existem** na
memória, mas nunca são impressos. `print_ast` recursa em `left` para `AST_ASSIGN` e
`AST_PRINT`, e nunca em `right` — logo, só o primeiro comando de qualquer programa
aparece na listagem da AST.

---

## 12. Análise da tabela de símbolos (`src/interpreter.c`)

```c
typedef struct { char name[32]; int value; } Symbol;
typedef struct { Symbol symbols[128]; int count; } SymbolTable;
```

É um **vetor de pares nome–valor com busca linear**, com capacidade fixa de 128
variáveis. A tabela é uma variável **local de `interpret`** (`interpreter.c:145`),
ou seja, vive na pilha e é destruída ao fim da execução — não há escopos aninhados,
funções ou blocos, então um único ambiente global basta.

| Função | Comportamento |
|--------|---------------|
| `init_symbol_table` | Apenas `table->count = 0`. Os nomes antigos não são apagados, o que é seguro porque `count` delimita a parte válida |
| `lookup_symbol` | Percorre `0..count-1` comparando com `strcmp`. Se não achar: mensagem + `exit(1)` |
| `set_symbol` | Primeiro procura o nome; se existir, **atualiza** o valor; se não, **insere** na posição `count` e incrementa. Acima de 128, erro de estouro |

Diferente do vetor de tokens, `set_symbol` **verifica o limite** (`if (table->count < 128)`)
antes de escrever — a mesma constante 128, tratada com cuidado aqui e sem nenhuma
verificação no lexer. A inconsistência é, em si, um achado da análise.

### Testes de execução

| Teste | Arquivo | Saída real | Classificação |
|-------|---------|-----------|---------------|
| Variável definida | `06b_var_definida.txt` | `30`, exit 0 | Sucesso |
| Variável indefinida | `07_var_indefinida.txt` | `Runtime error: undefined variable 'idade'`, exit 1 | **Erro semântico**, detectado em tempo de execução |
| Divisão por zero | `08_divisao_zero.txt` | `Runtime error: division by zero`, exit 1 | **Erro de execução** (aritmético) |

### Pergunta obrigatória: por que a variável indefinida só é detectada pelo interpretador?

Porque são **duas perguntas diferentes**. O parser responde apenas *"esta sequência de
tokens tem a forma de um comando válido?"*. Para `print(idade);` a resposta é sim: a
forma `print ( EXPRESSAO ) ;` está perfeitamente respeitada, e `idade` é um
`T_IDENTIFIER` legítimo naquela posição. Nada na **sintaxe** distingue uma variável
declarada de uma não declarada.

Saber se `idade` existe é uma pergunta **semântica**: exige um ambiente que associe
nomes a declarações, construído percorrendo o programa e registrando cada `let`. Em um
compilador clássico, esse trabalho pertence a uma fase de **análise semântica**, entre
o parser e a geração de código, que constrói a tabela de símbolos em tempo de
compilação e reporta o erro **antes** de qualquer execução.

Este projeto **não tem essa fase**. A tabela de símbolos só passa a existir dentro de
`interpret`, preenchida à medida que os `AST_ASSIGN` são executados. O erro só pode,
portanto, aparecer quando a execução alcança o `print` — e um programa como

```
print(idade);
let idade = 30;
```

falha, enquanto a ordem inversa funciona. Em uma linguagem com análise semântica, o
diagnóstico independeria da ordem de execução. Registrado como L-09.

---

## 13. Análise do interpretador (`src/interpreter.c`)

O interpretador é composto por três funções em camadas:

```mermaid
graph TD
    I["interpret(root)<br/>cria a SymbolTable e percorre<br/>a lista de comandos via ->right"]
    I --> S["exec_statement(node, table)<br/>despacha por tipo de comando"]
    S -->|AST_ASSIGN| E1["eval_expression(node->left)<br/>+ set_symbol(name, valor)"]
    S -->|AST_PRINT| E2["eval_expression(node->left)<br/>+ printf(\"%d\")"]
    S -->|expressão solta| E3["eval_expression(node)<br/>resultado descartado"]
    E1 --> EV["eval_expression<br/>recursão sobre a árvore"]
    E2 --> EV
    E3 --> EV
```

- **`interpret`** (`interpreter.c:144`) inicializa a tabela e itera `current = current->right`, executando um comando por vez. É aqui que a lista encadeada montada por `parse` é consumida.
- **`exec_statement`** (`interpreter.c:106`) é um `switch` sobre `node->type`. `AST_ASSIGN` avalia e armazena; `AST_PRINT` avalia e imprime; `AST_NUMBER`/`AST_VAR`/`AST_BINARY_OP` avaliam e **descartam** o resultado (expressões soltas).
- **`eval_expression`** (`interpreter.c:54`) é o coração recursivo: um literal devolve seu `value`; uma variável consulta a tabela; um `AST_BINARY_OP` avalia recursivamente `left` e `right` e aplica o operador. A divisão testa `right_val == 0` antes de dividir.

A recursão de `eval_expression` é uma travessia **pós-ordem**: os dois filhos são
avaliados antes do nó, exatamente como se calcula uma expressão à mão de dentro para
fora. É por isso que **a estrutura da árvore determina o resultado numérico** — e por
isso um erro de precedência no parser produz um resultado aritmeticamente errado, e
não um erro visível. É a ponte para a seção 16.

---

## 14. Classificação do projeto: compilador, interpretador ou transpiler?

**É um interpretador de árvore (*tree-walking interpreter*).**

| Pergunta | Resposta | Evidência no código |
|----------|----------|---------------------|
| Produz algum arquivo de saída? | Não | Nenhum `fopen` em modo escrita em todo o projeto; o único `fopen` é `"r"` em `utils.c:10` |
| Gera assembly? | Não | Não há nenhuma emissão de texto de instruções |
| Gera bytecode? | Não | Não existe conjunto de instruções, nem vetor de código, nem máquina virtual |
| Gera código C? | Não | Nada é escrito; a única saída é o `printf("%d\n", value)` do resultado |
| Percorre a AST calculando o resultado? | **Sim** | `eval_expression` (`interpreter.c:54`) retorna `int` diretamente; `exec_statement` (`interpreter.c:106`) imprime na hora |

A prova mais direta é a assinatura das funções. Em um compilador, a fase final teria
uma assinatura do tipo `void gen_code(ASTNode*, FILE* out)` — recebendo um destino e
**emitindo** algo. Aqui, a fase final é `int eval_expression(ASTNode*, SymbolTable*)`:
ela **devolve um valor já calculado**. Não há tradução; há execução.

### Distinção conceitual

| Categoria | Definição | Este projeto |
|-----------|-----------|--------------|
| **Compilador** | Traduz o programa-fonte para outra representação (assembly, bytecode, código de máquina) e termina. A execução é um passo separado e posterior | ✗ nada é traduzido |
| **Interpretador** | Executa o programa diretamente, produzindo seus efeitos durante a análise da estrutura | ✓ **é o caso** |
| **Transpiler** | Traduz entre linguagens de nível equivalente (ex.: TypeScript → JavaScript) | ✗ nenhuma linguagem de destino |

### O que o projeto realmente é, em termos de arquitetura de compiladores

Um **front-end completo sem back-end**. As fases de análise — léxica, sintática e
construção da AST — são as mesmas de um compilador real e estão todas presentes. O que
falta é tudo que vem depois da AST: análise semântica dedicada, representação
intermediária, otimização e geração de código. No lugar do back-end, há um avaliador
que consome a AST diretamente.

O nome "Mini C Compiler" é, portanto, **impreciso** — e o próprio autor reconhece isso
no README: *"Currently, the project functions as an interpreter"*. A ambição declarada
de gerar bytecode ou código de máquina é justamente o back-end ausente.

---

## 15. Resultados dos testes

Todos os testes foram executados duas vezes: com o binário compilado do código
original (`mini-c-original`) e com o binário após a melhoria da seção 17. As saídas
integrais estão em `evidencias/saidas_completas_ANTES.txt` e
`evidencias/saidas_completas_DEPOIS.txt`.

| ID | Categoria | Entrada | Resultado esperado | Obtido (original) | Situação |
|----|-----------|---------|--------------------|-------------------|----------|
| T01 | Válido | `examples/test.txt` | `10` | `10` | ✅ Aprovado |
| T02 | Léxico | `let valor = 10 @ 2;` | Erro léxico no `@` | `Unknown character: @`, exit 1 | ✅ Aprovado |
| T03 | Sintático | `let resultado 10 + 5;` | Erro: `=` esperado | `Syntax error: expected '=' at pos=2`, exit 1 | ✅ Aprovado |
| T04 | Sintático | `let resultado = 10 + 5` | Erro: `;` esperado | `Syntax error: expected ';' at pos=6`, exit 1 | ✅ Aprovado |
| T05 | Sintático | `print((10 + 5);` | Erro: `)` esperado | `Syntax error: expected ')' at pos=7`, exit 1 | ✅ Aprovado |
| T06 | Execução | `print(idade);` | Erro semântico: variável indefinida | `Runtime error: undefined variable 'idade'`, exit 1 | ✅ Aprovado |
| T07 | Execução | `let resultado = 10 / 0;` | Erro de execução: divisão por zero | `Runtime error: division by zero`, exit 1 | ✅ Aprovado |
| T08 | Expressão | `print(2 * 3 + 4);` | `10` | **`14`** | ❌ **Reprovado** |
| T09 | Expressão | `print(10 - 3 - 2);` | `5` | **`9`** | ❌ **Reprovado** |
| T10 | Extensão | `testes/10_melhoria.txt` | `10 5 10 14 20 12` | **`14 9 50 14 20 8`** | ❌ Reprovado antes / ✅ **Aprovado depois** |

### Testes complementares (limites e casos de borda)

| ID | Entrada | Esperado | Obtido | Situação |
|----|---------|----------|--------|----------|
| T11 | `./mini-c` sem argumento | Mensagem de uso, exit ≠ 0 | Mensagem em `stderr`, exit 1 | ✅ Aprovado |
| T12 | Arquivo inexistente | Erro de abertura | `Error opening file: No such file or directory`, exit 1 | ✅ Aprovado |
| T13 | Variável definida antes do uso (`06b`) | `30` | `30` | ✅ Aprovado |
| T14 | 100 comandos `let` (501 tokens) | Erro claro de limite | `malloc(): corrupted top size`, SIGABRT (exit 134) | ❌ **Reprovado** — corrupção de heap |
| T15 | Identificador com 40 caracteres | Erro ou truncamento explícito | Identificador **partido em dois tokens**, seguido de erro sintático enganoso | ❌ **Reprovado** |
| T16 | `let 5 = 3;` | Erro: identificador esperado | **Aceito** — variável de nome vazio é criada | ❌ **Reprovado** |
| T17 | Expressão solta antes de outros comandos | AST bem formada | Comando pendurado como filho de um `AST_NUMBER` | ❌ **Reprovado** |

Balanço: as três categorias de erro que o enunciado pede (léxico, sintático,
semântico/execução) são **todas detectadas corretamente**. O que o projeto erra são
(a) o **resultado aritmético** de expressões sem parênteses e (b) o comportamento nos
**limites** das estruturas de tamanho fixo.

---

## 16. Análise de precedência e associatividade

### 16.1 Resultados observados no código original

| Teste | Entrada | Esperado | Obtido | Situação |
|-------|---------|----------|--------|----------|
| A | `print(2 * 3 + 4);` | `10` | `14` | ❌ Incorreto |
| B | `print(10 - 3 - 2);` | `5` | `9` | ❌ Incorreto |
| C | `print(2 + 3 * 4);` | `14` | `14` | ⚠️ Correto **por acidente** |

### 16.2 Diagnóstico: por que acontece

O trecho responsável é o laço final do `parse_expression` original:

```c
current = tokens->tokens[*pos];
while (current.type == T_PLUS || current.type == T_MINUS ||
       current.type == T_MULT || current.type == T_DIV) {
    /* ... obtém o caractere do operador ... */
    (*pos)++;
    ASTNode* right = parse_expression(tokens, pos);   // ← recursão à DIREITA
    left = create_node(AST_BINARY_OP, op, NULL, left, right);
    current = tokens->tokens[*pos];
}
```

Dois defeitos independentes, ambos nesta linha:

1. **Todos os operadores no mesmo `while`.** Não existe distinção entre `+`/`-` e `*`/`/`, logo não existe precedência alguma.
2. **`right` é uma expressão inteira, não um operando.** A chamada recursiva consome *todo o resto da expressão* antes de voltar. Consequência: o primeiro operador encontrado fica sempre na raiz da árvore, e tudo que vem depois vira sua subárvore direita — associatividade à direita para todos os operadores.

### 16.3 Comparação das árvores

**Teste A — `2 * 3 + 4`**

```mermaid
graph TD
    subgraph OBTIDO["OBTIDO (original) = 14  ❌"]
        A1["*"] --> A2["2"]
        A1 --> A3["+"]
        A3 --> A4["3"]
        A3 --> A5["4"]
    end
    subgraph CORRETO["CORRETO (após a melhoria) = 10  ✅"]
        B1["+"] --> B2["*"]
        B2 --> B3["2"]
        B2 --> B4["3"]
        B1 --> B5["4"]
    end
```

Saída real do parser original:

```
AST_PRINT
  AST_BINARY_OP(*)          ← multiplicação na RAIZ: avaliada por último
    AST_NUMBER(2)
    AST_BINARY_OP(+)
      AST_NUMBER(3)
      AST_NUMBER(4)
```

Como `eval_expression` faz travessia pós-ordem, o nó mais **fundo** é calculado
primeiro. Com o `*` na raiz, a multiplicação vira a **última** operação — o oposto do
que a precedência exige. O resultado é `2 * (3 + 4) = 14`.

**Teste B — `10 - 3 - 2`**

```mermaid
graph TD
    subgraph OBT["OBTIDO (original) = 9  ❌"]
        C1["−"] --> C2["10"]
        C1 --> C3["−"]
        C3 --> C4["3"]
        C3 --> C5["2"]
    end
    subgraph COR["CORRETO (após a melhoria) = 5  ✅"]
        D1["−"] --> D2["−"]
        D2 --> D3["10"]
        D2 --> D4["3"]
        D1 --> D5["2"]
    end
```

Aqui a precedência é irrelevante — os dois operadores são iguais. O que falha é a
**associatividade**: a subtração é associativa à esquerda em qualquer linguagem
convencional, logo `10 - 3 - 2` significa `(10 - 3) - 2 = 5`. A recursão à direita
produz `10 - (3 - 2) = 9`. O mesmo vale para a divisão: `100 / 5 / 2` devolvia `50`
(`100 / (5 / 2)` = `100 / 2`) em vez de `10`.

**Teste C — `2 + 3 * 4` = 14 (correto, mas pelo motivo errado)**

Este é o caso mais instrutivo do trabalho. A árvore gerada é `2 + (3 * 4)`, que é
exatamente a árvore correta — mas **não porque o parser respeitou a precedência**, e
sim porque a recursão à direita agrupa tudo à direita, e nesse caso específico
agrupar à direita coincide com o que a precedência exigiria. Trocando a ordem dos
operadores (teste A), a mesma regra produz o resultado errado.

É um lembrete prático de por que um único caso de teste que passa não prova nada: a
implementação estava errada nos três casos, e o teste C não conseguia detectá-la.

### 16.4 Operadores não afetados

Expressões com **parênteses explícitos** sempre estiveram corretas
(`(10 + 5) * 2 = 30`, teste T03), porque o agrupamento explícito é tratado no ramo
`T_LPAREN` e não depende da precedência implícita. Isso delimita com precisão o
escopo do defeito: **apenas expressões sem parênteses com mais de um operador**.

---

## 17. Descrição da melhoria individual

### 17.1 Opção escolhida

**Opções 9 e 10 do enunciado, combinadas: corrigir a precedência dos operadores e a
associatividade de `-` e `/`.**

As duas foram tratadas em conjunto porque **têm a mesma causa raiz** — a regra única
e ambígua de expressão em `parse_expression`. Corrigir uma sem a outra exigiria mexer
exatamente no mesmo laço duas vezes. A escolha também fecha o ciclo da Etapa 8:
diagnóstico (seção 16) → correção → validação (seção 17.6), reaproveitando T08 e T09
como testes de regressão.

> **Observação de honestidade acadêmica:** o enunciado prevê que o professor distribua
> ou aprove temas distintos. Esta escolha foi feita por conta própria, pelo
> encadeamento com a Etapa 8 descrito acima; caso outro tema tenha sido designado, a
> troca é direta, pois a melhoria está isolada em uma única função de `src/parser.c`.

### 17.2 Problema

Expressões sem parênteses com mais de um operador eram avaliadas com precedência
inexistente e associatividade à direita, produzindo **resultados aritmeticamente
errados sem qualquer mensagem de erro** — a pior categoria de defeito, porque o
programa parece funcionar.

### 17.3 Comportamento anterior (saída real, `evidencias/comparacao_melhoria.txt`)

```
$ ./mini-c-original testes/10_melhoria.txt
14      ← let a = 2 * 3 + 4;         esperado 10
9       ← let b = 10 - 3 - 2;        esperado 5
50      ← let c = 100 / 5 / 2;       esperado 10
14      ← let d = 2 + 3 * 4;         esperado 14  (correto por acaso)
20      ← let e = (2 + 3) * 4;       esperado 20  (parênteses explícitos)
8       ← let f = 2 + 3 * 4 - 6 / 3; esperado 12
```

### 17.4 Comportamento desejado

Precedência convencional (`*` e `/` antes de `+` e `-`) e associatividade à esquerda
para os quatro operadores, mantendo o comportamento já correto dos parênteses.

### 17.5 Implementação

**Arquivo alterado:** `src/parser.c` (único arquivo do projeto modificado).

**Funções criadas:** `parse_factor`, `parse_term` (ambas `static`).
**Função reescrita:** `parse_expression`.
**Funções intocadas:** `create_node`, `parse_statement`, `parse`, `print_ast`, e a
totalidade de `lexer.c`, `interpreter.c`, `utils.c`, `main.c` e dos headers.

A gramática ambígua foi substituída por uma **hierarquia de três níveis, um por nível
de precedência**:

```ebnf
expressao = termo , { ( "+" | "-" ) , termo } ;
termo     = fator , { ( "*" | "/" ) , fator } ;
fator     = NUMERO | IDENT | "(" , expressao , ")" ;
```

```c
static ASTNode* parse_term(TokenList* tokens, int* pos) {
    ASTNode* left = parse_factor(tokens, pos);

    while (tokens->tokens[*pos].type == T_MULT ||
           tokens->tokens[*pos].type == T_DIV) {
        char op = (tokens->tokens[*pos].type == T_MULT) ? '*' : '/';
        (*pos)++;
        ASTNode* right = parse_factor(tokens, pos);   // apenas um FATOR à direita
        left = create_node(AST_BINARY_OP, op, NULL, left, right);
    }
    return left;
}
```

**Decisões de implementação e o porquê de cada uma:**

1. **Laço `while` no lugar de recursão à direita.** É esta troca que produz a associatividade à esquerda. A cada volta, a árvore já construída vira o filho **esquerdo** do novo nó (`create_node(..., left, right)`), acumulando à esquerda. `10 - 3 - 2` monta `(10-3)` na primeira volta e `((10-3)-2)` na segunda.
2. **Um nível de função por nível de precedência.** A precedência deixa de depender de qualquer verificação em tempo de execução e passa a estar codificada na **estrutura da gramática**: como o operando de `+`/`-` é um *termo* — que já consumiu todos os `*` e `/` adjacentes —, a multiplicação fica necessariamente mais funda na árvore e, na travessia pós-ordem, é avaliada antes.
3. **`parse_factor` volta a chamar `parse_expression` dentro dos parênteses.** Fecha o ciclo da recursão e permite aninhamento de qualquer profundidade, preservando o comportamento correto que os parênteses já tinham.
4. **`static` em `parse_term` e `parse_factor`.** São detalhes internos do parser; nada fora de `parser.c` deve enxergá-las. `parse_expression` permanece não-estática para não alterar a interface já usada por `parse_statement`.
5. **Comparações explícitas no lugar do `switch` sobre `TokenType`.** Além de mais curto para dois casos, elimina os **nove avisos `-Wswitch`** que o `switch` incompleto do original gerava (comparar `evidencias/warnings_build.txt` com `evidencias/warnings_build_DEPOIS.txt`).
6. **Nenhuma alteração no lexer, no interpretador ou nas structs.** Deliberado: mantém o risco de regressão restrito a uma função e torna o diff auditável na defesa.

### 17.6 Resultado obtido (saída real, após a melhoria)

```
$ ./mini-c testes/10_melhoria.txt
10   ✅   5   ✅   10   ✅   14   ✅   20   ✅   12   ✅
```

| Entrada | Antes | Depois | Correto |
|---------|-------|--------|---------|
| `2 * 3 + 4` | 14 ❌ | **10** ✅ | 10 |
| `10 - 3 - 2` | 9 ❌ | **5** ✅ | 5 |
| `100 / 5 / 2` | 50 ❌ | **10** ✅ | 10 |
| `2 + 3 * 4` | 14 ✅ | **14** ✅ | 14 |
| `(2 + 3) * 4` | 20 ✅ | **20** ✅ | 20 |
| `2 + 3 * 4 - 6 / 3` | 8 ❌ | **12** ✅ | 12 |

AST de `print(2 * 3 + 4);` **depois** da melhoria — a multiplicação agora está mais
funda que a soma, logo é avaliada primeiro:

```
AST_PRINT
  AST_BINARY_OP(+)
    AST_BINARY_OP(*)
      AST_NUMBER(2)
      AST_NUMBER(3)
    AST_NUMBER(4)
```

**Teste de regressão.** Todos os demais testes foram reexecutados com o binário novo:

| Verificação | Antes | Depois |
|-------------|-------|--------|
| `examples/test.txt` | `10` | `10` ✅ |
| `01_lexico_valido` | `127` | `127` ✅ |
| `03_sintatico_valido` (parênteses) | `30` | `30` ✅ |
| `05b_ast_exemplo` | `8` | `8` ✅ |
| `06b_var_definida` | `30` | `30` ✅ |
| Erro léxico `@` | detectado, exit 1 | detectado, exit 1 ✅ |
| Erros sintáticos `=` / `;` / `)` | detectados, exit 1 | detectados, mesmas mensagens e posições ✅ |
| Variável indefinida | detectada, exit 1 | detectada, exit 1 ✅ |
| Divisão por zero | detectada, exit 1 | detectada, exit 1 ✅ |

Nenhuma regressão.

### 17.7 Limitações que permaneceram

A melhoria foi deliberadamente restrita ao seu escopo. Continuam em aberto, e estão
catalogadas na seção 18:

- o estouro do vetor de 128 tokens (L-02) — **ainda causa corrupção de heap**;
- a ausência de linha e coluna nas mensagens de erro (L-04);
- os parênteses invisíveis em `print_tokens` (L-05);
- a impressão parcial da AST (L-06);
- os vazamentos de memória da lista de tokens e da AST (L-07);
- a ausência de análise semântica separada (L-09);
- a ausência de operadores unários — **`-5` continua sendo um erro de sintaxe**, porque `parse_factor` não trata o menos unário. A correção seria acrescentar um nível `unario = [ "-" ] , fator` entre `termo` e `fator`.

---

## 18. Limitações encontradas

Cada limitação abaixo foi **comprovada por execução**, não inferida da leitura.

| ID | Limitação | Local | Evidência |
|----|-----------|-------|-----------|
| L-01 | Precedência e associatividade incorretas | `parser.c`, `parse_expression` original | `2*3+4` = 14; `10-3-2` = 9 — **corrigida na seção 17** |
| L-02 | Vetor de tokens fixo em 128 **sem verificação de limite** | `lexer.c:28` e `lexer.c:66,94,96,98,105-112,121` | `malloc(): corrupted top size`, SIGABRT com 151 tokens; corrupção **silenciosa** entre 129 e ~131 |
| L-03 | Tabela de símbolos limitada a 128 variáveis | `interpreter.h`, `set_symbol` | Limite **verificado** no código (erro claro), diferente de L-02 |
| L-04 | Nenhuma informação de linha/coluna nos erros | `lexer.h` (struct `Token`), todas as mensagens do parser | `Syntax error: expected ';' at pos=6` — índice de token, inútil em arquivo grande |
| L-05 | `print_tokens` não imprime `(` e `)` | `lexer.c:130` | Aviso `-Wswitch` do compilador + listagem de tokens do teste 01 sem os parênteses |
| L-06 | `print_ast` mostra **apenas o primeiro comando** | `parser.c:261` | `examples/test.txt` tem 3 comandos; a AST impressa mostra 1 |
| L-07 | Lista de tokens e nós da AST nunca são liberados | `lexer.c:28`, `parser.c:10` | Nenhum `free` correspondente (o buffer do arquivo, esse sim, é liberado em `main.c:42`) |
| L-08 | `right` acumula dois papéis: operando e "próximo comando" | `parser.c:243-252` | `testes/97_expressao_solta.txt` — comando pendurado como filho de `AST_NUMBER` |
| L-09 | Não há fase de análise semântica separada | ausência arquitetural | `print(idade); let idade = 30;` falha, enquanto a ordem inversa funciona |
| L-10 | Identificador com mais de 31 caracteres é **partido em dois tokens** | `lexer.c:82` (`j < 31` interrompe a cópia mas não descarta o resto) | `testes/98_identificador_longo.txt` → `IDENT(aaa…31)` + `IDENT(aaaaaaaaa)` e erro sintático enganoso |
| L-11 | `let` não valida que o próximo token seja um identificador | `parser.c:48-59` | `let 5 = 3;` é **aceito**, criando variável de nome vazio |
| L-12 | Erros vão para `stdout`, não `stderr`, exceto em `main` | `lexer.c`, `parser.c`, `interpreter.c` | `./mini-c arq.txt > /dev/null` esconde toda mensagem de erro |
| L-13 | Sem recuperação de erros: o primeiro aborta o processo | `exit(1)` em todas as fases | Um arquivo com dois erros nunca reporta o segundo |
| L-14 | `_` não é aceito em identificadores | `lexer.c:82` (`isalnum`) | `meu_valor` → `Unknown character: _` |
| L-15 | Sem operadores unários | `parse_factor` / `parse_expression` original | `-5` e `print(-x);` são erros de sintaxe |
| L-16 | Linguagem mínima: só inteiros, sem tipos, condicionais, laços ou funções | projeto inteiro | — |
| L-17 | Sem testes automatizados no projeto original | ausência de `tests/`, `Makefile` ou CI | Suprido em parte por `testes/` e `evidencias/` desta entrega |

**As duas mais graves**, por ordem:

1. **L-02 (corrupção de heap).** É o único defeito com consequência de *segurança*, e o mais traiçoeiro: o comentário do código (`"initial size, can grow"`) **descreve um comportamento que não existe**. A correção é pequena — `realloc` dobrando a capacidade, ou uma verificação com mensagem de erro — mas exige tocar todos os pontos de inserção.
2. **L-01 (precedência/associatividade).** Produzia respostas erradas sem sinal algum de erro. Foi a limitação escolhida para correção nesta entrega.

---

## 19. Conclusão

O Mini C Compiler é um **front-end de compilador completo acoplado a um interpretador
de árvore**. As três fases de análise clássicas estão todas presentes e são
didaticamente legíveis: `lex` faz a varredura de caracteres com autômatos implícitos
(`isdigit`, `isalpha`), `parse` implementa descida recursiva sobre o vetor de tokens, e
`interpret` percorre a AST em pós-ordem. O que não existe é o back-end — nenhuma
representação intermediária, nenhuma otimização, nenhuma emissão de código —, e é por
isso que a classificação correta é **interpretador**, não compilador, apesar do nome.

Do ponto de vista de aprendizado, o achado mais valioso foi que **a estrutura da árvore
é o significado do programa**. O bug de precedência não é um erro de aritmética no
interpretador: `eval_expression` sempre esteve correta. O erro está na *forma* como o
parser monta a árvore, e o interpretador apenas obedece fielmente à árvore errada. Isso
mostra, de maneira concreta, por que a gramática não é burocracia: a hierarquia
`expressao → termo → fator` **é** a definição de precedência, e escrevê-la de outro
jeito muda o resultado dos programas.

O segundo achado foi metodológico. O teste C (`2 + 3 * 4 = 14`) passava no código
original — e passava pelo motivo errado. Se a bateria de testes tivesse apenas esse
caso, o defeito teria sido declarado inexistente. Foi preciso variar a *ordem* dos
operadores (teste A) e repetir o *mesmo* operador (teste B) para expor a falha.
Analogamente, o estouro do vetor de tokens **não se manifesta** com 131 tokens e só
aborta com 151: testar apenas o caso pequeno teria dado um falso "aprovado". Em ambos
os casos, o teste que passou era menos informativo que o teste que falhou.

A melhoria implementada — a hierarquia de três níveis com laços iterativos —
corrigiu os quatro operadores de uma vez, alterando um único arquivo, sem regressão em
nenhum dos dezessete testes e ainda eliminando nove avisos do compilador. As
limitações restantes estão catalogadas na seção 18 com evidência reproduzível, e a
mais grave delas (L-02, corrupção de heap) fica registrada como o próximo passo
natural do projeto.

---

## 20. Referências

IRONRINOX (Rino Di Paola). **Mini C Compiler**. GitHub. Disponível em:
https://github.com/ironrinox/mini-c-compiler. Acesso em: 21 ago. 2026.

MURILLOED. **Atividade Individual — Análise do Mini C Compiler**. GitHub. Disponível em:
https://github.com/murilloed/Compiladores_Projetos/blob/main/desafios/Atividade_Individual_Analise_Mini_C_Compiler.md.
Acesso em: 21 ago. 2026.

AHO, A. V.; LAM, M. S.; SETHI, R.; ULLMAN, J. D. **Compiladores: princípios, técnicas e
ferramentas**. 2. ed. São Paulo: Pearson Addison-Wesley, 2008. (Capítulos 2 a 4 —
análise léxica, análise sintática descendente recursiva, gramáticas e precedência de
operadores.)

ISO/IEC 9899:2011. **Programming languages — C**. (Referência para o comportamento de
`strncpy`, `fread`/`ftell` em modo texto e para o conceito de comportamento indefinido
invocado na análise de L-02.)

---

### Declaração de uso de ferramentas de IA

Ferramentas de inteligência artificial foram utilizadas neste trabalho como apoio à
análise e à redação: na organização e revisão do texto do relatório, na geração dos
diagramas em Mermaid e na sugestão de casos de teste de borda.

Todo o código-fonte analisado foi lido diretamente no repositório original; **todas as
saídas de terminal reproduzidas neste relatório são execuções reais**, capturadas em
`evidencias/` e reproduzíveis pelos comandos documentados na seção 5. A melhoria da
seção 17 foi implementada, compilada e testada no ambiente descrito na seção 4.

A responsabilidade pela compreensão, verificação e defesa oral de cada afirmação deste
documento é integralmente do estudante.
