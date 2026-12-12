# Transpilador Elixir → Ruby

## Documentação do Trabalho

---

### 1. Linguagem de Origem
**Elixir (subconjunto)** - Uma linguagem funcional, dinâmica, que roda na VM do Erlang (BEAM). O transpilador suporta um subconjunto significativo incluindo:
- Variáveis e pattern matching
- Funções nomeadas (`def`, `defp`) com parâmetros posicionais, nomeados e valores padrão
- Múltiplas cláusulas de função (dispatch por aridade)
- Estruturas de controle: `if`, `unless`, `case`, `cond`, `while`
- Operadores aritméticos, lógicos, de comparação
- Pipe operator (`|>`)
- Módulos (`defmodule`), alias
- Estruturas de dados: listas, tuplas, maps, keyword lists
- Chamadas de funções de módulos padrão (`Enum`, `List`, `Map`, `String`, `IO`, `Kernel`)

---

### 2. Linguagem de Destino
**Ruby** - Linguagem orientada a objetos, dinâmica, interpretada. O código gerado roda no MRI (Matz's Ruby Interpreter) versão 3.0+.

---

### 3. Justificativa
Este transpilador permite **migrar código Elixir para Ruby**, possibilitando:
- **Reutilização de lógica de negócio** escrita em Elixir em projetos Ruby/Rails existentes
- **Execução em ambientes** onde apenas Ruby está disponível (muitos servidores web, CI/CD, sistemas legados)
- **Integração gradual** - times podem converter módulos isolados sem reescrever tudo
- **Aprendizado cruzado** - desenvolvedores Ruby podem entender código Elixir através da transpilação

A escolha de Ruby como destino se deve à similaridade semântica (tipagem dinâmica, closures, módulos/classes, exceções) e ao ecossistema maduro para aplicações web.

---

### 4. Tokens Suportados pela Análise Léxica

#### Palavras Reservadas
```
def, defp, defmodule, if, unless, case, cond, while,
do, end, else, elsif, fn, ->,
alias, import, use,
and, or, not,
true, false, nil,
when, match?, in
```

#### Operadores e Símbolos
```
Aritméticos:    +  -  *  /  div  rem
Comparação:     ==  !=  ===  !==  <  >  <=  >=
Lógicos:        and  or  not  &&  ||  !
Pipe:           |>
Atribuição:     =
Atualização:    | (em maps: %{m | key: val})
Acesso:         .  []  .()
Tupla/Lista:    { }  [ ]
Map/Keyword:    %{ }  %{ | }  [key: val]
Outros:         ,  ;  :  ::  \\  @  &  ^  <-
```

#### Literais
| Tipo | Exemplos |
|------|----------|
| Inteiro (decimal) | `42`, `1_000_000` |
| Inteiro (hex) | `0xFF`, `0x1A_FF` |
| Inteiro (binário) | `0b1010`, `0b1_0001` |
| Inteiro (octal) | `0o17`, `0o7_55` |
| Float | `3.14`, `1.5e10`, `1_000.0` |
| Átomo | `:ok`, `:erro`, `:"com espaços"` |
| String | `"olá"`, `"interpolação #{var}"` |
| Char (codepoint) | `?a`, `?\n` |
| Lista | `[1, 2, 3]`, `[]` |
| Tupla | `{:ok, 42}`, `{}` |
| Map | `%{a: 1, "b" => 2}`, `%{}` |
| Keyword list | `[a: 1, b: 2]` |
| Função anônima | `fn x -> x * 2 end`, `&(&1 * 2)` |

#### Identificadores
- Variáveis: `snake_case` começando com minúscula ou `_`
- Módulos/Alias: `PascalCase` ou `Modulo.Submodulo`
- Funções: `snake_case` com sufixos opcionais `?`, `!`, `=`

---

### 5. Gramática (EBNF Simplificada)

```
programa        = {statement} ;

statement       = defmodule_stmt
                | def_stmt
                | alias_stmt
                | expr_stmt
                ;

defmodule_stmt  = "defmodule" modulo_caminho "do" {statement} "end" ;
modulo_caminho  = identificador { "." identificador } ;

def_stmt        = ("def" | "defp") nome_funcao
                  [ "(" [params] ")" | [params] ]
                  [ "when" guarda ]
                  ( "do" {statement} "end"
                  | "," "do:" expr )
                ;

params          = param { "," param } ;
param           = padrao [ "\\" expr ] ;
padrao          = var | literal | tupla | lista | map | "_" ;

alias_stmt      = "alias" modulo_caminho [ "as:" identificador ] ;

expr_stmt       = expr ;

expr            = pipe_expr ;

pipe_expr       = binary_expr { "|>" binary_expr } ;

binary_expr     = unary_expr { bin_op unary_expr } ;
bin_op          = "==" | "!=" | "===" | "!==" | "<" | ">" | "<=" | ">="
                | "and" | "or" | "&&" | "||"
                | "+" | "-" | "*" | "/" | "div" | "rem"
                | "in" | "=~" ;

unary_expr      = ["+" | "-" | "not" | "!"] primary_expr ;

primary_expr    = literal
                | var
                | "(" expr ")"
                | modulo_call
                | fn_expr
                | if_expr
                | unless_expr
                | case_expr
                | cond_expr
                | while_expr
                | list_expr
                | tuple_expr
                | map_expr
                | map_update_expr
                | dot_chain
                ;

modulo_call     = (identificador | modulo_caminho) "(" [args] ")" ;

fn_expr         = "fn" {clause_fn} "end" ;
clause_fn       = params_arrow "->" {statement} ;
params_arrow    = [ "(" [params] ")" ] ;

if_expr         = "if" expr ( "do" {statement} "end"
                | "," "do:" expr ["," "else:" expr] ) ;

unless_expr     = "unless" expr ( "do" {statement} "end"
                | "," "do:" expr ["," "else:" expr] ) ;

while_expr      = "while" expr "do" {statement} "end" ;

case_expr       = "case" expr "do" {clause_case} "end" ;
clause_case     = padrao ["when" guarda] "->" {statement} ;

cond_expr       = "cond" "do" {clause_cond} "end" ;
clause_cond     = expr "->" {statement} ;

list_expr       = "[" [expr {"," expr}] "]" ;
tuple_expr      = "{" [expr {"," expr}] "}" ;

map_expr        = "%{" [pair {"," pair}] "}" ;
map_update_expr = "%{" expr "|" [pair {"," pair}] "}" ;
pair            = (chave ":" expr) | (expr "=>" expr) ;
chave           = identificador ;

dot_chain       = primary_expr { "." identificador ["(" [args] ")"] } ;

args            = expr {"," expr} ;
guarda          = expr ;
var             = identificador ;
identificador   = letra {letra | dígito | "_"} ;
```

---

### 6. Instruções para Executar

#### Pré-requisitos
- **Elixir 1.14+** (testado com 1.20.5)
- **Erlang/OTP 25+** (testado com 26)
- **Ruby 3.0+** (para executar o código gerado)

#### Instalação e Build
```bash
# Clone o repositório
git clone https://github.com/GabrielHR0/transpilador_elixir_ruby.git
cd transpilador_elixir_ruby

# Instale dependências
mix deps.get

# Compile
mix compile

# Execute os testes
mix test
```

#### Transpilar um Arquivo
```bash
# Uso básico
mix transpilar arquivo.ex

# Gera arquivo.rb no mesmo diretório
# Exemplo:
# $ mix transpilar exemplo.ex
# Ruby gerado em exemplo.rb
```

#### Executar Código Gerado
```bash
# Após transpilar
ruby arquivo.rb
```

#### Exemplos de Uso

**Arquivo `exemplo.ex`:**
```elixir
defmodule Matematica do
  def fatorial(n) when n <= 1, do: 1
  def fatorial(n), do: n * fatorial(n - 1)

  def soma_lista(lista) do
    Enum.reduce(lista, 0, fn x, acc -> x + acc end)
  end
end

# Loop while
i = 0
while i < 5 do
  IO.puts("i = #{i}")
  i = i + 1
end

IO.puts(Matematica.fatorial(5))
IO.puts(Matematica.soma_lista([1, 2, 3, 4, 5]))
```

**Comandos:**
```bash
$ mix transpilar exemplo.ex
Ruby gerado em exemplo.rb

$ ruby exemplo.rb
i = 0
i = 1
i = 2
i = 3
i = 4
120
15
```

---

### 7. Arquitetura do Transpilador

```
┌─────────────┐     ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  Código     │────▶│  Lexer      │────▶│  Parser     │────▶│  Semântico  │
│  Fonte      │     │  (tokens)   │     │  (AST)      │     │  (análise)  │
└─────────────┘     └─────────────┘     └─────────────┘     └─────────────┘
                                                                        │
                                                                        ▼
┌─────────────┐     ┌─────────────┐     ┌─────────────┐     ┌─────────────┐
│  Código     │◀───│  Codegen    │◀───│  Resolver   │◀───│  AST        │
│  Ruby       │     │  (Ruby AST) │     │  (aliases)  │     │  Anotado    │
└─────────────┘     └─────────────┘     └─────────────┘     └─────────────┘
```

**Módulos Principais:**
- `Transpilador.Lexer` - Análise léxica com suporte a números em múltiplas bases, strings com interpolação, sigils
- `Transpilador.Ast` - Parser descendente recursivo com precedence climbing para expressões
- `Transpilador.Semantico` - Inferência de variáveis, detecção de variáveis não declaradas
- `Transpilador.Codegen` - Geração de código Ruby com resolução de aliases, mapeamento de stdlib

---

### 8. Cobertura dos Requisitos Obrigatórios

| Requisito | Status | Observação |
|-----------|--------|------------|
| Declaração/atribuição de variáveis | ✅ | `x = 1`, pattern matching `{a, b} = {1, 2}` |
| Entrada/saída padrão | ✅ | `IO.puts`, `IO.gets`, `IO.inspect` |
| Expressões aritméticas (4 ops) | ✅ | `+`, `-`, `*`, `/`, `div`, `rem` |
| Expressões lógicas (E, OU, NÃO) | ✅ | `and`, `or`, `not`, `&&`, `||`, `!` |
| Comando condicional (if/else) | ✅ | `if`, `unless`, `case`, `cond` |
| **Comando de repetição** | ✅ | **`while` implementado** |
| Declaração/chamada de função | ✅ | `def`, `defp`, parâmetros posicionais, nomeados, default |
| Parâmetros nomeados | ✅ | `def f(a: 1)`, chamada `f(a: 2)` |

---

### 9. Recursos Extras Implementados

- **Múltiplas aridades** - Dispatch automático por número de argumentos
- **Valores padrão** - `def f(a \\ 1)` → `def f(a = 1)`
- **Alias estáticos** - `alias Foo.Bar` → `Foo::Bar`
- **Keyword args/lists** - `[a: 1]` → `{a: 1}`, `f(a: 1)` → `f(a: 1)`
- **Módulos aninhados** - `defmodule Foo.Bar`
- **Operador pipe** - `x |> f() |> g()` → `g(f(x))`
- **Enum mapeado** - `Enum.map`, `filter`, `reduce`, `sort`, etc.
- **Diagnósticos claros** - Erros com linha/coluna
- **Formatação automática** - `mix format`

---

### 10. Repositório
**GitHub:** https://github.com/GabrielHR0/transpilador_elixir_ruby

---

### 11. Histórico de Commits Principais

```
16a32ae feat: implement default args, map update, module attrs, fix Enum.sort comparator
34a147b feat: gera ruby a partir da ast e adiciona mix transpilar
09ace39 docs: adiciona apresentacao e roteiro do transpilador
2410049 feat: adiciona parser e codegen basico
c3b941f feat: adiciona lexer
cf99c72 initial commit
```

---

*Documento gerado para a disciplina de Compiladores/Transpiladores - 2026*