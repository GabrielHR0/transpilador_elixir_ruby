defmodule Transpilador.Codegen do
  @moduledoc "Gera codigo Ruby a partir da AST produzida pelo parser Elixir."

  alias Transpilador.{Ast, Semantico}

  defmodule Error do
    defexception [:message]
  end

  @reservadas ~w(alias and begin break case class def do else elsif end ensure false for if in module next nil not or redo rescue retry return self super then true undef unless until when while yield)

  @operadores %{
    or: "||",
    or_or: "||",
    bitwise_or: "|",
    and: "&&",
    and_and: "&&",
    bitwise_and: "&",
    bitwise_xor: "^",
    equal_equal: "==",
    not_equal: "!=",
    less: "<",
    less_equal: "<=",
    greater: ">",
    greater_equal: ">=",
    bitwise_shift_left: "<<",
    bitwise_shift_right: ">>",
    shift_left: "<<",
    shift_right: ">>",
    range: "..",
    list_concat: "+",
    list_subtract: "-",
    binary_concat: "+",
    plus: "+",
    minus: "-",
    star: "*",
    slash: "/",
    power: "**"
  }

  def transpilar(source) when is_binary(source) do
    ast = Ast.programa(source)

    case Semantico.analisar(ast) do
      {:ok, _info} -> {:ok, gerar(ast)}
      {:error, mensagem} -> {:error, mensagem}
    end
  rescue
    e in Error -> {:error, e.message}
    e -> {:error, Exception.message(e)}
  end

  def gerar(ast) do
    ast = resolver_aliases(ast)
    gerar(ast, 0) <> "\n"
  end

  defp gerar({:program, corpo}, nivel), do: corpo_bloco(corpo, nivel)
  defp gerar({:block, corpo}, nivel), do: corpo_bloco(corpo, nivel)
  defp gerar({:defmodule, nome, corpo}, nivel), do: modulo(nome, corpo, nivel)

  defp gerar({:if, condicao, corpo, senao}, nivel) do
    ind = ind(nivel)
    base = "#{ind}if #{codigo(condicao, nivel)}\n" <> corpo_bloco(corpo, nivel + 1)

    base =
      if senao do
        base <> "\n#{ind}else\n" <> corpo_bloco(senao, nivel + 1)
      else
        base
      end

    base <> "\n#{ind}end"
  end

  defp gerar({:while, condicao, corpo}, nivel) do
    ind = ind(nivel)
    "#{ind}while #{codigo(condicao, nivel)}\n" <> corpo_bloco(corpo, nivel + 1) <> "\n#{ind}end"
  end

  defp gerar({:case, expr, clausulas}, nivel) do
    clausulas =
      Enum.map(clausulas, fn {:clause, padrao, guarda, corpo} ->
        {padrao(padrao), guarda, corpo}
      end)

    case_generico(codigo(expr, nivel), clausulas, nivel, "nenhuma clausula de case corresponde")
  end

  defp gerar({:cond, []}, _nivel), do: erro("cond sem clausulas")

  defp gerar({:cond, [{:clause, primeira, _guarda, corpo1} | resto]}, nivel) do
    ind = ind(nivel)

    partes =
      ["#{ind}if #{codigo(primeira, nivel)}\n" <> corpo_bloco(corpo1, nivel + 1)] ++
        Enum.map(resto, fn {:clause, condicao, _guarda, corpo} ->
          "#{ind}elsif #{codigo(condicao, nivel)}\n" <> corpo_bloco(corpo, nivel + 1)
        end) ++
        [
          "#{ind}else\n#{ind(nivel + 1)}raise ArgumentError, \"nenhuma condicao verdadeira em cond\""
        ]

    Enum.join(partes, "\n") <> "\n#{ind}end"
  end

  defp gerar({:fn, clausulas}, nivel) do
    case clausulas do
      [{:fn_clause, params, nil, corpo}] ->
        if params_simples?(params) do
          lambda_simples(params, corpo, nivel)
        else
          lambda_case(clausulas, nivel)
        end

      _ ->
        lambda_case(clausulas, nivel)
    end
  end

  defp gerar({:def, _, _, _, _}, _nivel), do: erro("def fora de um bloco agrupado")
  defp gerar({:defp, _, _, _, _}, _nivel), do: erro("defp fora de um bloco agrupado")
  defp gerar(no, nivel), do: codigo(no, nivel)

  defp modulo(nome, corpo, nivel) do
    nome
    |> String.split(".")
    |> abrir_modulos(corpo, nivel)
  end

  defp abrir_modulos([parte], corpo, nivel) do
    ind = ind(nivel)
    "#{ind}module #{parte}\n" <> corpo_bloco(corpo, nivel + 1, :modulo) <> "\n#{ind}end"
  end

  defp abrir_modulos([parte | resto], corpo, nivel) do
    ind = ind(nivel)
    "#{ind}module #{parte}\n" <> abrir_modulos(resto, corpo, nivel + 1) <> "\n#{ind}end"
  end

  defp corpo_bloco(corpo, nivel, escopo \\ :programa) do
    corpo
    |> agrupar_defs()
    |> Enum.map_join("\n", fn
      {:defs, tipo, nome, aridades} -> defs(tipo, nome, aridades, nivel, escopo)
      stmt -> gerar_stmt(stmt, nivel)
    end)
    |> garantir_corpo(nivel)
  end

  defp garantir_corpo("", nivel), do: ind(nivel) <> "nil"
  defp garantir_corpo(texto, _nivel), do: texto

  defp gerar_stmt(stmt, nivel) do
    texto = gerar(stmt, nivel)
    prefixo = ind(nivel)

    if String.starts_with?(texto, prefixo) do
      texto
    else
      prefixo <> texto
    end
  end

  defp agrupar_defs(corpo) do
    {ordem, mapa} =
      Enum.reduce(corpo, {[], %{}}, fn
        {:def, nome, params, guarda, corpo}, acc ->
          acumular_def(acc, :def, nome, params, guarda, corpo)

        {:defp, nome, params, guarda, corpo}, acc ->
          acumular_def(acc, :defp, nome, params, guarda, corpo)

        stmt, {ordem, mapa} ->
          {[{:stmt, stmt} | ordem], mapa}
      end)

    Enum.flat_map(Enum.reverse(ordem), fn
      {:stmt, stmt} -> [stmt]
      {:defs, {tipo, nome} = chave} -> [{:defs, tipo, nome, Map.fetch!(mapa, chave)}]
    end)
  end

  defp acumular_def({ordem, mapa}, tipo, nome, params, guarda, corpo) do
    chave = {tipo, nome}
    aridade = length(params)
    clausula = {params, guarda, corpo}

    case Map.fetch(mapa, chave) do
      {:ok, {aridades, por_aridade}} ->
        aridades = if aridade in aridades, do: aridades, else: aridades ++ [aridade]
        por_aridade = Map.update(por_aridade, aridade, [clausula], &(&1 ++ [clausula]))
        {ordem, Map.put(mapa, chave, {aridades, por_aridade})}

      :error ->
        {[{:defs, chave} | ordem], Map.put(mapa, chave, {[aridade], %{aridade => [clausula]}})}
    end
  end

  defp defs(tipo, nome, {aridades, por_aridade}, nivel, escopo) do
    case aridades do
      [aridade] ->
        defs_aridade(
          tipo,
          nome,
          aridade,
          Map.fetch!(por_aridade, aridade),
          nivel,
          escopo,
          nome_metodo(nome),
          true
        )

      _ ->
        defs_multiplas(tipo, nome, aridades, por_aridade, nivel, escopo)
    end
  end

  defp defs_aridade(tipo, nome, aridade, clausulas, nivel, escopo, assinatura_nome, marcar?) do
    decl = if tipo == :defp and escopo == :programa, do: "private def", else: "def"
    assinatura = if escopo == :modulo, do: "self." <> assinatura_nome, else: assinatura_nome

    texto =
      case clausulas do
        [{params, nil, corpo}] ->
          if params_simples?(params) do
            metodo_simples(decl, assinatura, nome, params, corpo, nivel, escopo)
          else
            metodo_case(decl, assinatura, nome, aridade, clausulas, nivel, escopo)
          end

        _ ->
          metodo_case(decl, assinatura, nome, aridade, clausulas, nivel, escopo)
      end

    if marcar? and escopo == :modulo and tipo == :defp do
      texto <> "\n#{ind(nivel)}private_class_method :#{assinatura_nome}"
    else
      texto
    end
  end

  defp defs_multiplas(tipo, nome, aridades, por_aridade, nivel, escopo) do
    internos = Enum.map(aridades, fn aridade -> {aridade, nome_interno(nome, aridade)} end)

    texto_internos =
      internos
      |> Enum.map_join("\n", fn {aridade, interno} ->
        defs_aridade(
          tipo,
          nome,
          aridade,
          Map.fetch!(por_aridade, aridade),
          nivel,
          escopo,
          interno,
          false
        )
      end)

    assinatura = if escopo == :modulo, do: "self." <> nome_metodo(nome), else: nome_metodo(nome)
    decl = if tipo == :defp and escopo == :programa, do: "private def", else: "def"
    ind = ind(nivel)

    ramos =
      Enum.map_join(internos, "\n", fn {aridade, interno} ->
        chamada_interna = interno <> "(" <> argumentos_internos(aridade) <> ")"
        "#{ind(nivel + 1)}when #{aridade}\n#{ind(nivel + 2)}#{chamada_interna}"
      end)

    dispatcher =
      "#{ind}#{decl} #{assinatura}(*args)\n" <>
        "#{ind(nivel + 1)}case args.length\n" <>
        ramos <>
        "\n#{ind(nivel + 1)}else\n" <>
        "#{ind(nivel + 2)}raise ArgumentError, \"nenhuma aridade de #{nome} corresponde\"\n" <>
        "#{ind(nivel + 1)}end\n" <>
        "#{ind}end"

    privados =
      if escopo == :modulo do
        nomes =
          if tipo == :defp do
            [nome_metodo(nome) | Enum.map(internos, fn {_aridade, interno} -> interno end)]
          else
            Enum.map(internos, fn {_aridade, interno} -> interno end)
          end

        "\n#{ind}private_class_method " <> Enum.map_join(nomes, ", ", &(":" <> &1))
      else
        ""
      end

    texto_internos <> "\n" <> dispatcher <> privados
  end

  defp nome_interno(nome, aridade), do: "__transp_#{var_ruby(nome)}_#{aridade}"

  defp argumentos_internos(0), do: ""
  defp argumentos_internos(aridade), do: Enum.map_join(0..(aridade - 1), ", ", &"args[#{&1}]")

  defp metodo_simples(decl, assinatura, _nome, params, corpo, nivel, escopo) do
    nomes = Enum.map_join(params, ", ", &param_ruby(&1, nivel))
    ind = ind(nivel)
    corpo = corpo_bloco(corpo_lista(corpo), nivel + 1, escopo)

    "#{ind}#{decl} #{assinatura}(#{nomes})\n" <> corpo <> "\n#{ind}end"
  end

  defp param_ruby({:var, nome}, _nivel), do: var_ruby(nome)

  defp param_ruby({:default, {:var, nome}, valor}, nivel) do
    "#{var_ruby(nome)} = #{codigo(valor, nivel)}"
  end

  defp metodo_case(decl, assinatura, nome, aridade, clausulas, nivel, _escopo) do
    args = Enum.map_join(0..(aridade - 1), ", ", &"_arg#{&1}")
    sujeito = if aridade == 0, do: "true", else: "[" <> args <> "]"

    clausulas =
      Enum.map(clausulas, fn {params, guarda, corpo} ->
        padrao =
          if aridade == 0, do: "_", else: "[" <> Enum.map_join(params, ", ", &padrao/1) <> "]"

        {padrao, guarda, corpo}
      end)

    ind = ind(nivel)

    corpo =
      case_generico(
        sujeito,
        clausulas,
        nivel + 1,
        "nenhuma clausula de #{nome}/#{aridade} corresponde"
      )

    "#{ind}#{decl} #{assinatura}(#{args})\n" <> corpo <> "\n#{ind}end"
  end

  defp case_generico(sujeito, clausulas, nivel, mensagem) do
    ind = ind(nivel)

    ramos =
      Enum.map_join(clausulas, "\n", fn {padrao, guarda, corpo} ->
        sufixo = if guarda, do: " if #{codigo(guarda, 0)}", else: ""
        "#{ind(nivel + 1)}in #{padrao}#{sufixo}\n" <> corpo_bloco(corpo_lista(corpo), nivel + 2)
      end)

    "#{ind}case #{sujeito}\n" <>
      ramos <>
      "\n#{ind(nivel + 1)}else\n" <>
      "#{ind(nivel + 2)}raise ArgumentError, #{inspect(mensagem)}\n" <>
      "#{ind}end"
  end

  defp lambda_simples(params, corpo, nivel) do
    nomes = Enum.map_join(params, ", ", fn {:var, n} -> var_ruby(n) end)
    ind = ind(nivel)
    "lambda { |#{nomes}|\n" <> corpo_bloco(corpo_lista(corpo), nivel + 1) <> "\n#{ind}}"
  end

  defp lambda_case(clausulas, nivel) do
    [{:fn_clause, params, _guarda, _corpo} | _] = clausulas
    aridade = length(params)
    args = Enum.map_join(0..(aridade - 1), ", ", &"_arg#{&1}")
    sujeito = if aridade == 0, do: "true", else: "[" <> args <> "]"

    clausulas =
      Enum.map(clausulas, fn {:fn_clause, params, guarda, corpo} ->
        padrao =
          if aridade == 0, do: "_", else: "[" <> Enum.map_join(params, ", ", &padrao/1) <> "]"

        {padrao, guarda, corpo}
      end)

    ind = ind(nivel)

    "lambda { |#{args}|\n" <>
      case_generico(
        sujeito,
        clausulas,
        nivel + 1,
        "nenhuma clausula da funcao anonima corresponde"
      ) <>
      "\n#{ind}}"
  end

  defp bloco_fn(clausulas, nivel) do
    case clausulas do
      [{:fn_clause, params, nil, corpo}] ->
        if params_simples?(params) do
          bloco_simples(params, corpo, nivel)
        else
          bloco_case(clausulas, nivel)
        end

      _ ->
        bloco_case(clausulas, nivel)
    end
  end

  defp bloco_simples(params, corpo, nivel) do
    nomes = Enum.map_join(params, ", ", fn {:var, n} -> var_ruby(n) end)
    ind = ind(nivel)
    "{ |#{nomes}|\n" <> corpo_bloco(corpo_lista(corpo), nivel + 1) <> "\n#{ind}}"
  end

  defp bloco_comparador([{:fn_clause, [esq, dir], nil, corpo}], nivel) do
    case {esq, dir} do
      {{:var, a}, {:var, b}} ->
        ind = ind(nivel)

        "{ |#{var_ruby(a)}, #{var_ruby(b)}|\n" <>
          "#{ind(nivel + 1)}__cmp = begin\n" <>
          corpo_bloco(corpo_lista(corpo), nivel + 2) <>
          "\n#{ind(nivel + 1)}end\n" <>
          "#{ind(nivel + 1)}__cmp ? -1 : 1\n" <>
          "#{ind}}"

      _ ->
        erro("Enum.sort/2 com comparador complexo ainda nao suportado")
    end
  end

  defp bloco_comparador(_clausulas, _nivel) do
    erro("Enum.sort/2 com comparador complexo ainda nao suportado")
  end

  defp bloco_case(clausulas, nivel) do
    [{:fn_clause, params, _guarda, _corpo} | _] = clausulas
    aridade = length(params)
    args = Enum.map_join(0..(aridade - 1), ", ", &"_arg#{&1}")
    sujeito = if aridade == 0, do: "true", else: "[" <> args <> "]"

    clausulas =
      Enum.map(clausulas, fn {:fn_clause, params, guarda, corpo} ->
        padrao =
          if aridade == 0, do: "_", else: "[" <> Enum.map_join(params, ", ", &padrao/1) <> "]"

        {padrao, guarda, corpo}
      end)

    ind = ind(nivel)

    "{ |#{args}|\n" <>
      case_generico(
        sujeito,
        clausulas,
        nivel + 1,
        "nenhuma clausula da funcao anonima corresponde"
      ) <>
      "\n#{ind}}"
  end

  defp codigo({:literal, valor}, _nivel), do: literal(valor)
  defp codigo({:var, nome}, _nivel), do: if(alias?(nome), do: nome, else: var_ruby(nome))
  defp codigo({:grouping, expr}, nivel), do: "(#{codigo(expr, nivel)})"

  defp codigo({:unary, op, expr}, nivel) do
    case op do
      :not -> "!(#{codigo(expr, nivel)})"
      :bang -> "!(#{codigo(expr, nivel)})"
      :minus -> "-#{codigo(expr, nivel)}"
      :plus -> "+#{codigo(expr, nivel)}"
      _ -> erro("operador unario nao suportado: #{op}")
    end
  end

  defp codigo({:binary, :pipe, esq, dir}, nivel), do: codigo(inserir_pipe(esq, dir), nivel)

  defp codigo({:binary, :equal, alvo, valor}, nivel) do
    "#{alvo_codigo(alvo)} = #{codigo(valor, nivel)}"
  end

  defp codigo({:binary, :in, esq, dir}, nivel) do
    "(#{codigo(dir, nivel)}).include?(#{codigo(esq, nivel)})"
  end

  defp codigo({:binary, :match_op, esq, {:string, _} = dir}, nivel) do
    "(#{codigo(esq, nivel)}).include?(#{codigo(dir, nivel)})"
  end

  defp codigo({:binary, :match_op, esq, dir}, nivel) do
    "!!((#{codigo(esq, nivel)}) =~ (#{codigo(dir, nivel)}))"
  end

  defp codigo({:binary, :equal_equal_equal, esq, dir}, nivel) do
    "((#{codigo(esq, nivel)}).eql?(#{codigo(dir, nivel)}))"
  end

  defp codigo({:binary, :not_equal_equal, esq, dir}, nivel) do
    "!((#{codigo(esq, nivel)}).eql?(#{codigo(dir, nivel)}))"
  end

  defp codigo({:binary, op, esq, dir}, nivel) do
    "#{codigo(esq, nivel)} #{op_ruby(op)} #{codigo(dir, nivel)}"
  end

  defp codigo({:call, callee, args}, nivel), do: chamada(callee, args, nivel)

  defp codigo({:dot, receptor, {:var, campo}}, nivel) do
    if alias?(campo) do
      "#{codigo(receptor, nivel)}::#{campo}"
    else
      "#{codigo(receptor, nivel)}.#{campo}"
    end
  end

  defp codigo({:string, partes}, nivel), do: montar_string(partes, nivel)

  defp codigo({:sigil, nome, partes, mods}, nivel), do: sigil(nome, partes, mods, nivel)

  defp codigo({:list, itens}, nivel) do
    cond do
      itens != [] and Enum.all?(itens, &match?({:pair, _, _}, &1)) ->
        "{" <>
          Enum.map_join(itens, ", ", fn {:pair, chave, valor} ->
            par_mapa(chave, valor, nivel)
          end) <> "}"

      Enum.any?(itens, &match?({:pair, _, _}, &1)) ->
        erro("lista misturando itens e palavras-chave ainda nao suportada")

      true ->
        "[" <> Enum.map_join(itens, ", ", &codigo(&1, nivel)) <> "]"
    end
  end

  defp codigo({:pair, chave, valor}, nivel), do: par_mapa(chave, valor, nivel)

  defp codigo({:tuple, itens}, nivel),
    do: "[" <> Enum.map_join(itens, ", ", &codigo(&1, nivel)) <> "]"

  defp codigo({:map, pares}, nivel) do
    "{" <>
      Enum.map_join(pares, ", ", fn {:pair, chave, valor} -> par_mapa(chave, valor, nivel) end) <>
      "}"
  end

  defp codigo({:map_update, mapa, pares}, nivel) do
    "#{codigo(mapa, nivel)}.merge(#{mapa_hash(pares, nivel)})"
  end

  defp codigo({:if, _, _, _} = no, nivel), do: gerar(no, nivel)
  defp codigo({:case, _, _} = no, nivel), do: gerar(no, nivel)
  defp codigo({:cond, _} = no, nivel), do: gerar(no, nivel)
  defp codigo({:fn, _} = no, nivel), do: gerar(no, nivel)
  defp codigo(outro, _nivel), do: erro("no ainda nao suportado: #{inspect(outro)}")

  defp mapa_hash(pares, nivel) do
    "{" <>
      Enum.map_join(pares, ", ", fn {:pair, chave, valor} -> par_mapa(chave, valor, nivel) end) <>
      "}"
  end

  defp chamada({:var, nome}, args, nivel) do
    if alias?(nome) do
      erro("chamada de modulo sem ponto nao suportada: #{nome}")
    else
      "#{nome_metodo(nome)}(#{codigo_args(args, nivel)})"
    end
  end

  defp chamada({:dot, receptor, {:var, funcao}}, args, nivel) do
    case modulo_de(receptor) do
      {:ok, modulo} -> chamada_modulo(modulo, funcao, args, nivel)
      :nao -> "#{codigo({:dot, receptor, {:var, funcao}}, nivel)}(#{codigo_args(args, nivel)})"
    end
  end

  defp chamada(callee, args, nivel) do
    "#{codigo(callee, nivel)}(#{codigo_args(args, nivel)})"
  end

  defp chamada_modulo("IO", "puts", [x], n), do: "puts(#{codigo(x, n)})"
  defp chamada_modulo("IO", "print", [x], n), do: "print(#{codigo(x, n)})"
  defp chamada_modulo("IO", "inspect", [x | _], n), do: "p(#{codigo(x, n)})"
  defp chamada_modulo("IO", "write", [x], n), do: "print(#{codigo(x, n)})"
  defp chamada_modulo("IO", "gets", [], _n), do: "gets()"
  defp chamada_modulo("IO", "gets", [x], n), do: "((print(#{codigo(x, n)})); gets())"

  defp chamada_modulo("Kernel", "is_integer", [x], n), do: "(#{codigo(x, n)}).is_a?(Integer)"
  defp chamada_modulo("Kernel", "is_float", [x], n), do: "(#{codigo(x, n)}).is_a?(Float)"
  defp chamada_modulo("Kernel", "is_number", [x], n), do: "(#{codigo(x, n)}).is_a?(Numeric)"
  defp chamada_modulo("Kernel", "is_binary", [x], n), do: "(#{codigo(x, n)}).is_a?(String)"
  defp chamada_modulo("Kernel", "is_list", [x], n), do: "(#{codigo(x, n)}).is_a?(Array)"
  defp chamada_modulo("Kernel", "is_map", [x], n), do: "(#{codigo(x, n)}).is_a?(Hash)"
  defp chamada_modulo("Kernel", "is_nil", [x], n), do: "(#{codigo(x, n)}).nil?"

  defp chamada_modulo("Kernel", "is_boolean", [x], n),
    do: "((#{codigo(x, n)}) == true || (#{codigo(x, n)}) == false)"

  defp chamada_modulo("Kernel", "is_atom", [x], n),
    do:
      "((#{codigo(x, n)}).is_a?(Symbol) || (#{codigo(x, n)}) == true || (#{codigo(x, n)}) == false || (#{codigo(x, n)}) == nil)"

  defp chamada_modulo("Kernel", "is_function", [x | _], n),
    do: "(#{codigo(x, n)}).respond_to?(:call)"

  defp chamada_modulo("Kernel", "length", [x], n), do: "(#{codigo(x, n)}).length"
  defp chamada_modulo("Kernel", "size", [x], n), do: "(#{codigo(x, n)}).size"
  defp chamada_modulo("Kernel", "hd", [x], n), do: "(#{codigo(x, n)}).first"
  defp chamada_modulo("Kernel", "tl", [x], n), do: "(#{codigo(x, n)}).drop(1)"
  defp chamada_modulo("Kernel", "elem", [x, i], n), do: "(#{codigo(x, n)})[#{codigo(i, n)}]"
  defp chamada_modulo("Kernel", "abs", [x], n), do: "(#{codigo(x, n)}).abs"
  defp chamada_modulo("Kernel", "round", [x], n), do: "(#{codigo(x, n)}).round"

  defp chamada_modulo("Kernel", "round", [x, p], n),
    do: "(#{codigo(x, n)}).round(#{codigo(p, n)})"

  defp chamada_modulo("Kernel", "trunc", [x], n), do: "(#{codigo(x, n)}).truncate"
  defp chamada_modulo("Kernel", "div", [a, b], n), do: "(#{codigo(a, n)}).div(#{codigo(b, n)})"

  defp chamada_modulo("Kernel", "rem", [a, b], n),
    do: "(#{codigo(a, n)}).remainder(#{codigo(b, n)})"

  defp chamada_modulo("Kernel", "to_string", [x], n), do: "(#{codigo(x, n)}).to_s"
  defp chamada_modulo("Kernel", "inspect", [x], n), do: "(#{codigo(x, n)}).inspect"
  defp chamada_modulo("Kernel", "max", [a, b], n), do: "[#{codigo(a, n)}, #{codigo(b, n)}].max"
  defp chamada_modulo("Kernel", "min", [a, b], n), do: "[#{codigo(a, n)}, #{codigo(b, n)}].min"
  defp chamada_modulo("Kernel", "raise", [x], n), do: "raise(#{codigo(x, n)})"
  defp chamada_modulo("Kernel", funcao, args, n), do: "#{funcao}(#{codigo_args(args, n)})"

  # Enum.sort/2 compara com funcao booleana; Ruby espera -1/0/1.
  defp chamada_modulo("Enum", "sort", [enum, {:fn, clausulas}], n) do
    "#{codigo(enum, n)}.sort #{bloco_comparador(clausulas, n)}"
  end

  defp chamada_modulo("Enum", "sort", [enum, fun], n) do
    ind = ind(n)

    "#{codigo(enum, n)}.sort { |a, b|\n" <>
      "#{ind(n + 1)}(#{codigo(fun, n)}).call(a, b) ? -1 : 1\n#{ind}}"
  end

  defp chamada_modulo("Enum", funcao, [enum, {:fn, clausulas}], n)
       when funcao in ~w(map filter reject each any? all? find count sort_by group_by flat_map take_while drop_while min_by max_by uniq_by) do
    "#{codigo(enum, n)}.#{funcao} #{bloco_fn(clausulas, n)}"
  end

  defp chamada_modulo("Enum", funcao, [enum, fun], n)
       when funcao in ~w(map filter reject each any? all? find count sort_by group_by flat_map take_while drop_while min_by max_by uniq_by) do
    "#{codigo(enum, n)}.#{funcao}(#{captura(fun)})"
  end

  defp chamada_modulo("Enum", "reduce", [enum, acc, {:fn, clausulas}], n) do
    "#{codigo(enum, n)}.reduce(#{codigo(acc, n)}) #{bloco_fn(clausulas, n)}"
  end

  defp chamada_modulo("Enum", "reduce", [enum, {:fn, clausulas}], n) do
    "#{codigo(enum, n)}.reduce #{bloco_fn(clausulas, n)}"
  end

  defp chamada_modulo("Enum", "at", [enum, i], n), do: "(#{codigo(enum, n)})[#{codigo(i, n)}]"

  defp chamada_modulo("Enum", "member?", [enum, x], n),
    do: "(#{codigo(enum, n)}).include?(#{codigo(x, n)})"

  defp chamada_modulo("Enum", "join", [enum], n), do: "(#{codigo(enum, n)}).join"

  defp chamada_modulo("Enum", "join", [enum, sep], n),
    do: "(#{codigo(enum, n)}).join(#{codigo(sep, n)})"

  defp chamada_modulo("Enum", "count", [enum], n), do: "(#{codigo(enum, n)}).count"
  defp chamada_modulo("Enum", "empty?", [enum], n), do: "(#{codigo(enum, n)}).empty?"
  defp chamada_modulo("Enum", "sort", [enum], n), do: "(#{codigo(enum, n)}).sort"
  defp chamada_modulo("Enum", "uniq", [enum], n), do: "(#{codigo(enum, n)}).uniq"
  defp chamada_modulo("Enum", "reverse", [enum], n), do: "(#{codigo(enum, n)}).reverse"
  defp chamada_modulo("Enum", "sum", [enum], n), do: "(#{codigo(enum, n)}).sum"
  defp chamada_modulo("Enum", "min", [enum], n), do: "(#{codigo(enum, n)}).min"
  defp chamada_modulo("Enum", "max", [enum], n), do: "(#{codigo(enum, n)}).max"
  defp chamada_modulo("Enum", "first", [enum], n), do: "(#{codigo(enum, n)}).first"
  defp chamada_modulo("Enum", "last", [enum], n), do: "(#{codigo(enum, n)}).last"

  defp chamada_modulo("Enum", "take", [enum, q], n),
    do: "(#{codigo(enum, n)}).take(#{codigo(q, n)})"

  defp chamada_modulo("Enum", "drop", [enum, q], n),
    do: "(#{codigo(enum, n)}).drop(#{codigo(q, n)})"

  defp chamada_modulo("Enum", "zip", [a, b], n), do: "(#{codigo(a, n)}).zip(#{codigo(b, n)})"
  defp chamada_modulo("Enum", "to_list", [enum], n), do: "(#{codigo(enum, n)}).to_a"

  defp chamada_modulo("Enum", funcao, [enum | resto], n),
    do: "(#{codigo(enum, n)}).#{funcao}(#{codigo_args(resto, n)})"

  defp chamada_modulo("String", "length", [s], n), do: "(#{codigo(s, n)}).length"
  defp chamada_modulo("String", "first", [s], n), do: "(#{codigo(s, n)})[0]"
  defp chamada_modulo("String", "last", [s], n), do: "(#{codigo(s, n)})[-1]"

  defp chamada_modulo("String", "slice", [s, i, q], n),
    do: "(#{codigo(s, n)})[#{codigo(i, n)}, #{codigo(q, n)}]"

  defp chamada_modulo("String", "slice", [s, r], n), do: "(#{codigo(s, n)})[#{codigo(r, n)}]"
  defp chamada_modulo("String", "duplicate", [s, q], n), do: "(#{codigo(s, n)}) * #{codigo(q, n)}"

  defp chamada_modulo("String", "join", [lista, sep], n),
    do: "(#{codigo(lista, n)}).join(#{codigo(sep, n)})"

  defp chamada_modulo("String", funcao, [s | resto], n),
    do: "(#{codigo(s, n)}).#{renomear_string(funcao)}(#{codigo_args(resto, n)})"

  defp chamada_modulo("Map", "get", [m, k], n), do: "(#{codigo(m, n)})[#{codigo(k, n)}]"

  defp chamada_modulo("Map", "get", [m, k, d], n),
    do: "(#{codigo(m, n)}).fetch(#{codigo(k, n)}, #{codigo(d, n)})"

  defp chamada_modulo("Map", "put", [m, k, v], n),
    do: "(#{codigo(m, n)}).merge(#{codigo(k, n)} => #{codigo(v, n)})"

  defp chamada_modulo("Map", "has_key?", [m, k], n), do: "(#{codigo(m, n)}).key?(#{codigo(k, n)})"
  defp chamada_modulo("Map", "keys", [m], n), do: "(#{codigo(m, n)}).keys"
  defp chamada_modulo("Map", "values", [m], n), do: "(#{codigo(m, n)}).values"
  defp chamada_modulo("Map", "merge", [a, b], n), do: "(#{codigo(a, n)}).merge(#{codigo(b, n)})"

  defp chamada_modulo("Map", "delete", [m, k], n),
    do: "(#{codigo(m, n)}).reject { |__k, __v| __k == #{codigo(k, n)} }"

  defp chamada_modulo("Map", funcao, [m | resto], n),
    do: "(#{codigo(m, n)}).#{funcao}(#{codigo_args(resto, n)})"

  defp chamada_modulo("List", "first", [l], n), do: "(#{codigo(l, n)}).first"
  defp chamada_modulo("List", "last", [l], n), do: "(#{codigo(l, n)}).last"
  defp chamada_modulo("List", "flatten", [l], n), do: "(#{codigo(l, n)}).flatten"

  defp chamada_modulo("List", "delete", [l, x], n),
    do: "(#{codigo(l, n)}).reject { |__x| __x == #{codigo(x, n)} }"

  defp chamada_modulo("List", "duplicate", [x, q], n),
    do: "Array.new(#{codigo(q, n)}, #{codigo(x, n)})"

  defp chamada_modulo("List", "wrap", [x], n), do: "Array(#{codigo(x, n)})"

  defp chamada_modulo("List", funcao, [l | resto], n),
    do: "(#{codigo(l, n)}).#{funcao}(#{codigo_args(resto, n)})"

  defp chamada_modulo("Regex", "match?", [r, s], n),
    do: "(#{codigo(r, n)}).match?(#{codigo(s, n)})"

  defp chamada_modulo("Regex", "replace", [r, s, rep], n),
    do: "(#{codigo(s, n)}).gsub(#{codigo(r, n)}, #{codigo(rep, n)})"

  defp chamada_modulo("Regex", "split", [r, s], n), do: "(#{codigo(s, n)}).split(#{codigo(r, n)})"

  defp chamada_modulo("Regex", "run", [r, s], n),
    do: "((#{codigo(r, n)}).match(#{codigo(s, n)})&.to_a || [])"

  defp chamada_modulo(modulo, funcao, args, n) do
    "#{modulo_ruby(modulo)}.#{nome_metodo(funcao)}(#{codigo_args(args, n)})"
  end

  defp inserir_pipe(esq, {:call, callee, args}), do: {:call, callee, [esq | args]}
  defp inserir_pipe(esq, {:var, _} = callee), do: {:call, callee, [esq]}
  defp inserir_pipe(esq, {:dot, _, _} = callee), do: {:call, callee, [esq]}
  defp inserir_pipe(_esq, outro), do: erro("pipe para alvo nao suportado: #{inspect(outro)}")

  defp modulo_de({:var, nome}) do
    if alias?(nome), do: {:ok, nome}, else: :nao
  end

  defp modulo_de({:dot, receptor, {:var, campo}}) do
    if alias?(campo) do
      case modulo_de(receptor) do
        {:ok, modulo} -> {:ok, modulo <> "." <> campo}
        :nao -> :nao
      end
    else
      :nao
    end
  end

  defp modulo_de(_), do: :nao

  defp modulo_ruby(modulo), do: String.replace(modulo, ".", "::")

  defp captura({:var, nome}) do
    if alias?(nome),
      do: erro("nao da para capturar modulo como funcao: #{nome}"),
      else: "&method(:#{nome_metodo(nome)})"
  end

  defp captura({:dot, receptor, {:var, funcao}}) do
    "&#{codigo(receptor, 0)}.method(:#{nome_metodo(funcao)})"
  end

  defp captura({:grouping, expr}), do: "&#{codigo(expr, 0)}"
  defp captura(outro), do: erro("esperava uma funcao, recebi: #{inspect(outro)}")

  defp renomear_string("trim"), do: "strip"
  defp renomear_string("contains?"), do: "include?"
  defp renomear_string("starts_with?"), do: "start_with?"
  defp renomear_string("ends_with?"), do: "end_with?"
  defp renomear_string("replace"), do: "gsub"
  defp renomear_string("to_integer"), do: "to_i"
  defp renomear_string("to_float"), do: "to_f"
  defp renomear_string("to_atom"), do: "to_sym"
  defp renomear_string(funcao), do: funcao

  defp codigo_args(args, nivel), do: Enum.map_join(args, ", ", &codigo(&1, nivel))

  defp alvo_codigo({:var, nome}), do: var_ruby(nome)
  defp alvo_codigo({:tuple, itens}), do: Enum.map_join(itens, ", ", &alvo_codigo/1)
  defp alvo_codigo({:list, itens}), do: Enum.map_join(itens, ", ", &alvo_codigo/1)
  defp alvo_codigo(outro), do: erro("atribuicao para alvo nao suportado: #{inspect(outro)}")

  defp op_ruby(op) do
    case Map.fetch(@operadores, op) do
      {:ok, valor} -> valor
      :error -> erro("operador nao suportado: #{op}")
    end
  end

  defp corpo_lista({:block, corpo}), do: corpo
  defp corpo_lista(corpo) when is_list(corpo), do: corpo
  defp corpo_lista(outro), do: erro("corpo invalido: #{inspect(outro)}")

  defp params_simples?(params) do
    nomes =
      Enum.map(params, fn
        {:var, n} -> n
        {:default, {:var, n}, _valor} -> n
        _ -> nil
      end)

    Enum.all?(nomes, &is_binary/1) and
      Enum.all?(nomes, &(not alias?(&1))) and
      length(nomes) == length(Enum.uniq(Enum.map(nomes, &var_ruby/1)))
  end

  defp nome_metodo(nome) do
    if nome in @reservadas, do: nome <> "_", else: nome
  end

  defp var_ruby(nome) do
    base =
      nome
      |> String.replace_suffix("?", "_p")
      |> String.replace_suffix("!", "_b")
      |> String.replace(~r/[^a-zA-Z0-9_]/, "_")

    base =
      if base in @reservadas do
        base <> "_"
      else
        base
      end

    if base == "", do: "_var", else: base
  end

  # ============================================================
  # Resolucao de aliases: alias Foo.Bar faz "Bar" virar "Foo.Bar"
  # ============================================================

  defp resolver_aliases({:program, corpo}), do: {:program, resolver_bloco(corpo, %{})}
  defp resolver_aliases(ast), do: resolver_expr(ast, %{})

  defp resolver_bloco(corpo, aliases) do
    {corpo_rev, _aliases} =
      Enum.reduce(corpo, {[], aliases}, fn
        {:alias, caminho, apelido}, {acc, al} ->
          caminho = resolver_caminho(caminho, al)
          {acc, Map.put(al, apelido, caminho)}

        stmt, {acc, al} ->
          {[resolver_stmt(stmt, al) | acc], al}
      end)

    Enum.reverse(corpo_rev)
  end

  defp resolver_stmt({:defmodule, nome, corpo}, aliases) do
    {:defmodule, nome, resolver_bloco(corpo, aliases)}
  end

  defp resolver_stmt({tipo, nome, params, guarda, corpo}, aliases) when tipo in [:def, :defp] do
    params = Enum.map(params, &resolver_parametro(&1, aliases))
    {tipo, nome, params, resolver_expr(guarda, aliases), resolver_expr(corpo, aliases)}
  end

  defp resolver_stmt(stmt, aliases), do: resolver_expr(stmt, aliases)

  defp resolver_parametro({:default, padrao, valor}, aliases) do
    {:default, padrao, resolver_expr(valor, aliases)}
  end

  defp resolver_parametro(padrao, _aliases), do: padrao

  defp resolver_expr({:var, nome}, aliases) do
    case Map.fetch(aliases, nome) do
      {:ok, caminho} -> caminho_ast(caminho)
      :error -> {:var, nome}
    end
  end

  defp resolver_expr({:call, callee, args}, aliases) do
    {:call, resolver_expr(callee, aliases), Enum.map(args, &resolver_expr(&1, aliases))}
  end

  defp resolver_expr({:dot, receptor, campo}, aliases) do
    {:dot, resolver_expr(receptor, aliases), campo}
  end

  defp resolver_expr({:binary, op, esq, dir}, aliases) do
    {:binary, op, resolver_expr(esq, aliases), resolver_expr(dir, aliases)}
  end

  defp resolver_expr({:unary, op, expr}, aliases) do
    {:unary, op, resolver_expr(expr, aliases)}
  end

  defp resolver_expr({:grouping, expr}, aliases) do
    {:grouping, resolver_expr(expr, aliases)}
  end

  defp resolver_expr({:list, itens}, aliases) do
    {:list, Enum.map(itens, &resolver_expr(&1, aliases))}
  end

  defp resolver_expr({:pair, chave, valor}, aliases) do
    {:pair, resolver_expr(chave, aliases), resolver_expr(valor, aliases)}
  end

  defp resolver_expr({:tuple, itens}, aliases) do
    {:tuple, Enum.map(itens, &resolver_expr(&1, aliases))}
  end

  defp resolver_expr({:map, pares}, aliases) do
    {:map,
     Enum.map(pares, fn {:pair, chave, valor} ->
       {:pair, resolver_expr(chave, aliases), resolver_expr(valor, aliases)}
     end)}
  end

  defp resolver_expr({:map_update, mapa, pares}, aliases) do
    {:map_update, resolver_expr(mapa, aliases),
     Enum.map(pares, fn {:pair, chave, valor} ->
       {:pair, resolver_expr(chave, aliases), resolver_expr(valor, aliases)}
     end)}
  end

  defp resolver_expr({:string, partes}, aliases) do
    {:string, resolver_partes(partes, aliases)}
  end

  defp resolver_expr({:sigil, nome, partes, mods}, aliases) do
    {:sigil, nome, resolver_partes(partes, aliases), mods}
  end

  defp resolver_expr({:block, corpo}, aliases) do
    {:block, resolver_bloco(corpo, aliases)}
  end

  defp resolver_expr({:if, condicao, corpo, senao}, aliases) do
    {:if, resolver_expr(condicao, aliases), resolver_bloco(corpo, aliases),
     if(senao, do: resolver_bloco(senao, aliases), else: nil)}
  end

  defp resolver_expr({:case, expr, clausulas}, aliases) do
    clausulas =
      Enum.map(clausulas, fn {:clause, padrao, guarda, corpo} ->
        {:clause, padrao, resolver_expr(guarda, aliases), resolver_bloco(corpo, aliases)}
      end)

    {:case, resolver_expr(expr, aliases), clausulas}
  end

  defp resolver_expr({:cond, clausulas}, aliases) do
    clausulas =
      Enum.map(clausulas, fn {:clause, condicao, guarda, corpo} ->
        {:clause, resolver_expr(condicao, aliases), resolver_expr(guarda, aliases),
         resolver_bloco(corpo, aliases)}
      end)

    {:cond, clausulas}
  end

  defp resolver_expr({:fn, clausulas}, aliases) do
    clausulas =
      Enum.map(clausulas, fn {:fn_clause, params, guarda, corpo} ->
        {:fn_clause, params, resolver_expr(guarda, aliases), resolver_bloco(corpo, aliases)}
      end)

    {:fn, clausulas}
  end

  defp resolver_expr(nil, _aliases), do: nil
  defp resolver_expr(outro, _aliases), do: outro

  defp resolver_partes(partes, aliases) do
    Enum.map(partes, fn
      {:interp, expr} -> {:interp, resolver_expr(expr, aliases)}
      parte -> parte
    end)
  end

  defp resolver_caminho(caminho, aliases) do
    [primeiro | resto] = String.split(caminho, ".")

    case Map.fetch(aliases, primeiro) do
      {:ok, base} -> Enum.join([base | resto], ".")
      :error -> caminho
    end
  end

  defp caminho_ast(caminho) do
    caminho
    |> String.split(".")
    |> Enum.map(&{:var, &1})
    |> Enum.reduce(fn parte, acc -> {:dot, acc, parte} end)
  end

  defp alias?(nome), do: String.match?(nome, ~r/^[A-Z]/)

  defp ind(nivel), do: String.duplicate("  ", nivel)

  defp literal(true), do: "true"
  defp literal(false), do: "false"
  defp literal(nil), do: "nil"
  defp literal(valor) when is_atom(valor), do: atomo(valor)
  defp literal(valor) when is_integer(valor) or is_float(valor), do: inspect(valor)
  defp literal(valor) when is_binary(valor), do: "\"" <> escapar_texto(valor) <> "\""
  defp literal(valor), do: inspect(valor)

  defp atomo(atom) do
    nome = Atom.to_string(atom)

    if Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, nome) or
         Regex.match?(~r/^[+\-*\/<>=!&|^~%.@]+$/, nome) do
      ":" <> nome
    else
      ":" <> inspect(nome)
    end
  end

  defp par_mapa({:literal, atomo_valor}, valor, nivel) when is_atom(atomo_valor) do
    nome = Atom.to_string(atomo_valor)

    if Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, nome) do
      "#{nome}: #{codigo(valor, nivel)}"
    else
      "#{atomo(atomo_valor)} => #{codigo(valor, nivel)}"
    end
  end

  defp par_mapa(chave, valor, nivel), do: "#{codigo(chave, nivel)} => #{codigo(valor, nivel)}"

  defp padrao({:default, _padrao, _valor}) do
    erro("parametro com valor padrao so e suportado em funcao de uma clausula")
  end

  defp padrao({:var, "_"}), do: "_"
  defp padrao({:var, nome}), do: if(alias?(nome), do: nome, else: var_ruby(nome))
  defp padrao({:literal, valor}), do: literal(valor)
  defp padrao({:string, partes}), do: montar_string_sem_interp(partes)
  defp padrao({:grouping, expr}), do: "(#{padrao(expr)})"
  defp padrao({:list, itens}), do: "[" <> Enum.map_join(itens, ", ", &padrao/1) <> "]"
  defp padrao({:tuple, itens}), do: "[" <> Enum.map_join(itens, ", ", &padrao/1) <> "]"

  defp padrao({:map, pares}) do
    "{" <>
      Enum.map_join(pares, ", ", fn {:pair, chave, valor} -> par_padrao(chave, valor) end) <> "}"
  end

  defp padrao(outro), do: erro("padrao ainda nao suportado: #{inspect(outro)}")

  defp par_padrao({:literal, atomo_valor}, valor) when is_atom(atomo_valor) do
    nome = Atom.to_string(atomo_valor)

    if Regex.match?(~r/^[a-zA-Z_][a-zA-Z0-9_]*$/, nome) do
      "#{nome}: #{padrao(valor)}"
    else
      "#{atomo(atomo_valor)} => #{padrao(valor)}"
    end
  end

  defp par_padrao(chave, valor), do: "#{padrao(chave)} => #{padrao(valor)}"

  defp montar_string(partes, nivel) do
    "\"" <>
      Enum.map_join(partes, fn
        {:text, texto} -> escapar_texto(texto)
        {:interp, expr} -> "\#{#{codigo(expr, nivel)}}"
      end) <> "\""
  end

  defp montar_string_sem_interp(partes) do
    texto =
      Enum.map_join(partes, fn
        {:text, texto} -> texto
        {:interp, _} -> erro("interpolacao nao suportada neste contexto")
      end)

    "\"" <> escapar_texto(texto) <> "\""
  end

  defp escapar_texto(texto) do
    texto
    |> String.replace("\\", "\\\\")
    |> String.replace("\"", "\\\"")
    |> String.replace("\n", "\\n")
    |> String.replace("\r", "\\r")
    |> String.replace("\t", "\\t")
    |> then(&Regex.replace(~r/#(?=[{@$])/, &1, "\\#"))
  end

  defp sigil(:s, partes, _mods, nivel), do: montar_string(partes, nivel)
  defp sigil(:S, partes, _mods, _nivel), do: montar_string_sem_interp(partes)
  defp sigil(:w, partes, mods, _nivel), do: palavras(partes, mods, false)
  defp sigil(:W, partes, mods, _nivel), do: palavras(partes, mods, false)
  defp sigil(:c, partes, _mods, nivel), do: "#{montar_string(partes, nivel)}.bytes"
  defp sigil(:C, partes, _mods, _nivel), do: "#{montar_string_sem_interp(partes)}.bytes"
  defp sigil(:r, partes, mods, nivel), do: regex_sigil(partes, mods, nivel, true)
  defp sigil(:R, partes, mods, nivel), do: regex_sigil(partes, mods, nivel, false)
  defp sigil(nome, _partes, _mods, _nivel), do: erro("sigil ~#{nome} ainda nao suportado")

  defp palavras(partes, mods, _interp) do
    texto =
      Enum.map_join(partes, fn
        {:text, t} -> t
        {:interp, _} -> erro("interpolacao em ~w ainda nao suportada")
      end)

    palavras = String.split(texto)
    palavras = Enum.map(palavras, &String.replace(&1, "]", "\\]"))

    if String.contains?(mods, "a") do
      "[" <> Enum.map_join(palavras, ", ", fn p -> atomo(String.to_atom(p)) end) <> "]"
    else
      "%w[" <> Enum.join(palavras, " ") <> "]"
    end
  end

  defp regex_sigil(partes, mods, nivel, interpolar?) do
    fonte =
      if interpolar?, do: montar_string(partes, nivel), else: montar_string_sem_interp(partes)

    flags =
      [
        if(String.contains?(mods, "i"), do: "Regexp::IGNORECASE"),
        if(String.contains?(mods, "m"), do: "Regexp::MULTILINE"),
        if(String.contains?(mods, "x"), do: "Regexp::EXTENDED")
      ]
      |> Enum.reject(&is_nil/1)

    sufixo = if flags == [], do: "", else: ", " <> Enum.join(flags, " | ")
    "Regexp.new(#{fonte}#{sufixo})"
  end

  defp erro(mensagem), do: raise(Error, message: mensagem)
end
