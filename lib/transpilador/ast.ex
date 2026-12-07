defmodule Transpilador.Ast do
  @moduledoc "Gera a arvore ast com os tokens identificados"

  alias Transpilador.{Lexer, Token}

  # ============================================================
  # Parser de expressoes (precedence climbing)
  # ============================================================

  # Tabela de precedencia: cada operador aponta para {nivel, associatividade}.
  # Nivel maior = operador "mais grudado". :direita = agrupa pela direita.
  @precedencia %{
    equal: {20, :direita},
    or: {30, :esquerda},
    or_or: {30, :esquerda},
    bitwise_or: {30, :esquerda},
    and: {40, :esquerda},
    and_and: {40, :esquerda},
    bitwise_and: {40, :esquerda},
    equal_equal: {50, :esquerda},
    equal_equal_equal: {50, :esquerda},
    not_equal: {50, :esquerda},
    not_equal_equal: {50, :esquerda},
    match_op: {50, :esquerda},
    less: {60, :esquerda},
    less_equal: {60, :esquerda},
    greater: {60, :esquerda},
    greater_equal: {60, :esquerda},
    bitwise_shift_left: {65, :esquerda},
    bitwise_shift_right: {65, :esquerda},
    shift_left: {65, :esquerda},
    shift_right: {65, :esquerda},
    arrow_tilde: {65, :esquerda},
    tilde_arrow: {65, :esquerda},
    pipe: {70, :esquerda},
    in: {75, :esquerda},
    range: {80, :esquerda},
    list_concat: {90, :direita},
    list_subtract: {90, :direita},
    binary_concat: {90, :direita},
    plus: {100, :esquerda},
    minus: {100, :esquerda},
    star: {110, :esquerda},
    slash: {110, :esquerda},
    power: {120, :direita}
  }

  # ---- ponto de entrada: texto -> tokens -> arvore ----

  def parser(source) when is_binary(source) do
    source |> Lexer.tokenize() |> expressao(0)
  end

  # ---- nucleo do climbing ----

  def expressao(tokens, min) do
    {esquerda, resto} = primario(tokens)
    continue(esquerda, resto, min)
  end

  defp continue(esquerda, [%Token{type: op} | depois] = resto, min)
       when is_map_key(@precedencia, op) do
    {prec, associatividade} = Map.fetch!(@precedencia, op)

    if prec >= min do
      proximo_min = if associatividade == :direita, do: prec, else: prec + 1
      {direita, resto2} = expressao(depois, proximo_min)
      # loop: segue juntando
      continue({:binary, op, esquerda, direita}, resto2, min)
    else
      {esquerda, resto}
    end
  end

  defp continue(esquerda, resto, _min), do: {esquerda, resto}

  # ============================================================
  # primario: as "folhas" da expressao
  # ============================================================

  # ---- literais simples ----

  defp primario([%Token{type: :integer, literal: n} | resto]), do: {{:literal, n}, resto}
  defp primario([%Token{type: :float, literal: n} | resto]), do: {{:literal, n}, resto}

  defp primario([%Token{type: :atom, literal: nome} | resto]),
    do: {{:literal, String.to_atom(nome)}, resto}

  defp primario([%Token{type: :char, literal: codigo} | resto]),
    do: {{:literal, codigo}, resto}

  defp primario([%Token{type: true} | resto]), do: {{:literal, true}, resto}
  defp primario([%Token{type: false} | resto]), do: {{:literal, false}, resto}
  defp primario([%Token{type: nil} | resto]), do: {{:literal, nil}, resto}

  # ---- strings com interpolacao (tokens segmentados pelo lexer) ----

  # "\"...\"" chega como: string_start, (string_part | interpolation ...), string_end
  defp primario([%Token{type: :string_start} | resto]) do
    {partes_rev, [%Token{type: :string_end} | resto2]} = partes_string(resto, [])
    {{:string, Enum.reverse(partes_rev)}, resto2}
  end

  # ---- chamadas de funcao: nome(arg, arg, ...) ----

  # Deve vir ANTES da regra de identificador sozinho.
  defp primario([
         %Token{type: :identifier, lexeme: nome},
         %Token{type: :left_paren} | resto
       ]) do
    {args, resto2} = argumentos(resto, [])
    {{:call, {:var, nome}, args}, resto2}
  end

  # ---- variavel ----

  defp primario([%Token{type: :identifier, lexeme: nome} | resto]), do: {{:var, nome}, resto}

  # ---- unarios: -x, +x, not x, !x ----

  defp primario([%Token{type: op} | resto]) when op in [:minus, :plus, :not, :bang] do
    {expr, resto2} = primario(resto)
    {{:unary, op, expr}, resto2}
  end

  # ---- agrupamento: ( expressao ) ----

  defp primario([%Token{type: :left_paren} | resto]) do
    {expr, resto2} = expressao(resto, 0)
    [%Token{type: :right_paren} | resto3] = resto2
    {{:grouping, expr}, resto3}
  end

  # ============================================================
  # Helpers usados pelo primario
  # ============================================================

  # Le os pedacos ate achar string_end, devolvendo-os invertidos + o resto.
  defp partes_string([%Token{type: :string_end} | _] = resto, acc), do: {acc, resto}

  defp partes_string([%Token{type: :string_part, literal: texto} | resto], acc) do
    partes_string(resto, [{:text, texto} | acc])
  end

  defp partes_string([%Token{type: :interpolation_start} | resto], acc) do
    {expr, resto2} = expressao(resto, 0)
    [%Token{type: :interpolation_end} | resto3] = resto2
    partes_string(resto3, [{:interp, expr} | acc])
  end

  # Le argumentos separados por virgula ate o right_paren.
  defp argumentos([%Token{type: :right_paren} | resto], acc) do
    {Enum.reverse(acc), resto}
  end

  defp argumentos(tokens, acc) do
    {arg, resto} = expressao(tokens, 0)

    case resto do
      [%Token{type: :comma} | resto2] -> argumentos(resto2, [arg | acc])
      [%Token{type: :right_paren} | _] -> argumentos(resto, [arg | acc])
      _ -> raise "esperava ',' ou ')' nos argumentos da chamada"
    end
  end
end
