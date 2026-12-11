defmodule Transpilador.CodegenTest do
  use ExUnit.Case, async: true

  alias Transpilador.{Ast, Codegen}

  defp ruby(source), do: source |> Ast.programa() |> Codegen.gerar()

  test "gera literais" do
    assert ruby("42") == "42\n"
    assert ruby("3.14") == "3.14\n"
    assert ruby(":ok") == ":ok\n"
    assert ruby("true") == "true\n"
    assert ruby("nil") == "nil\n"
  end

  test "preserva a precedencia dos operadores" do
    assert ruby("1 + 2 * 3") == "1 + 2 * 3\n"
    assert ruby("(1 + 2) * 3") == "(1 + 2) * 3\n"
    assert ruby("a and b or c") == "a && b || c\n"
    assert ruby("not a") == "!(a)\n"
  end

  test "gera atribuicao, listas, tuplas e mapas" do
    assert ruby("x = 1") == "x = 1\n"
    assert ruby("[1, 2]") == "[1, 2]\n"
    assert ruby("{1, 2}") == "[1, 2]\n"
    assert ruby("%{a: 1}") == "{a: 1}\n"
  end

  test "gera chamadas e chamadas de modulo" do
    assert ruby("IO.puts(\"oi\")") == "puts(\"oi\")\n"
    assert ruby("String.upcase(nome)") == "(nome).upcase()\n"

    assert ruby("Enum.map([1, 2], fn x -> x * 2 end)") ==
             "[1, 2].map { |x|\n  x * 2\n}\n"
  end

  test "gera reduce com bloco" do
    assert ruby("Enum.reduce([1, 2], 0, fn a, x -> a + x end)") ==
             "[1, 2].reduce(0) { |a, x|\n  a + x\n}\n"
  end

  test "transforma pipe em chamada" do
    assert ruby("1 |> dobro()") == "dobro(1)\n"
    assert ruby("1 |> dobro() |> mostra()") == "mostra(dobro(1))\n"
  end

  test "gera strings com interpolacao" do
    assert ruby(~S("oi #{nome}")) == ~S("oi #{nome}") <> "\n"
  end

  test "gera if e cond" do
    assert ruby("if true do\n  1\nelse\n  2\nend") ==
             "if true\n  1\nelse\n  2\nend\n"

    assert ruby("cond do\n  x > 0 -> :positivo\n  true -> :outro\nend") ==
             "if x > 0\n  :positivo\nelsif true\n  :outro\nelse\n  raise ArgumentError, \"nenhuma condicao verdadeira em cond\"\nend\n"
  end

  test "gera case" do
    assert ruby("case x do\n  1 -> :um\n  _ -> :outro\nend") ==
             "case x\n  in 1\n    :um\n  in _\n    :outro\n  else\n    raise ArgumentError, \"nenhuma clausula de case corresponde\"\nend\n"
  end

  test "gera modulo e funcao" do
    assert ruby("defmodule Calc do\n  def dobro(x), do: x * 2\nend") ==
             "module Calc\n  def self.dobro(x)\n    x * 2\n  end\nend\n"

    assert ruby("defmodule Calc do\n  defp dobro(x), do: x * 2\nend") ==
             "module Calc\n  def self.dobro(x)\n    x * 2\n  end\n  private_class_method :dobro\nend\n"
  end

  test "agrupa multiplas clausulas da mesma funcao" do
    assert ruby("defmodule Calc do\n  def tipo(1), do: :um\n  def tipo(_), do: :outro\nend") ==
             "module Calc\n  def self.tipo(_arg0)\n    case [_arg0]\n      in [1]\n        :um\n      in [_]\n        :outro\n      else\n        raise ArgumentError, \"nenhuma clausula de tipo/1 corresponde\"\n    end\n  end\nend\n"
  end

  test "transpilar valida e devolve o Ruby" do
    assert Codegen.transpilar("1 + 2") == {:ok, "1 + 2\n"}
  end

  test "transpilar devolve erro semantico" do
    assert {:error, _mensagem} = Codegen.transpilar("x + 1")
  end

  test "sigil desconhecido gera erro de codegen" do
    assert_raise Codegen.Error, fn ->
      Codegen.gerar(Ast.programa("~z(abc)"))
    end
  end
end
