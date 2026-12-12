# Transpilador Elixir → Ruby

Transpilador de um subconjunto de **Elixir** para **Ruby**, implementado em Elixir usando abordagem *recursive descent*.

## Características

- **Linguagem origem**: Elixir (subconjunto funcional)
- **Linguagem destino**: Ruby 3.0+
- **Arquitetura**: Lexer → Parser (precedence climbing) → AST → Análise semântica → Codegen

### Suportado

| Categoria | Recursos |
|-----------|----------|
| **Variáveis** | Atribuição, pattern matching (`{a, b} = {1, 2}`) |
| **Funções** | `def`/`defp`, múltiplas cláusulas, parâmetros posicionais, nomeados, valores padrão (`a \\ 1`) |
| **Controle de fluxo** | `if`/`unless`/`else`, `case`, `cond`, `while` |
| **Operadores** | Aritméticos, comparação, lógicos (`and`/`or`/`not`), pipe (`|>`) |
| **Estruturas** | Listas, tuplas, maps, keyword lists, map update (`%{m | a: 1}`) |
| **Módulos** | `defmodule`, `defmodule Foo.Bar`, `alias` |
| **Stdlib mapeada** | `Enum`, `List`, `Map`, `String`, `IO`, `Kernel` |
| **Extras** | Alias estático (`Foo::Bar`), sanitização de palavras reservadas Ruby, diagnósticos com linha/coluna |

## Instalação

```bash
# Pré-requisitos: Elixir 1.14+, Erlang/OTP 25+, Ruby 3.0+
git clone https://github.com/GabrielHR0/transpilador_elixir_ruby.git
cd transpilador_elixir_ruby
mix deps.get
mix compile
```

## Uso

```bash
# Transpilar arquivo .ex → .rb
mix transpilar exemplo.ex

# Executar código gerado
ruby exemplo.rb
```

### Exemplo

**entrada.ex**
```elixir
defmodule Matematica do
  def fatorial(n) when n <= 1, do: 1
  def fatorial(n), do: n * fatorial(n - 1)

  def soma(lista), do: Enum.reduce(lista, 0, &(&1 + &2))
end

i = 0
while i < 3 do
  IO.puts("i = #{i}")
  i = i + 1
end

IO.puts(Matematica.fatorial(5))
IO.puts(Matematica.soma([1, 2, 3]))
```

**Saída (entrada.rb)**
```ruby
module Matematica
  def self.fatorial(n)
    if n <= 1
      1
    else
      n * fatorial(n - 1)
    end
  end

  def self.soma(lista)
    lista.reduce(0) { |acc, x| acc + x }
  end
end

i = 0
while i < 3
  puts("i = #{i}")
  i = i + 1
end

puts(Matematica.fatorial(5))
puts(Matematica.soma([1, 2, 3]))
```

## Testes

```bash
mix test            # 73 testes
mix format          # Formatação automática
mix compile --warnings-as-errors
```

## Estrutura

```
lib/transpilador/
  lexer.ex      # Análise léxica (tokens, números em bases, strings, sigils)
  ast.ex        # Parser recursive descent + precedence climbing
  semantico.ex  # Inferência de variáveis, escopos, validação
  codegen.ex    # Geração Ruby (resolução aliases, mapeamento stdlib)
  token.ex      # Struct de token
test/
  lexer_test.exs
  codegen_test.exs
```

## Documentação

Ver [DOCUMENTACAO.md](DOCUMENTACAO.md) para:
- Gramática completa (EBNF)
- Lista detalhada de tokens
- Arquitetura interna
- Tabela de cobertura dos requisitos