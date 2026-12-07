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
  # Statements: programa, defmodule, def/defp, if, case, cond, fn
  # ============================================================

  # Entrada de um programa inteiro: texto -> lista de statements.
  def programa(source) when is_binary(source) do
    {corpo, _resto, _parada} = bloco(Lexer.tokenize(source), [], [:eof])
    {:program, corpo}
  end

  # Le statements ate um token de parada (:eof, :end, :else), sem consumi-lo.
  defp bloco([%Token{type: tipo} | _] = tokens, acc, paradas) do
    if tipo in paradas do
      {Enum.reverse(acc), tokens, tipo}
    else
      {stmt, resto} = comando(tokens)
      bloco(resto, [stmt | acc], paradas)
    end
  end

  # Um comando e uma definicao ou uma expressao.
  defp comando([%Token{type: :identifier, lexeme: "defmodule"} | resto]),
    do: definicao_modulo(resto)

  defp comando([%Token{type: :identifier, lexeme: "def"} | resto]),
    do: definicao_funcao(:def, resto)

  defp comando([%Token{type: :identifier, lexeme: "defp"} | resto]),
    do: definicao_funcao(:defp, resto)

  defp comando([%Token{type: :identifier, lexeme: "if"} | resto]),
    do: expressao_if(resto)

  defp comando([%Token{type: :identifier, lexeme: "case"} | resto]),
    do: expressao_case(resto)

  defp comando([%Token{type: :identifier, lexeme: "cond"} | resto]),
    do: expressao_cond(resto)

  defp comando(tokens), do: expressao(tokens, 0)

  # defmodule Nome do ... end
  defp definicao_modulo([
         %Token{type: :identifier, lexeme: nome},
         %Token{type: :do} | resto
       ]) do
    {corpo, [%Token{type: :end} | resto2], :end} = bloco(resto, [], [:end])
    {{:defmodule, nome, corpo}, resto2}
  end

  # def/defp nome(args) ...
  defp definicao_funcao(tipo, [
         %Token{type: :identifier, lexeme: nome},
         %Token{type: :left_paren} | resto
       ]) do
    {params, resto2} = parametros(resto, [])
    {guarda, resto3} = guarda_def(resto2)
    corpo_funcao(tipo, nome, params, guarda, resto3)
  end

  # def/defp nome do ... end (sem parenteses)
  defp definicao_funcao(tipo, [
         %Token{type: :identifier, lexeme: nome},
         %Token{type: :do} | resto
       ]) do
    {corpo, [%Token{type: :end} | resto2], :end} = bloco(resto, [], [:end])
    {{tipo, nome, [], nil, {:block, corpo}}, resto2}
  end

  # Guarda opcional depois dos parametros: when condicao
  defp guarda_def([%Token{type: :when} | resto]) do
    {guarda, resto2} = expressao(resto, 0)
    {guarda, resto2}
  end

  defp guarda_def(resto), do: {nil, resto}

  # Depois dos parametros: "do ... end" ou ", do: expr"
  defp corpo_funcao(tipo, nome, params, guarda, [%Token{type: :do} | resto]) do
    {corpo, [%Token{type: :end} | resto2], :end} = bloco(resto, [], [:end])
    {{tipo, nome, params, guarda, {:block, corpo}}, resto2}
  end

  defp corpo_funcao(tipo, nome, params, guarda, [
         %Token{type: :comma},
         %Token{type: :do},
         %Token{type: :colon} | resto
       ]) do
    {expr, resto2} = expressao(resto, 0)
    {{tipo, nome, params, guarda, {:block, [expr]}}, resto2}
  end

  # Lista de parametros (padroes): padrao, padrao, ...
  defp parametros([%Token{type: :right_paren} | resto], acc), do: {Enum.reverse(acc), resto}

  defp parametros(tokens, acc) do
    {padrao, resto} = expressao(tokens, 0)

    case resto do
      [%Token{type: :comma} | resto2] -> parametros(resto2, [padrao | acc])
      [%Token{type: :right_paren} | _] -> parametros(resto, [padrao | acc])
      _ -> raise "esperava ',' ou ')' nos parametros da funcao"
    end
  end

  # if cond do ... end   /   if cond do ... else ... end
  defp expressao_if(resto) do
    {condicao, resto2} = expressao(resto, 0)
    [%Token{type: :do} | resto3] = resto2

    case bloco(resto3, [], [:else, :end]) do
      {corpo, [%Token{type: :end} | resto4], :end} ->
        {{:if, condicao, corpo, nil}, resto4}

      {corpo, [%Token{type: :else} | resto4], :else} ->
        {senao, [%Token{type: :end} | resto5], :end} = bloco(resto4, [], [:end])
        {{:if, condicao, corpo, senao}, resto5}
    end
  end

  # case expr do padrao -> corpo ... end
  defp expressao_case(resto) do
    {expr, resto2} = expressao(resto, 0)
    [%Token{type: :do} | resto3] = resto2
    {clausulas, [%Token{type: :end} | resto4], :end} = clausulas(resto3, [])
    {{:case, expr, clausulas}, resto4}
  end

  # cond do condicao -> corpo ... end
  defp expressao_cond([%Token{type: :do} | resto]) do
    {clausulas, [%Token{type: :end} | resto2], :end} = clausulas(resto, [])
    {{:cond, clausulas}, resto2}
  end

  # fn args -> corpo ... end
  defp expressao_fn(resto) do
    {clausulas, [%Token{type: :end} | resto2], :end} = clausulas_fn(resto, [])
    {{:fn, clausulas}, resto2}
  end

  # Clausulas "padrao [when guarda] -> corpo" ate o :end (sem consumi-lo).
  defp clausulas([%Token{type: :end} | _] = tokens, acc), do: {Enum.reverse(acc), tokens, :end}

  defp clausulas(tokens, acc) do
    {padrao, resto} = expressao(tokens, 0)
    {guarda, resto2} = guarda_clausula(resto)
    [%Token{type: :stab} | resto3] = resto2
    {corpo, resto4} = corpo_clausula(resto3)
    clausulas(resto4, [{:clause, padrao, guarda, corpo} | acc])
  end

  # Clausulas de fn: "args -> corpo" sem parenteses; args podem ser vazios.
  defp clausulas_fn([%Token{type: :end} | _] = tokens, acc), do: {Enum.reverse(acc), tokens, :end}

  defp clausulas_fn([%Token{type: :stab} | resto], acc) do
    {corpo, resto2} = corpo_clausula(resto)
    clausulas_fn(resto2, [{:fn_clause, [], nil, corpo} | acc])
  end

  defp clausulas_fn(tokens, acc) do
    {params, resto} = params_fn(tokens, [])
    {guarda, resto2} = guarda_clausula(resto)
    [%Token{type: :stab} | resto3] = resto2
    {corpo, resto4} = corpo_clausula(resto3)
    clausulas_fn(resto4, [{:fn_clause, params, guarda, corpo} | acc])
  end

  # Guarda opcional de clausula: when condicao
  defp guarda_clausula([%Token{type: :when} | resto]) do
    {guarda, resto2} = expressao(resto, 0)
    {guarda, resto2}
  end

  defp guarda_clausula(resto), do: {nil, resto}

  # Parametros de fn: padroes separados por virgula (sem parenteses).
  defp params_fn(tokens, acc) do
    {padrao, resto} = expressao(tokens, 0)

    case resto do
      [%Token{type: :comma} | resto2] ->
        params_fn(resto2, [padrao | acc])

      [%Token{type: tipo} | _] when tipo in [:stab, :when] ->
        {Enum.reverse([padrao | acc]), resto}

      _ ->
        raise "esperava ',' ou '->' nos parametros do fn"
    end
  end

  # Corpo de clausula: varios statements ate :end ou o inicio da proxima clausula.
  defp corpo_clausula(tokens), do: corpo_clausula(tokens, [])

  defp corpo_clausula([%Token{type: tipo} | _] = tokens, acc) when tipo in [:end, :eof] do
    {Enum.reverse(acc), tokens}
  end

  defp corpo_clausula(tokens, acc) do
    if acc != [] and inicia_clausula?(tokens) do
      {Enum.reverse(acc), tokens}
    else
      {stmt, resto} = comando(tokens)
      corpo_clausula(resto, [stmt | acc])
    end
  end

  # Detecta se os tokens comecam uma nova clausula "padrao ->" na mesma linha.
  defp inicia_clausula?([%Token{line: linha} | _] = tokens) do
    seta_na_linha?(tokens, linha, 0)
  end

  defp seta_na_linha?([], _linha, _prof), do: false

  defp seta_na_linha?([%Token{type: tipo} | _], _linha, _prof) when tipo in [:end, :eof],
    do: false

  defp seta_na_linha?([%Token{type: tipo, line: linha_tok} | resto], linha, prof) do
    cond do
      linha_tok != linha ->
        false

      tipo == :stab and prof == 0 ->
        true

      tipo in [:do, :fn] ->
        false

      tipo in [:left_paren, :left_bracket, :left_brace] ->
        seta_na_linha?(resto, linha, prof + 1)

      tipo in [:right_paren, :right_bracket, :right_brace] ->
        seta_na_linha?(resto, linha, prof - 1)

      true ->
        seta_na_linha?(resto, linha, prof)
    end
  end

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

  # ---- string e sigil (tokens segmentados pelo lexer) ----

  # "\"...\"" chega como: string_start, (string_part | interpolation ...), string_end
  defp primario([%Token{type: :string_start} | resto]) do
    {partes_rev, [%Token{type: :string_end} | resto2]} = partes(resto, :string_end, [])
    {{:string, Enum.reverse(partes_rev)}, resto2}
  end

  # "~s(...)" chega como: sigil_start, (sigil_part | interpolation ...), sigil_end
  defp primario([%Token{type: :sigil_start, lexeme: inicio} | resto]) do
    {partes_rev, [%Token{type: :sigil_end, lexeme: fim} | resto2]} =
      partes(resto, :sigil_end, [])

    nome = inicio |> String.at(1) |> String.to_atom()
    mods = modificadores_sigil(inicio, fim)
    {{:sigil, nome, Enum.reverse(partes_rev), mods}, resto2}
  end

  # ---- colecoes: listas [..], tuplas {..} e mapas %{..} ----

  defp primario([%Token{type: :left_bracket} | resto]) do
    {itens, resto2} = elementos(resto, [], :right_bracket)
    {{:list, itens}, resto2}
  end

  defp primario([%Token{type: :left_brace} | resto]) do
    {itens, resto2} = elementos(resto, [], :right_brace)
    {{:tuple, itens}, resto2}
  end

  defp primario([%Token{type: :percent}, %Token{type: :left_brace} | resto]) do
    {pares, resto2} = pares_mapa(resto, [])
    {{:map, pares}, resto2}
  end

  # ---- palavras-chave que viram expressao: if, case, cond, fn ----

  defp primario([%Token{type: :identifier, lexeme: "if"} | resto]), do: expressao_if(resto)

  defp primario([%Token{type: :identifier, lexeme: "case"} | resto]),
    do: expressao_case(resto)

  defp primario([%Token{type: :identifier, lexeme: "cond"} | resto]),
    do: expressao_cond(resto)

  defp primario([%Token{type: :fn} | resto]), do: expressao_fn(resto)

  # ---- chamadas com parenteses: nome(arg, arg, ...) ----

  # Deve vir ANTES da regra de identificador sozinho.
  defp primario([
         %Token{type: :identifier, lexeme: nome},
         %Token{type: :left_paren} | resto
       ]) do
    {args, resto2} = argumentos(resto, [])
    posfixo({:call, {:var, nome}, args}, resto2)
  end

  # ---- identificador: variavel/chamada sem parenteses + pos-fixos (ponto) ----

  # Se o proximo token inicia uma expressao, e chamada: "foo 1, 2" -> foo(1, 2)
  defp primario([%Token{type: :identifier, lexeme: nome, line: linha} | resto]) do
    {expr, resto2} =
      if inicia_argumento_sem_parens?(resto, linha) do
        {args, r} = argumentos_sem_parens(resto, [])
        {{:call, {:var, nome}, args}, r}
      else
        {{:var, nome}, resto}
      end

    posfixo(expr, resto2)
  end

  # ---- unarios: -x, +x, not x, !x ----

  defp primario([%Token{type: op} | resto]) when op in [:minus, :plus, :not, :bang] do
    {expr, resto2} = primario(resto)
    {{:unary, op, expr}, resto2}
  end

  # ---- agrupamento: ( expressao ) ----

  defp primario([%Token{type: :left_paren} | resto]) do
    {expr, resto2} = expressao(resto, 0)
    [%Token{type: :right_paren} | resto3] = resto2
    posfixo({:grouping, expr}, resto3)
  end

  # ============================================================
  # Helpers usados pelo primario
  # ============================================================

  # Le pedacos ate o token de fechamento (string_end ou sigil_end).
  defp partes([%Token{type: tipo_fim} | _] = resto, tipo_fim, acc), do: {acc, resto}

  defp partes([%Token{type: :string_part, literal: texto} | resto], tipo_fim, acc) do
    partes(resto, tipo_fim, [{:text, texto} | acc])
  end

  defp partes([%Token{type: :sigil_part, literal: texto} | resto], tipo_fim, acc) do
    partes(resto, tipo_fim, [{:text, texto} | acc])
  end

  defp partes([%Token{type: :interpolation_start} | resto], tipo_fim, acc) do
    {expr, resto2} = expressao(resto, 0)
    [%Token{type: :interpolation_end} | resto3] = resto2
    partes(resto3, tipo_fim, [{:interp, expr} | acc])
  end

  # Le argumentos entre parenteses, separados por virgula, ate o right_paren.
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

  # Le argumentos de chamada sem parenteses: "foo 1, 2" -> [1, 2].
  # Cada argumento consome a expressao inteira ate achar uma virgula.
  defp argumentos_sem_parens(tokens, acc) do
    {arg, resto} = expressao(tokens, 0)

    case resto do
      [%Token{type: :comma} | resto2] -> argumentos_sem_parens(resto2, [arg | acc])
      _ -> {Enum.reverse([arg | acc]), resto}
    end
  end

  # Le itens de uma lista/tupla separados por virgula, ate o token de fechamento.
  defp elementos([%Token{type: tipo} | resto], acc, tipo), do: {Enum.reverse(acc), resto}

  defp elementos(tokens, acc, fechamento) do
    {item, resto} = expressao(tokens, 0)

    case resto do
      [%Token{type: :comma} | resto2] ->
        elementos(resto2, [item | acc], fechamento)

      [%Token{type: tipo} | _] when tipo == fechamento ->
        elementos(resto, [item | acc], fechamento)

      _ ->
        raise "esperava ',' ou o fim da colecao"
    end
  end

  # Le pares de um mapa: chave => valor  ou  chave: valor.
  defp pares_mapa([%Token{type: :right_brace} | resto], acc) do
    {Enum.reverse(acc), resto}
  end

  defp pares_mapa(tokens, acc) do
    {chave, resto} = expressao(tokens, 0)

    {chave, valor, resto2} =
      case resto do
        [%Token{type: :arrow} | r] ->
          {valor, r2} = expressao(r, 0)
          {chave, valor, r2}

        [%Token{type: :colon} | r] ->
          {valor, r2} = expressao(r, 0)
          # "a: 1" tem chave atomo :a, nao a variavel a
          {chave_como_atomo(chave), valor, r2}

        _ ->
          raise "esperava '=>' ou ':' dentro do mapa"
      end

    par = {:pair, chave, valor}

    case resto2 do
      [%Token{type: :comma} | r] -> pares_mapa(r, [par | acc])
      [%Token{type: :right_brace} | _] -> pares_mapa(resto2, [par | acc])
      _ -> raise "esperava ',' ou '}' no mapa"
    end
  end

  # Pos-fixo de ponto: a.b, a.b(), a.b 1, a.b.c
  defp posfixo(expr, [%Token{type: :dot} | depois]) do
    {nome, linha, resto} = campo(depois)
    alvo = {:dot, expr, nome}

    cond do
      match?([%Token{type: :left_paren} | _], resto) ->
        [%Token{type: :left_paren} | resto2] = resto
        {args, resto3} = argumentos(resto2, [])
        posfixo({:call, alvo, args}, resto3)

      inicia_argumento_sem_parens?(resto, linha) ->
        {args, resto2} = argumentos_sem_parens(resto, [])
        posfixo({:call, alvo, args}, resto2)

      true ->
        posfixo(alvo, resto)
    end
  end

  defp posfixo(expr, resto), do: {expr, resto}

  # Nome depois do ponto (devolve nome, linha e resto).
  defp campo([%Token{type: :identifier, lexeme: nome, line: linha} | resto]),
    do: {{:var, nome}, linha, resto}

  defp campo(_), do: raise("esperava um nome depois do '.'")

  # Chave de mapa no formato "nome:" vira atomo: {:var, "a"} -> {:literal, :a}.
  defp chave_como_atomo({:var, nome}), do: {:literal, String.to_atom(nome)}
  defp chave_como_atomo(outra), do: outra

  # Ha argumento solto (chamada sem parenteses) na MESMA linha logo depois?
  defp inicia_argumento_sem_parens?([%Token{line: linha_arg} = proximo | _], linha) do
    linha_arg == linha and inicia_primario?(proximo)
  end

  defp inicia_argumento_sem_parens?(_resto, _linha), do: false

  # Diz se o token pode comecar uma expressao (ou seja, pode ser argumento).
  defp inicia_primario?(%Token{type: tipo}) do
    tipo in [
      :integer,
      :float,
      :atom,
      :char,
      :string_start,
      :sigil_start,
      :identifier,
      :left_bracket,
      :left_brace,
      :percent,
      true,
      false,
      nil
    ]
  end

  # Modificadores do sigil: "~s(x)u" -> "u"; heredoc "~s\"\"\"x\"\"\"u" -> "u".
  defp modificadores_sigil(inicio, fim) do
    tamanho_delim = if String.length(inicio) == 5, do: 3, else: 1
    String.slice(fim, tamanho_delim..-1//1) || ""
  end
end
