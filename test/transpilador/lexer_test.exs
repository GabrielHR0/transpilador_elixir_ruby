defmodule Transpilador.LexerTest do
  use ExUnit.Case, async: true

  alias Transpilador.{Lexer, Token}

  test "fonte vazia produz apenas :eof" do
    assert [%Token{type: :eof, line: 1, column: 1}] = Lexer.tokenize("")
  end

  test "espaços são ignorados e avançam a coluna" do
    assert [%Token{type: :eof, line: 1, column: 4}] = Lexer.tokenize("   ")
  end

  test "reconhece um número inteiro" do
    assert [
             %Token{type: :integer, lexeme: "42", literal: 42, line: 1, column: 1},
             %Token{type: :eof, column: 3}
           ] = Lexer.tokenize("42")
  end

  test "dois números separados por espaço" do
    assert [
             %Token{type: :integer, lexeme: "12", column: 1},
             %Token{type: :integer, lexeme: "34", column: 4},
             %Token{type: :eof}
           ] = Lexer.tokenize("12 34")
  end

  test "qubera de linha incrementa a linha e zera a coluna" do
    assert [
             %Token{type: :integer, lexeme: "1", line: 1, column: 1},
             %Token{type: :integer, lexeme: "2", line: 2, column: 1},
             %Token{type: :eof, line: 2, column: 2}
           ] = Lexer.tokenize("1\n2")
  end

  test "crkf conta como uma quebra de linha so" do
    assert [
             %Token{type: :integer, lexeme: "1", line: 1, column: 1},
             %Token{type: :integer, lexeme: "2", line: 2, column: 1},
             %Token{type: :eof, line: 2, column: 2}
           ] = Lexer.tokenize("1\r\n2")
  end

  test "comentario e ignorado ate o fim da linha" do
    assert [
             %Token{type: :integer, lexeme: "42", line: 2, column: 1},
             %Token{type: :eof, line: 2, column: 3}
           ] = Lexer.tokenize("# oi\n42")
  end

  test "delimitadores e ponto e virgula viram tokens" do
    assert [
             %Token{type: :left_bracket},
             %Token{type: :right_bracket},
             %Token{type: :left_brace},
             %Token{type: :right_brace},
             %Token{type: :semicolon},
             %Token{type: :eof}
           ] = Lexer.tokenize("[]{};")
  end

  test "reconhece um identificador" do
    assert [
             %Token{type: :identifier, lexeme: "idade", literal: nil, line: 1, column: 1},
             %Token{type: :eof, column: 6}
           ] = Lexer.tokenize("idade")
  end

  test "identificador com underscore e numeros" do
    assert [
             %Token{type: :identifier, lexeme: "foo_bar2"},
             %Token{type: :eof}
           ] = Lexer.tokenize("foo_bar2")
  end

  test "underscore sozinho e identificador" do
    assert [%Token{type: :identifier, lexeme: "_"}, %Token{type: :eof}] =
             Lexer.tokenize("_")
  end

  test "apenas as palavras reservadas sao reclassificadas" do
    assert [
             %Token{type: :identifier, lexeme: "def"},
             %Token{type: :identifier, lexeme: "soma"},
             %Token{type: :do, lexeme: "do"},
             %Token{type: :end, lexeme: "end"},
             %Token{type: :eof}
           ] = Lexer.tokenize("def soma do end")
  end

  test "true, false e nil viram tipos proprios" do
    assert [
             %Token{type: true},
             %Token{type: false},
             %Token{type: nil},
             %Token{type: :eof}
           ] = Lexer.tokenize("true false nil")
  end

  test "reconhece atomos" do
    assert [
             %Token{type: :atom, lexeme: ":foo", literal: "foo"},
             %Token{type: :atom, lexeme: ":bar_baz", literal: "bar_baz"},
             %Token{type: :eof}
           ] = Lexer.tokenize(":foo :bar_baz")
  end

  test "atomo com ? ou ! no final" do
    assert [
             %Token{type: :atom, lexeme: ":ok?", literal: "ok?"},
             %Token{type: :atom, lexeme: ":save!", literal: "save!"},
             %Token{type: :eof}
           ] = Lexer.tokenize(":ok? :save!")
  end

  test "dois pontos continua sendo type_op" do
    assert [%Token{type: :type_op, lexeme: "::"}, %Token{type: :eof}] =
             Lexer.tokenize("::")
  end

  test "reconhece floats" do
    assert [%Token{type: :float, lexeme: "1.5", literal: 1.5}, %Token{type: :eof}] =
             Lexer.tokenize("1.5")
  end

  test "float com expoente" do
    assert [%Token{type: :float, lexeme: "1.5e10", literal: 1.5e10}, %Token{type: :eof}] =
             Lexer.tokenize("1.5e10")
  end

  test "float sem ponto e com expoente" do
    assert [%Token{type: :float, lexeme: "1e10", literal: 1.0e10}, %Token{type: :eof}] =
             Lexer.tokenize("1e10")
  end

  test "inteiros com bases e underscores" do
    assert [%Token{type: :integer, lexeme: "0xFF", literal: 255}, %Token{type: :eof}] =
             Lexer.tokenize("0xFF")

    assert [%Token{type: :integer, lexeme: "0b1010", literal: 10}, %Token{type: :eof}] =
             Lexer.tokenize("0b1010")

    assert [%Token{type: :integer, lexeme: "0o17", literal: 15}, %Token{type: :eof}] =
             Lexer.tokenize("0o17")

    assert [%Token{type: :integer, lexeme: "1_000_000", literal: 1_000_000}, %Token{type: :eof}] =
             Lexer.tokenize("1_000_000")
  end

  test "float com underscores" do
    assert [%Token{type: :float, lexeme: "1_000.5", literal: 1000.5}, %Token{type: :eof}] =
             Lexer.tokenize("1_000.5")
  end

  test "numero invalido gera erro" do
    assert_raise RuntimeError, ~r/underscore/, fn -> Lexer.tokenize("1_") end
    assert_raise RuntimeError, ~r/incompleto/, fn -> Lexer.tokenize("0x") end
    assert_raise RuntimeError, ~r/sufixo/, fn -> Lexer.tokenize("12abc") end
  end

  test "heredoc ainda nao suportado gera erro claro" do
    assert_raise RuntimeError, ~r/heredoc/, fn -> Lexer.tokenize("\"\"\"\noi\n\"\"\"") end
  end

  test "caractere nao reconhecido gera erro com posicao" do
    assert_raise RuntimeError, ~r/caractere inesperado.*linha 1, coluna 1/, fn ->
      Lexer.tokenize("'abc'")
    end
  end

  test "range nao vira float" do
    assert [
             %Token{type: :integer, lexeme: "1"},
             %Token{type: :range, lexeme: ".."},
             %Token{type: :integer, lexeme: "2"},
             %Token{type: :eof}
           ] = Lexer.tokenize("1..2")
  end

  test "reconhece char literal" do
    assert [%Token{type: :char, lexeme: "?a", literal: 97}, %Token{type: :eof}] =
             Lexer.tokenize("?a")
  end

  test "char literal com escape" do
    assert [%Token{type: :char, lexeme: "?\\n", literal: 10}, %Token{type: :eof}] =
             Lexer.tokenize("?\\n")
  end

  test "reconhece string" do
    assert [
             %Token{type: :string_start, lexeme: "\""},
             %Token{type: :string_part, lexeme: "oi", literal: "oi"},
             %Token{type: :string_end, lexeme: "\""},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"oi\"")
  end

  test "string com escape" do
    assert [
             %Token{type: :string_start},
             %Token{type: :string_part, literal: "a\nb"},
             %Token{type: :string_end},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"a\\nb\"")
  end

  test "string vazia nao tem parte" do
    assert [
             %Token{type: :string_start},
             %Token{type: :string_end},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"\"")
  end

  test "string com interpolacao" do
    assert [
             %Token{type: :string_start, column: 1},
             %Token{type: :string_part, lexeme: "a ", literal: "a ", column: 2},
             %Token{type: :interpolation_start, lexeme: "\#{", column: 4},
             %Token{type: :identifier, lexeme: "b", column: 6},
             %Token{type: :interpolation_end, lexeme: "}", column: 7},
             %Token{type: :string_part, lexeme: " c", literal: " c", column: 8},
             %Token{type: :string_end, column: 10},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"a \#{b} c\"")
  end

  test "interpolacao com chaves aninhadas" do
    assert [
             %Token{type: :string_start},
             %Token{type: :interpolation_start},
             %Token{type: :percent},
             %Token{type: :left_brace},
             %Token{type: :identifier, lexeme: "a"},
             %Token{type: :colon},
             %Token{type: :integer, literal: 1},
             %Token{type: :right_brace},
             %Token{type: :interpolation_end},
             %Token{type: :string_end},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"\#{%{a: 1}}\"")
  end

  test "reconhece sigil com barra e modificador" do
    assert [
             %Token{type: :sigil_start, lexeme: "~r/"},
             %Token{type: :sigil_part, lexeme: "foo", literal: "foo"},
             %Token{type: :sigil_end, lexeme: "/i"},
             %Token{type: :eof}
           ] = Lexer.tokenize("~r/foo/i")
  end

  test "sigil com delimitador pareado e aninhamento" do
    assert [
             %Token{type: :sigil_start, lexeme: "~w["},
             %Token{type: :sigil_part, lexeme: "a (b) c", literal: "a (b) c"},
             %Token{type: :sigil_end, lexeme: "]"},
             %Token{type: :eof}
           ] = Lexer.tokenize("~w[a (b) c]")
  end

  test "sigil com delimitador simetrico" do
    assert [
             %Token{type: :sigil_start, lexeme: "~s|"},
             %Token{type: :sigil_part, lexeme: "a b", literal: "a b"},
             %Token{type: :sigil_end, lexeme: "|"},
             %Token{type: :eof}
           ] = Lexer.tokenize("~s|a b|")
  end

  test "sigil heredoc" do
    assert [
             %Token{type: :sigil_start, lexeme: "~S\"\"\""},
             %Token{type: :sigil_part, lexeme: "\nhello\n"},
             %Token{type: :sigil_end, lexeme: "\"\"\""},
             %Token{type: :eof}
           ] = Lexer.tokenize("~S\"\"\"\nhello\n\"\"\"")
  end

  test "sigil minusculo interpola" do
    assert [
             %Token{type: :sigil_start, lexeme: "~r/"},
             %Token{type: :sigil_part, lexeme: "a"},
             %Token{type: :interpolation_start},
             %Token{type: :identifier, lexeme: "x"},
             %Token{type: :interpolation_end},
             %Token{type: :sigil_part, lexeme: "b"},
             %Token{type: :sigil_end, lexeme: "/i"},
             %Token{type: :eof}
           ] = Lexer.tokenize("~r/a\#{x}b/i")
  end

  test "sigil maiusculo nao interpola" do
    assert [
             %Token{type: :sigil_start, lexeme: "~S/"},
             %Token{type: :sigil_part, lexeme: "a\#{x}b", literal: "a\#{x}b"},
             %Token{type: :sigil_end, lexeme: "/"},
             %Token{type: :eof}
           ] = Lexer.tokenize("~S/a\#{x}b/")
  end

  test "identificador com sufixo ? ou !" do
    assert [
             %Token{type: :identifier, lexeme: "valido?"},
             %Token{type: :identifier, lexeme: "salvar!"},
             %Token{type: :eof}
           ] = Lexer.tokenize("valido? salvar!")
  end

  test "operador != nao vira sufixo de identificador" do
    assert [
             %Token{type: :identifier, lexeme: "a"},
             %Token{type: :not_equal, lexeme: "!="},
             %Token{type: :identifier, lexeme: "b"},
             %Token{type: :eof}
           ] = Lexer.tokenize("a!=b")
  end

  test "identificador com ? dentro de interpolacao" do
    assert [
             %Token{type: :string_start},
             %Token{type: :interpolation_start},
             %Token{type: :identifier, lexeme: "valido?"},
             %Token{type: :interpolation_end},
             %Token{type: :string_end},
             %Token{type: :eof}
           ] = Lexer.tokenize("\"\#{valido?}\"")
  end

  test "~> continua sendo tilde_arrow" do
    assert [%Token{type: :tilde_arrow, lexeme: "~>"}, %Token{type: :eof}] =
             Lexer.tokenize("~>")
  end
end
