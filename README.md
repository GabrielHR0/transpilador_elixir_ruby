# Como construir um transpilador

Um transpilador é um compilador cujo *target* é outra linguagem de alto nível. O pipeline canônico:

```
fonte → Lexer → Parser → AST → (análise semântica) → IR → Otimizações → Codegen → destino
```

## Estágios essenciais

1. **Lexer/Tokenizer** — transforma texto em tokens (`NUMBER`, `IDENT`, `+`, `(`...). Cuide de posição (linha/coluna) para erros.
2. **Parser** — tokens → AST (Árvore Sintática Abstrata). Pode ser *recursive descent* (manual, simples) ou gerador (ANTLR, PEG, tree-sitter).
3. **AST** — o coração. Defina nós tipados: `Literal`, `BinaryOp`, `Call`, `If`, `Function`. Imutáveis e com *span* para diagnósticos.
4. **Análise semântica** — tabela de símbolos, escopos, checagem de tipos, resolução de nomes. É aqui que a maioria dos transpiladores "de brinquedo" falha.
5. **IR (opcional, recomendada)** — representação intermediária. Para transpiladores simples pode ser uma AST anotada; para casos sérios, algo como três-endereços ou SSA.
6. **Otimizações (opcional)** — dobramento constante, dead code elimination.
7. **Codegen** — IR/AST → strings da linguagem alvo. Idealmente via *printer* que também constrói uma AST da linguagem destino (evita concatenação de strings frágil).

## Estrutura de diretórios sugerida

```
lib/
  transpilador/
    token.ex
    lexer.ex
    parser.ex
    ast.ex
    codegen.ex
    cli.ex
test/
  lexer_test.exs
  parser_test.exs
  fixtures/        # entrada + saída esperada
```

## Princípios que evitam retrabalho

- **Visitor pattern** (ou `match`/pattern matching): percorra a AST sem espalhar lógica.
- **Separe parse de codegen sempre que possível**: um transpilador A→B e A→C compartilham front-end; só o back-end muda.
- **Diagnósticos ricos** desde o início: `span` em todo nó, mensagens com linha/coluna, recuperação de erro no parser.
- **Teste por *fixtures***: arquivo `.in` → arquivo `.out` esperado. Golden tests escalam bem.
- **Nada de regex para parsing de verdade** — só para o lexer, e mesmo assim com cuidado.

## Escolhas práticas

- Linguagens pequenas (ex.: JSON→YAML, DSL→JS): recursive descent manual + AST + printer. ~500 linhas.
- Linguagens complexas (ex.: TS→JS, Python→JS): front-end robusto (SWC/tree-sitter/Babel) e foque no lowering + codegen.
- Se o alvo é JS/TS, gerar via **AST de destino + generator** (ex.: `@babel/generator`) em vez de concatenar strings.
