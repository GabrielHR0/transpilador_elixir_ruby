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
    assert [%Token{type: :string, lexeme: "\"oi\"", literal: "oi"}, %Token{type: :eof}] =
             Lexer.tokenize("\"oi\"")
  end

  test "string com escape" do
    assert [%Token{type: :string, literal: "a\nb"}, %Token{type: :eof}] =
             Lexer.tokenize("\"a\\nb\"")
  end
end
