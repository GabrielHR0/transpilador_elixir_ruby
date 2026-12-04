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
end
