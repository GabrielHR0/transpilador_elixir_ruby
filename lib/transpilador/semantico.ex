defmodule Transpilador.Semantico do
  @moduledoc "Analise semantica: valida variaveis e monta a tabela de simbolos"

  # ============================================================
  # Ponto de entrada
  # ============================================================

  # Recebe a AST e devolve {:ok, info} ou {:error, mensagem}.
  # "info" traz as variaveis encontradas (tabela de simbolos).
  def analisar(ast) do
    ambiente = inferir(ast, MapSet.new())
    {:ok, %{variaveis: ambiente |> MapSet.to_list() |> Enum.sort()}}
  catch
    {:erro, mensagem} -> {:error, mensagem}
  end

  # ============================================================
  # Inferencia: percorre a AST carregando o conjunto de variaveis
  # ============================================================

  # Programa e blocos: statements em sequencia compartilham o mesmo ambiente.
  defp inferir({:program, corpo}, env), do: inferir_bloco(corpo, env)
  defp inferir({:block, corpo}, env), do: inferir_bloco(corpo, env)

  # Cada defmodule abre um escopo novo; nada vaza para fora.
  defp inferir({:defmodule, _nome, corpo}, env) do
    inferir_bloco(corpo, MapSet.new())
    env
  end

  # Declaracao de alias nao introduz variavel; o codegen emite o alias Ruby.
  defp inferir({:alias, _caminho, _apelido}, env), do: env

  # Cada def/defp recebe os parametros (padroes) no seu proprio escopo.
  defp inferir({tipo, _nome, params, guarda, corpo}, env) when tipo in [:def, :defp] do
    env_params = Enum.reduce(params, MapSet.new(), &inferir_parametro/2)
    env_params = inferir_guarda(guarda, env_params)
    inferir(corpo, env_params)
    env
  end

  # if: condicao no ambiente atual; ramos em sequencia; nada vaza.
  defp inferir({:if, condicao, corpo, senao}, env) do
    env = inferir(condicao, env)
    inferir_bloco(corpo, env)
    if senao, do: inferir_bloco(senao, env)
    env
  end

  # while: condicao no ambiente atual; corpo em sequencia; nada vaza.
  defp inferir({:while, condicao, corpo}, env) do
    env = inferir(condicao, env)
    inferir_bloco(corpo, env)
    env
  end

  # for: geradores ligam padroes; filtros e corpo sao analisados no escopo interno.
  defp inferir({:for, geradores, filtros, corpo}, env) do
    env_for =
      Enum.reduce(geradores, env, fn {:gen, padrao, enum}, acc ->
        acc = inferir(enum, acc)
        inferir_padrao(padrao, acc)
      end)

    Enum.each(filtros, &inferir(&1, env_for))

    case corpo do
      {:block, bloco} -> inferir_bloco(bloco, env_for)
      outro -> inferir(outro, env_for)
    end

    env
  end

  defp inferir({:pin, expr}, env), do: inferir(expr, env)

  # case: cada clausula liga as variaveis do padrao + guarda no corpo.
  defp inferir({:case, expr, clausulas}, env) do
    env = inferir(expr, env)

    Enum.each(clausulas, fn {:clause, padrao, guarda, corpo} ->
      env_clausula = inferir_padrao(padrao, env)
      env_clausula = inferir_guarda(guarda, env_clausula)
      inferir_bloco(corpo, env_clausula)
    end)

    env
  end

  # cond: cada clausula tem uma condicao e um corpo.
  defp inferir({:cond, clausulas}, env) do
    Enum.each(clausulas, fn {:clause, condicao, _guarda, corpo} ->
      env_condicao = inferir(condicao, env)
      inferir_bloco(corpo, env_condicao)
    end)

    env
  end

  # fn: cada clausula ve o ambiente externo + as variaveis dos seus parametros.
  defp inferir({:fn, clausulas}, env) do
    Enum.each(clausulas, fn {:fn_clause, params, guarda, corpo} ->
      env_clausula = Enum.reduce(params, env, &inferir_padrao/2)
      env_clausula = inferir_guarda(guarda, env_clausula)
      inferir_bloco(corpo, env_clausula)
    end)

    env
  end

  # Atribuicao: avalia a direita primeiro e so depois liga a variavel da esquerda.
  defp inferir({:binary, :equal, alvo, valor}, env) do
    env = inferir(valor, env)
    vincular(alvo, env)
  end

  # Demais binarios: percorre os dois lados.
  defp inferir({:binary, _op, esq, dir}, env) do
    env = inferir(esq, env)
    inferir(dir, env)
  end

  defp inferir({:unary, _op, expr}, env), do: inferir(expr, env)
  defp inferir({:grouping, expr}, env), do: inferir(expr, env)
  defp inferir({:literal, _valor}, env), do: env

  # Variavel: precisa existir, ou ser um alias de modulo (comeca com maiuscula).
  defp inferir({:var, nome}, env) do
    cond do
      alias?(nome) -> env
      MapSet.member?(env, nome) -> env
      true -> erro("variavel '#{nome}' usada antes de ser definida")
    end
  end

  # Chamada: o nome chamado nao e variavel; os argumentos sao expressoes.
  defp inferir({:call, callee, args}, env) do
    env = inferir_callee(callee, env)
    Enum.reduce(args, env, &inferir/2)
  end

  # Acesso com ponto: o campo nao e variavel; o receptor e.
  defp inferir({:dot, receptor, _campo}, env), do: inferir(receptor, env)

  # Chamada de funcao anonima guardada em variavel: fun.(args).
  defp inferir({:apply, fun, args}, env) do
    env = inferir(fun, env)
    Enum.reduce(args, env, &inferir/2)
  end

  # Captura curta &(...): placeholders nao sao variaveis reais.
  defp inferir({:capture, expr}, env), do: inferir(expr, env)
  defp inferir({:capture_ref, _alvo, _aridade}, env), do: env
  defp inferir({:placeholder, _n}, env), do: env

  defp inferir({:string, partes}, env), do: inferir_partes(partes, env)
  defp inferir({:sigil, _nome, partes, _mods}, env), do: inferir_partes(partes, env)

  defp inferir({:list, itens}, env), do: Enum.reduce(itens, env, &inferir/2)
  defp inferir({:tuple, itens}, env), do: Enum.reduce(itens, env, &inferir/2)

  defp inferir({:list_com_cauda, itens, cauda}, env) do
    env = Enum.reduce(itens, env, &inferir/2)
    inferir(cauda, env)
  end

  defp inferir({:pair, chave, valor}, env) do
    env = inferir(chave, env)
    inferir(valor, env)
  end

  defp inferir({:map, pares}, env) do
    Enum.reduce(pares, env, fn {:pair, chave, valor}, env ->
      env = inferir(chave, env)
      inferir(valor, env)
    end)
  end

  defp inferir({:map_update, mapa, pares}, env) do
    env = inferir(mapa, env)

    Enum.reduce(pares, env, fn {:pair, _chave, valor}, env ->
      inferir(valor, env)
    end)
  end

  defp inferir({:try, corpo, resgates, depois}, env) do
    env = inferir_bloco(corpo, env)

    Enum.each(resgates, fn {:rescue_clause, padrao, resgate_corpo} ->
      env_resgate = inferir_padrao(padrao, env)
      inferir_bloco(resgate_corpo, env_resgate)
    end)

    if depois, do: inferir_bloco(depois, env)
    env
  end

  defp inferir({:with, clausulas, corpo, senao}, env) do
    geradores = for {:gen, padrao, expr} <- clausulas, do: {:gen, padrao, expr}

    env_with =
      Enum.reduce(geradores, env, fn {:gen, padrao, expr}, acc ->
        acc = inferir(expr, acc)
        inferir_padrao(padrao, acc)
      end)

    inferir_bloco(corpo, env_with)
    if senao, do: inferir_bloco(senao, env_with)

    env
  end

  # ============================================================
  # Helpers
  # ============================================================

  # Analisa statements em sequencia, carregando o ambiente de um para o outro.
  defp inferir_bloco(corpo, env), do: Enum.reduce(corpo, env, &inferir/2)

  # Liga as variaveis de um padrao no ambiente.
  defp inferir_padrao(padrao, env) do
    Enum.reduce(variaveis_padrao(padrao), env, &MapSet.put(&2, &1))
  end

  # Parametro com valor padrao: o padrao liga variaveis e o valor e analisado.
  defp inferir_parametro({:default, padrao, valor}, env) do
    env = inferir_padrao(padrao, env)
    inferir(valor, env)
  end

  defp inferir_parametro(padrao, env), do: inferir_padrao(padrao, env)

  # Analisa a guarda (quando existir) e devolve o ambiente.
  defp inferir_guarda(nil, env), do: env
  defp inferir_guarda(guarda, env), do: inferir(guarda, env)

  # Variaveis ligadas por um padrao de case (ignora "_").
  defp variaveis_padrao({:var, "_"}), do: []
  defp variaveis_padrao({:var, nome}), do: [nome]
  defp variaveis_padrao({:default, padrao, _valor}), do: variaveis_padrao(padrao)
  defp variaveis_padrao({:literal, _valor}), do: []
  defp variaveis_padrao({:grouping, expr}), do: variaveis_padrao(expr)
  defp variaveis_padrao({:unary, _op, expr}), do: variaveis_padrao(expr)
  defp variaveis_padrao({:tuple, itens}), do: Enum.flat_map(itens, &variaveis_padrao/1)
  defp variaveis_padrao({:list, itens}), do: Enum.flat_map(itens, &variaveis_padrao/1)

  defp variaveis_padrao({:list_com_cauda, itens, cauda}),
    do: Enum.flat_map(itens, &variaveis_padrao/1) ++ variaveis_padrao(cauda)

  defp variaveis_padrao({:map, pares}) do
    Enum.flat_map(pares, fn {:pair, chave, valor} ->
      variaveis_padrao(chave) ++ variaveis_padrao(valor)
    end)
  end

  defp variaveis_padrao({:binary, _op, esq, dir}) do
    variaveis_padrao(esq) ++ variaveis_padrao(dir)
  end

  defp variaveis_padrao(_outro), do: []

  # O nome que aparece antes de "(" e um nome de funcao, nao uma variavel.
  defp inferir_callee({:var, _nome}, env), do: env
  defp inferir_callee(outro, env), do: inferir(outro, env)

  # Em string/sigil so as interpolacoes precisam ser analisadas.
  defp inferir_partes(partes, env) do
    Enum.reduce(partes, env, fn
      {:interp, expr}, env -> inferir(expr, env)
      {:text, _texto}, env -> env
    end)
  end

  # Ligar a variavel da esquerda de uma atribuicao.
  defp vincular({:var, nome}, env) do
    if alias?(nome) do
      erro("nao pode atribuir a modulo/alias '#{nome}'")
    else
      MapSet.put(env, nome)
    end
  end

  # Atribuicao por padrao: {a, b} = expr, [a, b] = expr, [a | resto] = expr.
  defp vincular({tipo, _} = padrao, env) when tipo in [:tuple, :list] do
    validar_alvo(padrao)
    inferir_padrao(padrao, env)
  end

  defp vincular({:list_com_cauda, _itens, _cauda} = padrao, env) do
    validar_alvo(padrao)
    inferir_padrao(padrao, env)
  end

  defp vincular(_outro, _env), do: erro("por enquanto so da pra atribuir a uma variavel simples")

  # Garante que um alvo de atribuicao so contem variaveis/literais (sem chamadas).
  defp validar_alvo({:var, _}), do: :ok
  defp validar_alvo({:literal, _}), do: :ok
  defp validar_alvo({:grouping, expr}), do: validar_alvo(expr)
  defp validar_alvo({:tuple, itens}), do: Enum.each(itens, &validar_alvo/1)
  defp validar_alvo({:list, itens}), do: Enum.each(itens, &validar_alvo/1)

  defp validar_alvo({:list_com_cauda, itens, cauda}) do
    Enum.each(itens, &validar_alvo/1)
    validar_alvo(cauda)
  end

  defp validar_alvo(outro), do: erro("alvo de atribuicao invalido: #{inspect(outro)}")

  # Alias de modulo em Elixir comeca com maiuscula.
  defp alias?(nome), do: String.match?(nome, ~r/^[A-Z]/)

  defp erro(mensagem), do: throw({:erro, mensagem})
end
