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

  test "ignora atributos de modulo" do
    assert ruby("defmodule X do\n  @moduledoc \"x\"\n  def f, do: 1\nend") ==
             "module X\n  def self.f()\n    1\n  end\nend\n"
  end

  test "gera map update" do
    assert ruby("%{m | a: 1, b: 2}") ==
             "m.merge({a: 1, b: 2})\n"
  end

  test "gera while loop" do
    assert ruby("i = 0\nwhile i < 3 do\n  i = i + 1\nend") ==
             "i = 0\nwhile i < 3\n  i = i + 1\nend\n"
  end

  test "gera modulo com nome pontuado" do
    assert ruby("defmodule Foo.Bar do\n  def x, do: 1\nend") ==
             "module Foo\n  module Bar\n    def self.x()\n      1\n    end\n  end\nend\n"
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

  test "despacha funcoes com a mesma nome e aridades diferentes" do
    assert ruby("defmodule X do\n  def f(a), do: a\n  def f(a, b), do: a + b\nend") ==
             "module X\n  def self.__transp_f_1(a)\n    a\n  end\n  def self.__transp_f_2(a, b)\n    a + b\n  end\n  def self.f(*args)\n    case args.length\n    when 1\n      __transp_f_1(args[0])\n    when 2\n      __transp_f_2(args[0], args[1])\n    else\n      raise ArgumentError, \"nenhuma aridade de f corresponde\"\n    end\n  end\n  private_class_method :__transp_f_1, :__transp_f_2\nend\n"
  end

  test "resolve aliases para o nome completo do modulo" do
    assert ruby("alias Foo.Bar\nBar.f()") == "Foo::Bar.f()\n"
    assert ruby("alias Foo.Bar, as: Baz\nBaz.f()") == "Foo::Bar.f()\n"
  end

  test "resolve alias dentro de modulo" do
    assert ruby("defmodule X do\n  alias Foo.Bar\n  def f do\n    Bar.f()\n  end\nend") ==
             "module X\n  def self.f()\n    Foo::Bar.f()\n  end\nend\n"
  end

  test "gera Enum.sort com comparador" do
    assert ruby("Enum.sort([2, 1], fn a, b -> a < b end)") ==
             "[2, 1].sort { |a, b|\n  __cmp = begin\n    a < b\n  end\n  __cmp ? -1 : 1\n}\n"
  end

  test "gera argumento com valor padrao" do
    assert ruby("defmodule X do\n  def f(a \\\\ 1), do: a\nend") ==
             "module X\n  def self.f(a = 1)\n    a\n  end\nend\n"
  end

  test "gera argumentos nomeados" do
    assert ruby("foo(a: 1)") == "foo(a: 1)\n"
    assert ruby("foo(1, a: 2)") == "foo(1, a: 2)\n"
    assert Codegen.transpilar("foo(a: 1)") == {:ok, "foo(a: 1)\n"}
  end

  test "gera keyword list como hash" do
    assert ruby("[a: 1, b: 2]") == "{a: 1, b: 2}\n"
    assert_raise Codegen.Error, ~r/misturando/, fn -> ruby("[1, a: 2]") end
  end

  test "aceita ponto e virgula como separador" do
    assert ruby("a = 1; b = 2") == "a = 1\nb = 2\n"
  end

  test "gera unless" do
    assert ruby("unless false do\n  1\nelse\n  2\nend") ==
             "if !(false)\n  1\nelse\n  2\nend\n"
  end

  test "gera if e unless inline" do
    assert ruby("if true, do: 1, else: 2") ==
             "if true\n  1\nelse\n  2\nend\n"

    assert ruby("unless false, do: 1") == "if !(false)\n  1\nend\n"
  end

  test "renomeia metodos com nomes reservados do Ruby" do
    assert ruby("defmodule X do\n  def class do\n    1\n  end\nend") ==
             "module X\n  def self.class_()\n    1\n  end\nend\n"
  end

  test "token nao suportado gera erro com posicao" do
    assert_raise RuntimeError, ~r/token inesperado.*linha 1, coluna/, fn ->
      Ast.programa("for x <- [1], do: x")
    end
  end

  test "rejeita import e use com mensagem clara" do
    assert_raise RuntimeError, ~r/import/, fn -> Ast.programa("import Enum") end
    assert_raise RuntimeError, ~r/use/, fn -> Ast.programa("use GenServer") end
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
